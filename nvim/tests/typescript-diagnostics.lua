package.path = vim.fn.getcwd() .. '/lua/?.lua;' .. package.path

local executable = assert(arg[1], 'Usage: nvim --headless -u NONE -l tests/typescript-diagnostics.lua /path/to/node_modules/.bin/tsc')
assert(vim.fn.executable(executable) == 1, 'the project TypeScript executable must exist')
local project = vim.fn.tempname()
vim.fn.mkdir(project .. '/node_modules/.bin', 'p')
assert(vim.uv.fs_symlink(executable, project .. '/node_modules/.bin/tsc'))
vim.fn.writefile({ '{"compilerOptions":{"strict":true,"noEmit":true}}' }, project .. '/tsconfig.json')
vim.fn.writefile({ 'export const value: string = 1;' }, project .. '/example.ts')
vim.fn.writefile({ 'export const firstMissing = 1;', 'export const secondMissing = 2;' }, project .. '/helpers.ts')

local function verify_diagnostics_on_save()
  require('kickstart.typescript').setup()
  require('kickstart.diagnostics').setup()
  vim.cmd.edit(project .. '/example.ts')
  local buffer = vim.api.nvim_get_current_buf()
  vim.bo[buffer].filetype = 'typescript'
  assert(
    vim.wait(15000, function()
      local client = vim.lsp.get_clients({ name = 'tsgo', bufnr = buffer })[1]
      return client ~= nil and client.initialized == true
    end, 20),
    'the project TypeScript server should initialize'
  )

  vim.v.errmsg = ''
  vim.cmd.write()
  assert(
    vim.wait(15000, function()
      return #vim.diagnostic.get(buffer) > 0 or vim.v.errmsg ~= ''
    end, 20),
    'saving should publish TypeScript diagnostics'
  )
  assert(vim.v.errmsg == '', 'saving must not raise a scheduled diagnostic error: ' .. vim.v.errmsg)

  local client = assert(vim.lsp.get_clients({ name = 'tsgo', bufnr = buffer })[1])
  local namespace = vim.lsp.diagnostic.get_namespace(client.id, false)
  assert(
    vim.iter(vim.diagnostic.get(buffer, { namespace = namespace })):any(function(diagnostic)
      return diagnostic.code == 2322
    end),
    'saving should display the type mismatch in the client namespace used by code actions'
  )

  local previous_message = vim.diagnostic.get(buffer, { namespace = namespace })[1].message
  vim.lsp.util.apply_workspace_edit({
    changes = {
      [vim.uri_from_bufnr(buffer)] = {
        {
          range = { start = { line = 0, character = 0 }, ['end'] = { line = 0, character = 31 } },
          newText = 'export const value: number = "invalid";',
        },
      },
    },
  }, client.offset_encoding)
  assert(vim.bo[buffer].modified, 'the workspace edit should remain unsaved')
  assert(
    vim.wait(10000, function()
      return vim.iter(vim.diagnostic.get(buffer, { namespace = namespace })):any(function(diagnostic)
        return diagnostic.code == 2322 and diagnostic.message ~= previous_message
      end)
    end, 20),
    'a code-action edit in normal mode should refresh errors without saving'
  )

  vim.api.nvim_buf_set_lines(buffer, 0, -1, false, { 'export const total = firstMissing + secondMissing;' })
  assert(
    vim.wait(10000, function()
      return #vim.diagnostic.get(buffer, { namespace = namespace }) == 2
    end, 20),
    'both missing imports should appear without saving'
  )

  vim.iter({ 'firstMissing', 'secondMissing' }):each(function(symbol)
    local missing = vim.iter(vim.diagnostic.get(buffer, { namespace = namespace })):find(function(diagnostic)
      return diagnostic.code == 2304 and diagnostic.message:find(symbol, 1, true)
    end)
    assert(missing, 'the next missing import should have a current diagnostic: ' .. symbol)
    local response = client:request_sync('textDocument/codeAction', {
      textDocument = vim.lsp.util.make_text_document_params(buffer),
      range = missing.user_data.lsp.range,
      context = { diagnostics = { missing.user_data.lsp } },
    }, 10000, buffer)
    assert(response and not response.err and response.result, 'TypeScript should return import code actions')
    local action = vim.iter(response.result):find(function(candidate)
      return candidate.title:lower():find('import from', 1, true) and candidate.edit
    end)
    assert(action, 'an import code action should be available: ' .. vim.inspect(response.result))
    vim.lsp.util.apply_workspace_edit(action.edit, client.offset_encoding)
    assert(
      vim.wait(10000, function()
        return not vim.iter(vim.diagnostic.get(buffer, { namespace = namespace })):any(function(diagnostic)
          return diagnostic.code == 2304 and diagnostic.message:find(symbol, 1, true)
        end)
      end, 20),
      'applying an import action should refresh errors without saving: ' .. symbol
    )
  end)
  assert(vim.bo[buffer].modified, 'chained import actions must work without saving')
  assert(#vim.diagnostic.get(buffer, { namespace = namespace }) == 0, 'both import errors should be resolved')
end

local succeeded, failure = xpcall(verify_diagnostics_on_save, debug.traceback)
local clients = vim.lsp.get_clients { name = 'tsgo' }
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
print 'TypeScript idle, save, and chained import diagnostics integration test passed'
