vim.opt.runtimepath:prepend(vim.fn.stdpath 'data' .. '/lazy/nvim-treesitter')
vim.cmd 'runtime! plugin/*.lua'
package.path = vim.fn.getcwd() .. '/lua/?.lua;' .. package.path

local buffer = vim.api.nvim_create_buf(false, true)
vim.api.nvim_buf_set_lines(buffer, 0, -1, false, {
  '```typescript',
  'const value: number = 1;',
  '```',
})

vim.treesitter.start(buffer, 'markdown')
local parser = assert(vim.treesitter.get_parser(buffer, 'markdown'))
assert(parser:parse(true), 'Markdown hover code fences should parse without crashing')
assert(parser:children().typescript, 'Markdown hover should highlight its embedded TypeScript')

vim.api.nvim_buf_set_lines(buffer, 1, 2, false, { 'const value: number = 2;' })
assert(parser:parse(true), 'hover content should remain parseable after edits')
assert(parser:children().typescript, 'edited hover should retain embedded TypeScript highlighting')
vim.api.nvim_buf_delete(buffer, { force = true })

local config = require 'kickstart.treesitter'
config.setup()
config.setup()

vim
  .iter({
    { filetype = 'typescript', language = 'typescript', source = 'const value: number = 1;' },
    { filetype = 'typescriptreact', language = 'tsx', source = 'const view = <section>Hello</section>;' },
    { filetype = 'jsonc', language = 'json', source = '{"value": 1}' },
  })
  :each(function(fixture)
    local source_buffer = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(source_buffer, 0, -1, false, { fixture.source })
    vim.bo[source_buffer].filetype = fixture.filetype
    local source_parser = assert(vim.treesitter.get_parser(source_buffer))
    assert(source_parser:lang() == fixture.language, fixture.filetype .. ' should use the correct parser')
    assert(not source_parser:parse(true)[1]:root():has_error(), fixture.filetype .. ' should parse successfully')
    assert(#vim.treesitter.get_captures_at_pos(source_buffer, 0, 0) > 0, fixture.filetype .. ' should be highlighted automatically')
    assert(vim.bo[source_buffer].indentexpr == "v:lua.require'nvim-treesitter'.indentexpr()", 'existing Tree-sitter indentation should be retained')

    vim.api.nvim_buf_set_lines(source_buffer, 0, -1, false, { 'const unfinished = <' })
    assert(source_parser:parse(true), 'incomplete edits should not crash the parser')
    vim.api.nvim_buf_set_lines(source_buffer, 0, -1, false, { fixture.source })
    assert(not source_parser:parse(true)[1]:root():has_error(), 'parsing should recover after an incomplete edit')
    vim.api.nvim_buf_delete(source_buffer, { force = true })
  end)

local ruby_buffer = vim.api.nvim_create_buf(false, true)
vim.bo[ruby_buffer].indentexpr = 'GetRubyIndent()'
vim.bo[ruby_buffer].filetype = 'ruby'
assert(vim.bo[ruby_buffer].syntax == 'ruby', 'Ruby should retain regex syntax highlighting')
assert(vim.bo[ruby_buffer].indentexpr == 'GetRubyIndent()', 'Ruby should retain its original indentation')
vim.api.nvim_buf_delete(ruby_buffer, { force = true })

local unsupported_buffer = vim.api.nvim_create_buf(false, true)
vim.bo[unsupported_buffer].syntax = 'text'
vim.bo[unsupported_buffer].indentexpr = 'indent(prevnonblank(v:lnum - 1))'
vim.bo[unsupported_buffer].filetype = 'treesitter_test_unsupported'
assert(vim.bo[unsupported_buffer].syntax == 'text', 'missing parsers should leave regex syntax intact')
assert(vim.bo[unsupported_buffer].indentexpr == 'indent(prevnonblank(v:lnum - 1))', 'missing parsers should leave indentation intact')
vim.api.nvim_buf_delete(unsupported_buffer, { force = true })

vim.iter(config.parsers):each(function(language)
  assert(vim.treesitter.language.add(language), language .. ' parser must be installed before running this test')
  vim.iter({ 'highlights', 'injections', 'indents' }):each(function(query)
    vim.treesitter.query.get(language, query)
  end)
end)

print 'Tree-sitter hover, editing, fallback, and query compatibility tests passed'
