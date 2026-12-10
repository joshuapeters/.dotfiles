package.path = vim.fn.getcwd() .. '/lua/?.lua;' .. package.path

local scheduler = require('kickstart.diagnostic_scheduler').new()
local buffer = vim.api.nvim_create_buf(true, false)
vim.api.nvim_buf_set_name(buffer, vim.fn.tempname() .. '.ts')
vim.api.nvim_buf_set_lines(buffer, 0, -1, false, { 'const value = 1;' })
local requests = {}
local cancelled = {}
local client = {
  id = 123,
  request = function(_, method, params, handler, bufnr)
    table.insert(requests, { method = method, params = params, handler = handler, bufnr = bufnr })
    return true, #requests
  end,
  cancel_request = function(_, request_id)
    table.insert(cancelled, request_id)
  end,
}

local function report(message)
  return {
    kind = 'full',
    items = {
      {
        range = { start = { line = 0, character = 0 }, ['end'] = { line = 0, character = 5 } },
        message = message,
        severity = 1,
      },
    },
  }
end

scheduler.queue(client, buffer)
assert(#requests == 0, 'editing should not check diagnostics immediately')
assert(not vim.wait(200, function()
  return #requests > 0
end, 10), 'the idle delay should not run early')
vim.api.nvim_buf_set_lines(buffer, 0, -1, false, { 'const value = 0;' })
scheduler.queue(client, buffer)
assert(not vim.wait(400, function()
  return #requests > 0
end, 10), 'another edit should restart the idle delay')
assert(
  vim.wait(1000, function()
    return #requests == 1
  end, 10),
  'editing should check diagnostics after the idle delay'
)
assert(requests[1].method == 'textDocument/diagnostic', 'the idle check should request document diagnostics')
scheduler.queue(client, buffer)
assert(#cancelled == 0, 'duplicate change notifications must not cancel a current check')

vim.api.nvim_buf_set_lines(buffer, 0, -1, false, { 'const value = 2;' })
scheduler.queue(client, buffer)
vim.api.nvim_buf_set_lines(buffer, 0, -1, false, { 'const value = 3;' })
scheduler.queue(client, buffer)
assert(#cancelled == 1 and cancelled[1] == 1, 'superseded work should be cancelled once')
assert(not vim.wait(600, function()
  return #requests > 1
end, 10), 'cancelling must not start another check until the server replies')
requests[1].handler(nil, report 'stale')
assert(#vim.diagnostic.get(buffer) == 0, 'cancelled results must not publish stale errors')
assert(#requests == 2, 'only the latest edit should run once the old request completes')
requests[2].handler(nil, { kind = 'full', items = {} })

scheduler.queue(client, buffer, true)
assert(#requests == 3, 'saving should bypass the idle delay')
scheduler.queue(client, buffer, true)
assert(cancelled[2] == 3 and #requests == 3, 'saving during a check should cancel without overlapping requests')
scheduler.complete(client.id, 3)
assert(
  vim.wait(100, function()
    return #requests == 4
  end, 10),
  'a cancellation acknowledgement must release the slot even without a response callback'
)
requests[3].handler(nil, { kind = 'full', items = {} })
scheduler.queue(client, buffer, true)
assert(#requests == 4, 'a late callback must not release a newer active request')
scheduler.complete(client.id, 4)
assert(
  vim.wait(100, function()
    return #requests == 5
  end, 10),
  'the queued save should run when cancellation completes'
)
requests[5].handler(nil, { kind = 'full', items = {} })

local other_buffer = vim.api.nvim_create_buf(true, false)
vim.api.nvim_buf_set_name(other_buffer, vim.fn.tempname() .. '.ts')
vim.api.nvim_buf_set_lines(other_buffer, 0, -1, false, { 'export const other = 1;' })
scheduler.queue(client, buffer, true)
scheduler.queue(client, other_buffer, true)
assert(#requests == 6 and cancelled[4] == 6, 'saving another buffer must cancel without overlapping checks on the same server')
scheduler.complete(client.id, 6)
assert(
  vim.wait(100, function()
    return #requests == 7
  end, 10),
  'the most recent save should run next'
)
assert(requests[7].bufnr == other_buffer, 'the saved buffer should take priority')
requests[7].handler(nil, { kind = 'full', items = {} })
assert(
  vim.wait(1000, function()
    return #requests == 8
  end, 10),
  'checking another saved buffer must not lose work for the first buffer'
)
requests[8].handler(nil, { kind = 'full', items = {} })

scheduler.queue(client, buffer, true)
scheduler.queue(client, other_buffer)
scheduler.forget(other_buffer)
scheduler.forget(buffer)
vim.api.nvim_buf_delete(buffer, { force = true })
requests[9].handler(nil, report 'deleted')
assert(not vim.wait(600, function()
  return #requests > 9
end, 10), 'detaching buffers should discard queued work')
assert(#vim.diagnostic.get() == 0, 'deleted buffers must not publish diagnostics')

local other_client = vim.tbl_extend('force', client, { id = 456 })
scheduler.queue(client, other_buffer, true)
scheduler.queue(other_client, other_buffer, true)
assert(#requests == 11, 'independent servers should be able to check concurrently')
scheduler.remove_client(other_client.id)
requests[11].handler(nil, report 'closed')
assert(#vim.diagnostic.get() == 0, 'an exited client must not publish outstanding responses')
requests[10].handler(nil, report 'current')
assert(vim.diagnostic.get(other_buffer)[1].message == 'current', 'successful results should be published')

scheduler.queue(client, other_buffer)
assert(vim.diagnostic.get(other_buffer)[1].message == 'current', 'the idle delay should preserve visible diagnostics')
scheduler.queue(client, other_buffer, true)
scheduler.queue(client, other_buffer, true)
scheduler.complete(client.id, 12)
assert(
  vim.wait(100, function()
    return #requests == 13
  end, 10),
  'a save should replace cancelled work'
)
requests[12].handler(nil, report 'stale')
assert(vim.diagnostic.get(other_buffer)[1].message == 'current', 'cancellation and stale responses should preserve visible diagnostics')
requests[13].handler(nil, { kind = 'full', items = {} })
assert(#vim.diagnostic.get(other_buffer) == 0, 'a fresh clean report should clear resolved errors')

scheduler.queue(client, other_buffer, true)
requests[14].handler { code = vim.lsp.protocol.ErrorCodes.ServerCancelled, data = { retriggerRequest = true } }
assert(#requests == 14, 'server-requested retries should not spin immediately')
assert(
  vim.wait(1000, function()
    return #requests == 15
  end, 10),
  'a server-requested retry should run through the scheduler'
)
requests[15].handler(nil, report 'current')
scheduler.queue(client, other_buffer, true)
requests[16].handler { code = vim.lsp.protocol.ErrorCodes.ServerCancelled, data = { retriggerRequest = false } }
assert(not vim.wait(600, function()
  return #requests > 16
end, 10), 'a server cancellation that forbids retries must not retry')
assert(vim.diagnostic.get(other_buffer)[1].message == 'current', 'server cancellations should preserve the previous diagnostics')

scheduler.close()
vim.api.nvim_buf_delete(other_buffer, { force = true })
print 'diagnostic scheduler test passed'
