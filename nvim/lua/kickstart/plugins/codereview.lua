return {
  {
    'sindrets/diffview.nvim',
    cmd = { 'DiffviewOpen', 'DiffviewClose', 'DiffviewFileHistory' },
  },
  {
    'smnatale/remark.nvim',
    lazy = false,
    opts = {},
    keys = {
      { '<leader>rc', '<cmd>RemarkComment<CR>', mode = { 'n', 'x' }, desc = 'Review: comment on line or selection' },
      { '<leader>rf', '<cmd>RemarkComment!<CR>', desc = 'Review: comment on file' },
      { '<leader>rd', '<cmd>RemarkDone<CR>', desc = 'Review: copy comments' },
    },
  },
  {
    'pwntester/octo.nvim',
    cmd = 'Octo',
    dependencies = { 'nvim-lua/plenary.nvim', 'nvim-telescope/telescope.nvim' },
    opts = {},
    keys = {
      { '<leader>on', '<cmd>Octo notification list<CR>', desc = 'GitHub notifications' },
      { '<leader>op', '<cmd>Octo pr list<CR>', desc = 'GitHub pull requests' },
    },
  },
}
