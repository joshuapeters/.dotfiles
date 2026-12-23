local M = {}

M.parsers = {
  'astro',
  'bash',
  'c',
  'csv',
  'diff',
  'embedded_template',
  'git_rebase',
  'gitcommit',
  'gitignore',
  'gotmpl',
  'graphql',
  'helm',
  'html',
  'ini',
  'javascript',
  'json',
  'lua',
  'luadoc',
  'markdown',
  'markdown_inline',
  'mermaid',
  'query',
  'rbs',
  'ruby',
  'terraform',
  'tsx',
  'typescript',
  'vim',
  'vimdoc',
  'yaml',
}

function M.setup()
  require('nvim-treesitter').install(M.parsers)

  vim.api.nvim_create_autocmd('FileType', {
    group = vim.api.nvim_create_augroup('kickstart-treesitter', { clear = true }),
    callback = function(event)
      local filetype = vim.bo[event.buf].filetype
      local language = vim.treesitter.language.get_lang(filetype)
      if not language or not vim.treesitter.language.add(language) then
        return
      end

      vim.treesitter.start(event.buf, language)
      if filetype == 'ruby' then
        vim.bo[event.buf].syntax = filetype
      elseif vim.treesitter.query.get(language, 'indents') then
        vim.bo[event.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
      end
    end,
  })
end

return M
