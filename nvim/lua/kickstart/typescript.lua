local typescript = {}

function typescript.config_for_buffer(bufnr)
  local root = vim.fs.root(bufnr, function(name, directory)
    return name == 'node_modules' and vim.fn.executable(directory .. '/node_modules/.bin/tsc') == 1
  end)
  if not root then
    return nil
  end

  return {
    name = 'tsgo',
    cmd = { root .. '/node_modules/.bin/tsc', '--lsp', '--stdio' },
    root_dir = root,
    cmd_env = { GOMEMLIMIT = '5GiB' },
    flags = { debounce_text_changes = 500 },
    on_exit = require('kickstart.diagnostics').on_exit,
    on_init = function(client)
      client.server_capabilities.textDocumentSync.change = vim.lsp.protocol.TextDocumentSyncKind.Full
      client.server_capabilities.diagnosticProvider = nil
      client.server_capabilities.semanticTokensProvider = nil
    end,
  }
end

function typescript.setup()
  vim.api.nvim_create_autocmd('FileType', {
    group = vim.api.nvim_create_augroup('project-typescript', { clear = true }),
    pattern = { 'javascript', 'javascriptreact', 'typescript', 'typescriptreact' },
    callback = function(event)
      local config = typescript.config_for_buffer(event.buf)
      if config then
        vim.lsp.start(config, { bufnr = event.buf })
      end
    end,
  })
end

return typescript
