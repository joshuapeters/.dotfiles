local function is_manifest(bufnr)
  local api_version, kind
  for _, line in ipairs(vim.api.nvim_buf_get_lines(bufnr, 0, 100, false)) do
    api_version = api_version or line:match '^apiVersion:%s+%S'
    kind = kind or line:match '^kind:%s+%S'
    if api_version and kind then
      return true
    end
  end
  return false
end

local function attach(client, bufnr)
  if vim.bo[bufnr].filetype ~= 'yaml' then
    return
  end

  local function update_schema()
    local schemas = client.settings.yaml.schemas
    local uri = vim.uri_from_bufnr(bufnr)
    local manifests = schemas.kubernetes or {}
    local matches = is_manifest(bufnr)
    if matches == vim.tbl_contains(manifests, uri) then
      return
    end

    if matches then
      table.insert(manifests, uri)
    else
      manifests = vim.tbl_filter(function(path)
        return path ~= uri
      end, manifests)
    end
    schemas.kubernetes = manifests
    client:notify('workspace/didChangeConfiguration', { settings = client.settings })
  end

  update_schema()
  vim.api.nvim_create_autocmd({ 'InsertLeave', 'BufWritePost' }, { buffer = bufnr, callback = update_schema })
end

local function chart_file(filetype)
  return function(_, _, directory)
    if vim.fn.filereadable(directory .. '/Chart.yaml') == 1 then
      return filetype
    end
  end
end

local function setup()
  vim.api.nvim_create_autocmd('FileType', { pattern = 'helm', command = 'runtime ftplugin/yaml.vim' })
  vim.filetype.add {
    pattern = {
      ['(.+)/templates/.*%.ya?ml'] = chart_file 'helm',
      ['(.+)/templates/.*%.tpl'] = chart_file 'helm',
      ['(.+)/templates/NOTES%.txt'] = chart_file 'helm',
      ['(.+)/values[^/]*%.ya?ml'] = chart_file 'yaml.helm-values',
    },
  }
  vim.lsp.config('yamlls', {
    on_attach = attach,
    settings = { yaml = { schemas = vim.empty_dict() } },
  })
end

return { setup = setup }
