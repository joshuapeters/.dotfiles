package.path = vim.fn.getcwd() .. '/lua/?.lua;' .. package.path

local buffer = vim.api.nvim_create_buf(true, false)
vim.api.nvim_set_current_buf(buffer)
vim.bo[buffer].filetype = 'typescript'
local original_start = vim.lsp.start
local configs = {}
local function capture_config(config)
  table.insert(configs, config)
end
vim.lsp.start = capture_config

local project = vim.fn.tempname()
vim.fn.mkdir(project .. '/node_modules/.bin', 'p')
vim.fn.writefile({}, project .. '/oxlint.config.ts')
vim.fn.writefile({}, project .. '/node_modules/.bin/oxlint')
vim.api.nvim_buf_set_name(buffer, project .. '/example.ts')
require('kickstart.diagnostics').setup_oxlint()
vim.api.nvim_exec_autocmds('FileType', { buffer = buffer })
vim.lsp.start = original_start

assert(#configs == 1, 'opening a TypeScript buffer should start Oxlint')
local config = configs[1]
assert(config.cmd[2] == '--lsp', 'Oxlint should run in LSP mode')
assert(config.init_options[1].options.fixKind == 'dangerous_fix_or_suggestion', 'Oxlint should retain lint fixes and suggestions')
assert(config.init_options[1].options.typeAware == nil, 'the project should continue to control lint rules')
assert(not config.before_init, 'Oxlint must negotiate pull diagnostics rather than automatically lint on save')
local client = { server_capabilities = { diagnosticProvider = {}, codeActionProvider = true } }
config.on_init(client)
assert(client.server_capabilities.diagnosticProvider == nil, 'automatic diagnostic pulling must be disabled in favor of the scheduler')
assert(client.server_capabilities.codeActionProvider, 'code actions must remain enabled')

local original_get_clients = vim.lsp.get_clients
local requested = 0
local cancelled = 0
local active_client = {
  id = 123,
  name = 'tsgo',
  attached_buffers = { [buffer] = true },
  request = function()
    requested = requested + 1
    return true, requested
  end,
  cancel_request = function()
    cancelled = cancelled + 1
  end,
}
local function get_clients()
  return { active_client }
end
vim.lsp.get_clients = get_clients
require('kickstart.diagnostics').setup()
require('kickstart.diagnostics').setup()
vim.lsp.get_clients = original_get_clients
assert(requested == 1 and cancelled == 0, 'repeating setup must preserve the barrier around an active request')
assert(type(config.on_exit) == 'function', 'Oxlint must clean up scheduler state even when no buffers remain attached')
config.on_exit(0, 0, active_client.id)

vim.fn.delete(project, 'rf')
print 'diagnostics configuration test passed'
