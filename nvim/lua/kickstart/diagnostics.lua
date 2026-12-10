local diagnostics = {}

local typescript_filetypes = { 'javascript', 'javascriptreact', 'typescript', 'typescriptreact' }
local managed_servers = { tsgo = true, oxlint = true }
local active_scheduler

function diagnostics.on_exit(_code, _signal, client_id)
  if active_scheduler then
    active_scheduler.remove_client(client_id)
  end
end

function diagnostics.setup()
  if active_scheduler then
    return
  end
  local scheduler = require('kickstart.diagnostic_scheduler').new()
  active_scheduler = scheduler
  local group = vim.api.nvim_create_augroup('scheduled-diagnostics', { clear = true })
  local watched_buffers = {}

  local function queue_buffer(bufnr, immediate)
    vim.iter(vim.lsp.get_clients { bufnr = bufnr }):each(function(client)
      if managed_servers[client.name] then
        scheduler.queue(client, bufnr, immediate)
      end
    end)
  end

  local function watch_buffer(bufnr)
    if watched_buffers[bufnr] then
      return
    end
    watched_buffers[bufnr] = vim.api.nvim_buf_attach(bufnr, false, {
      on_lines = function()
        if active_scheduler ~= scheduler then
          return true
        end
        queue_buffer(bufnr)
      end,
      on_reload = function()
        queue_buffer(bufnr)
      end,
      on_detach = function()
        watched_buffers[bufnr] = nil
        scheduler.forget(bufnr)
      end,
    })
  end

  vim.api.nvim_create_autocmd('LspAttach', {
    group = group,
    callback = function(event)
      local client = vim.lsp.get_client_by_id(event.data.client_id)
      if client and managed_servers[client.name] then
        watch_buffer(event.buf)
        scheduler.queue(client, event.buf, true)
      end
    end,
  })
  vim.api.nvim_create_autocmd('BufWritePost', {
    group = group,
    callback = function(event)
      queue_buffer(event.buf, true)
    end,
  })
  vim.api.nvim_create_autocmd('LspDetach', {
    group = group,
    callback = function(event)
      scheduler.forget(event.buf, event.data.client_id)
    end,
  })
  vim.api.nvim_create_autocmd('LspRequest', {
    group = group,
    callback = function(event)
      if event.data.request.method == 'textDocument/diagnostic' and event.data.request.type == 'complete' then
        scheduler.complete(event.data.client_id, event.data.request_id)
      end
    end,
  })

  vim.iter(vim.lsp.get_clients()):each(function(client)
    if managed_servers[client.name] then
      vim.iter(vim.tbl_keys(client.attached_buffers)):each(function(bufnr)
        watch_buffer(bufnr)
        scheduler.queue(client, bufnr, true)
      end)
    end
  end)
end

function diagnostics.setup_oxlint()
  vim.api.nvim_create_autocmd('FileType', {
    group = vim.api.nvim_create_augroup('oxlint-lsp', { clear = true }),
    pattern = typescript_filetypes,
    callback = function(event)
      local root = vim.fs.root(event.buf, 'oxlint.config.ts')
      if not root then
        return
      end

      local executable = root .. '/node_modules/.bin/oxlint'
      if not vim.uv.fs_stat(executable) then
        return
      end

      vim.lsp.start {
        name = 'oxlint',
        cmd = { executable, '--lsp' },
        root_dir = root,
        on_init = function(client)
          client.server_capabilities.diagnosticProvider = nil
        end,
        on_exit = diagnostics.on_exit,
        init_options = {
          {
            workspaceUri = vim.uri_from_fname(root),
            options = { fixKind = 'dangerous_fix_or_suggestion' },
          },
        },
      }
    end,
  })
end

return diagnostics
