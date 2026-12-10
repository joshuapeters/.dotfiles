package.path = vim.fn.getcwd() .. '/lua/?.lua;' .. package.path

local executable = assert(arg[1], 'Usage: nvim --headless -u NONE -l tests/oxlint.lua /path/to/node_modules/.bin/oxlint')
assert(vim.fn.executable(executable) == 1, 'the project Oxlint executable must exist')
local project = vim.fn.tempname()
vim.fn.mkdir(project .. '/node_modules/.bin', 'p')
assert(vim.uv.fs_symlink(executable, project .. '/node_modules/.bin/oxlint'))
vim.fn.writefile({ "export default { rules: { 'no-debugger': 'error' } };" }, project .. '/oxlint.config.ts')
vim.fn.writefile({ 'debugger;' }, project .. '/example.ts')

local function verify_scheduled_linting()
  local requested = 0
  local outstanding = 0
  local peak = 0
  vim.api.nvim_create_autocmd('LspRequest', {
    callback = function(event)
      if event.data.request.method ~= 'textDocument/diagnostic' then
        return
      end
      if event.data.request.type == 'pending' then
        requested = requested + 1
        outstanding = outstanding + 1
        peak = math.max(peak, outstanding)
      elseif event.data.request.type == 'complete' then
        outstanding = outstanding - 1
      end
    end,
  })

  require('kickstart.diagnostics').setup()
  require('kickstart.diagnostics').setup_oxlint()
  vim.cmd.edit(project .. '/example.ts')
  local buffer = vim.api.nvim_get_current_buf()
  vim.bo[buffer].filetype = 'typescript'
  assert(
    vim.wait(15000, function()
      return #vim.diagnostic.get(buffer) > 0
    end, 20),
    'opening a file should publish lint errors'
  )

  local client = assert(vim.lsp.get_clients({ name = 'oxlint', bufnr = buffer })[1])
  assert(client.capabilities.textDocument.diagnostic, 'Oxlint must negotiate pull diagnostics')
  assert(not client.server_capabilities.diagnosticProvider, 'Neovim must leave diagnostic scheduling to the custom scheduler')

  local response = client:request_sync('textDocument/codeAction', {
    textDocument = vim.lsp.util.make_text_document_params(buffer),
    range = { start = { line = 0, character = 0 }, ['end'] = { line = 0, character = 9 } },
    context = {
      diagnostics = vim.tbl_map(function(diagnostic)
        return diagnostic.user_data.lsp
      end, vim.diagnostic.get(buffer)),
    },
  }, 10000, buffer)
  assert(response and not response.err and response.result and #response.result > 0, 'lint code actions must still work')

  local requests_before_edit = requested
  vim.api.nvim_buf_set_lines(buffer, 0, -1, false, { 'export const value = 1;' })
  assert(not vim.wait(300, function()
    return requested > requests_before_edit
  end, 20), 'editing should wait for the idle delay')
  assert(
    vim.wait(10000, function()
      return #vim.diagnostic.get(buffer) == 0
    end, 20),
    'resolving a lint error should refresh diagnostics without saving'
  )
  assert(vim.bo[buffer].modified, 'idle linting must not save the buffer')

  local requests_before_save = requested
  vim.api.nvim_buf_set_lines(buffer, 0, -1, false, { 'debugger;' })
  vim.cmd.write()
  assert(requested > requests_before_save, 'saving must bypass the idle delay')
  assert(
    vim.wait(10000, function()
      return #vim.diagnostic.get(buffer) > 0
    end, 20),
    'saving should publish the new lint error'
  )
  assert(peak == 1, 'the real Oxlint server must never receive overlapping diagnostic requests')
end

local succeeded, failure = xpcall(verify_scheduled_linting, debug.traceback)
local clients = vim.lsp.get_clients { name = 'oxlint' }
vim.iter(clients):each(function(client)
  client:stop(true)
end)
vim.wait(1000, function()
  return vim.iter(clients):all(function(client)
    return vim.lsp.get_client_by_id(client.id) == nil
  end)
end, 20)
vim.fn.delete(project, 'rf')
assert(succeeded, failure)
print 'Oxlint scheduled diagnostics integration test passed'
