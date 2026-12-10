require('lazy').load { plugins = { 'diffview.nvim', 'octo.nvim' } }

assert(vim.fn.exists ':DiffviewOpen' == 2, 'Diffview must be available for reviewing diffs')
assert(vim.fn.exists ':Octo' == 2, 'Octo must be available for GitHub PRs and notifications')
assert(vim.fn.exists ':RemarkComment' == 2, 'Remark must be available for source comments')
assert(require 'diffview', 'Diffview must load')
assert(require 'octo', 'Octo must load')
assert(vim.fn.maparg('<leader>rc', 'n') ~= '', 'Review comment mapping must be available')
assert(vim.fn.maparg('<leader>on', 'n') ~= '', 'GitHub notifications mapping must be available')

print 'Code review commands and mappings are available'
