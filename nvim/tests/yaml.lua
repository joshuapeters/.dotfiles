-- Run with: nvim --headless -u ~/.config/nvim/init.lua -l tests/yaml.lua
local root = vim.fn.tempname()
vim.fn.mkdir(root, 'p')

local function write(name, lines)
  local path = root .. '/' .. name
  vim.fn.writefile(lines, path)
  return path
end

local function open(name, lines, server)
  vim.cmd.edit(vim.fn.fnameescape(write(name, lines)))
  local client
  assert(
    vim.wait(5000, function()
      client = vim.lsp.get_clients({ bufnr = 0, name = server })[1]
      return client ~= nil
    end),
    server .. ' did not attach to ' .. name
  )
  return client
end

local function expect_diagnostic(pattern)
  assert(
    vim.wait(15000, function()
      for _, diagnostic in ipairs(vim.diagnostic.get(0)) do
        if diagnostic.message:match(pattern) then
          return true
        end
      end
    end),
    'Missing diagnostic: ' .. pattern .. ' in ' .. vim.inspect(vim.diagnostic.get(0))
  )
end

open('settings.yml', { 'port: 80', 'port: 81' }, 'yamlls')
expect_diagnostic 'unique'

local function request(client, method, line, character)
  local response, err = client:request_sync('textDocument/' .. method, {
    textDocument = vim.lsp.util.make_text_document_params(),
    position = { line = line, character = character },
  }, 10000, 0)
  assert(response, err)
  assert(not response.err, vim.inspect(response.err))
  return assert(response.result, 'No ' .. method .. ' result')
end

local yaml = open('lesson.yaml', {
  'apiVersion: apps/v1',
  'kind: Deployment',
  'metadata: {name: web}',
  'spec:',
  '  repilcas: 2',
}, 'yamlls')
expect_diagnostic 'repilcas'
local completions = request(yaml, 'completion', 4, 2)
assert(
  vim.iter(completions.items):any(function(item)
    return item.label == 'replicas'
  end),
  'Expected a replicas suggestion under Deployment.spec'
)
local hover = request(yaml, 'hover', 3, 2)
assert(hover.contents.value:find 'desired behavior of the Deployment', 'Expected documentation for Deployment.spec')

vim.fn.mkdir(root .. '/templates')
open('templates/settings.yaml', { 'port: 80' }, 'yamlls')
assert(vim.bo.filetype == 'yaml', 'A templates directory alone does not make a Helm chart')

write('Chart.yaml', { 'apiVersion: v2', 'name: lesson', 'version: 0.1.0' })
local values = write('values.yaml', { 'replicaCount: 2' })
local helm = open('templates/deployment.yaml', {
  'apiVersion: apps/v1',
  'kind: Deployment',
  'metadata: {name: web}',
  'spec:',
  '  replicas: {{ .Values.replicaCount }}',
}, 'helm_ls')
assert(vim.bo.filetype == 'helm', 'Expected Helm syntax for chart templates')
vim.treesitter.get_parser():parse(true)
assert(#vim.treesitter.get_captures_at_pos(0, 4, 25) > 0, 'Expected highlighting for .Values.replicaCount')
assert(#vim.lsp.get_clients { bufnr = 0, name = 'yamlls' } == 0, 'Raw templates should not be checked as plain YAML')
local definitions = request(helm, 'definition', 4, 25)
assert(vim.uv.fs_realpath(vim.uri_to_fname(definitions[1].uri)) == vim.uv.fs_realpath(values), 'Expected .Values.replicaCount to resolve to values.yaml')

vim.fn.mkdir(root .. '/empty/templates', 'p')
write('empty/Chart.yaml', { 'apiVersion: v2', 'name: empty', 'version: 0.1.0' })
vim.cmd.edit(vim.fn.fnameescape(root .. '/empty/templates/service.yaml'))
assert(vim.bo.expandtab and vim.bo.shiftwidth == 2, 'New Helm templates need two-space YAML indentation')

vim.fn.delete(root, 'rf')
print 'YAML, Kubernetes and Helm tests passed'
