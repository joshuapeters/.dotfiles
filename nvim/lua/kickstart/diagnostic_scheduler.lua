local scheduler = {}

local function now()
  return vim.uv.hrtime() / 1e6
end

function scheduler.new()
  local states = {}
  local closed = false

  local function cancel_active(state)
    local task = state.active
    if task and not task.cancelled then
      task.cancelled = true
      state.client:cancel_request(task.id)
    end
  end

  local function handle_response(state, task, error, result)
    if
      closed
      or state.closed
      or task.cancelled
      or not vim.api.nvim_buf_is_valid(task.bufnr)
      or vim.api.nvim_buf_get_changedtick(task.bufnr) ~= task.version
    then
      return
    end
    if error and error.code == vim.lsp.protocol.ErrorCodes.ServerCancelled then
      if (not error.data or error.data.retriggerRequest ~= false) and not state.pending[task.bufnr] then
        state.pending[task.bufnr] = {
          bufnr = task.bufnr,
          version = task.version,
          due = now() + 500,
          immediate = task.immediate,
        }
      end
      return
    end
    if error or not result or result.kind ~= 'full' then
      return
    end
    vim.lsp.diagnostic.on_publish_diagnostics(nil, {
      uri = vim.uri_from_bufnr(task.bufnr),
      diagnostics = result.items,
    }, { client_id = state.client.id, method = 'textDocument/publishDiagnostics', bufnr = task.bufnr })
  end

  local function dispatch(state)
    if closed or state.closed or state.active then
      return
    end
    state.timer:stop()
    local task = vim.iter(vim.tbl_values(state.pending)):fold(nil, function(earliest, candidate)
      if not earliest or (candidate.immediate and not earliest.immediate) then
        return candidate
      end
      if candidate.immediate == earliest.immediate and candidate.due < earliest.due then
        return candidate
      end
      return earliest
    end)
    if not task then
      return
    end
    local remaining = task.due - now()
    if remaining > 0 then
      state.timer:start(
        math.ceil(remaining),
        0,
        vim.schedule_wrap(function()
          dispatch(state)
        end)
      )
      return
    end

    state.pending[task.bufnr] = nil
    state.active = task
    local accepted, request_id = state.client:request('textDocument/diagnostic', {
      textDocument = vim.lsp.util.make_text_document_params(task.bufnr),
      range = {
        start = { line = 0, character = 0 },
        ['end'] = { line = vim.api.nvim_buf_line_count(task.bufnr), character = 0 },
      },
    }, function(error, result)
      handle_response(state, task, error, result)
      if state.active == task then
        state.active = nil
      end
      dispatch(state)
    end, task.bufnr)
    task.id = request_id
    if not accepted then
      state.active = nil
      dispatch(state)
    end
  end

  return {
    remove_client = function(client_id)
      local state = states[client_id]
      if state then
        state.closed = true
        state.timer:stop()
        state.timer:close()
        states[client_id] = nil
      end
    end,
    forget = function(bufnr, client_id)
      vim.iter(pairs(states)):each(function(id, state)
        if client_id and id ~= client_id then
          return
        end
        state.pending[bufnr] = nil
        if state.active and state.active.bufnr == bufnr then
          cancel_active(state)
        end
        dispatch(state)
      end)
    end,
    -- Neovim skips result callbacks for cancellation acknowledgements.
    complete = function(client_id, request_id)
      vim.schedule(function()
        local state = states[client_id]
        if not closed and state and state.active and state.active.id == request_id then
          state.active = nil
          dispatch(state)
        end
      end)
    end,
    queue = function(client, bufnr, immediate)
      if closed then
        return
      end
      local state = states[client.id]
      if not state then
        state = { client = client, pending = {}, timer = assert(vim.uv.new_timer()) }
        states[client.id] = state
      end
      local version = vim.api.nvim_buf_get_changedtick(bufnr)
      local existing = state.pending[bufnr] or state.active
      if not immediate and existing and existing.bufnr == bufnr and existing.version == version and not existing.cancelled then
        return
      end
      state.pending[bufnr] = {
        bufnr = bufnr,
        version = version,
        due = now() + (immediate and 0 or 500),
        immediate = immediate == true,
      }
      local active = state.active
      if active and (active.bufnr == bufnr or immediate) then
        if active.bufnr ~= bufnr and not state.pending[active.bufnr] then
          state.pending[active.bufnr] = {
            bufnr = active.bufnr,
            version = active.version,
            due = now() + 500,
            immediate = false,
          }
        end
        cancel_active(state)
      end
      dispatch(state)
    end,
    close = function()
      closed = true
      vim.iter(pairs(states)):each(function(_, state)
        cancel_active(state)
        state.timer:stop()
        state.timer:close()
      end)
    end,
  }
end

return scheduler
