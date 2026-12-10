package.path = vim.fn.getcwd() .. '/lua/?.lua;' .. package.path

local typescript = require 'kickstart.typescript'
local project = vim.fn.resolve(vim.fn.tempname())
vim.fn.mkdir(project .. '/node_modules/.bin', 'p')
vim.fn.mkdir(project .. '/src', 'p')
vim.fn.writefile({ '#!/bin/sh', 'exit 0' }, project .. '/node_modules/.bin/tsc')
vim.fn.setfperm(project .. '/node_modules/.bin/tsc', 'rwx------')
local buffer = vim.api.nvim_create_buf(true, false)
vim.api.nvim_buf_set_name(buffer, project .. '/src/example.ts')

local config = typescript.config_for_buffer(buffer)
assert(config and config.root_dir == project, 'TypeScript should use the nearest project installation')

local command = config.cmd
assert(type(config.on_exit) == 'function', 'TypeScript must clean up its scheduler state on exit')
assert(command[1] == project .. '/node_modules/.bin/tsc', 'TypeScript must run the project compiler, never the global compiler')
assert(command[2] == '--lsp' and command[3] == '--stdio', 'the project compiler should run as a language server')

vim.fn.delete(project .. '/node_modules/.bin/tsc')
assert(typescript.config_for_buffer(buffer) == nil, 'a project without TypeScript must not fall back to a global installation')
vim.fn.delete(project, 'rf')
print 'typescript test passed'
