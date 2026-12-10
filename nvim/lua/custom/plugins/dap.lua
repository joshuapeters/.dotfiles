return {
  {
    'mfussenegger/nvim-dap',
    dependencies = {
      'rcarriga/nvim-dap-ui',
      'theHamsta/nvim-dap-virtual-text',
      'nvim-neotest/nvim-nio',
      'williamboman/mason.nvim',
      'suketa/nvim-dap-ruby',
    },
    config = function()
      local dap = require 'dap'
      local dapui = require 'dapui'

      require('dapui').setup()
      require('nvim-dap-virtual-text').setup()

      require('dap-ruby').setup()

      vim.keymap.set('n', '<space>b', dap.toggle_breakpoint)
      vim.keymap.set('n', '<space>gb', dap.run_to_cursor)

      -- Eval under cursor
      vim.keymap.set('n', '<space>?', function()
        require('dapui').eval(nil, { enter = true })
      end)

      -- Keymaps
      vim.keymap.set('n', '<space>1', dap.continue)
      vim.keymap.set('n', '<space>2', dap.step_into)
      vim.keymap.set('n', '<space>3', dap.step_over)
      vim.keymap.set('n', '<space>4', dap.step_out)
      vim.keymap.set('n', '<space>5', dap.step_back)
      vim.keymap.set('n', '<space>6', dap.restart)

      dap.listeners.before.attach.dapui_config = function()
        dapui.open()
      end
      dap.listeners.before.launch.dapui_config = function()
        dapui.open()
      end
      dap.listeners.before.event_terminated.dapui_config = function()
        dapui.close()
      end
      dap.listeners.before.event_exited.dapui_config = function()
        dapui.close()
      end
    end,
  },
}
