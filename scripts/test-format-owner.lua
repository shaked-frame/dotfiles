-- Run: nvim --headless -n -i NONE -c "lua dofile('scripts/test-format-owner.lua')"
-- What format on save runs: 'oxfmt' for CSS and Markdown, nothing for SCSS and
-- YAML, whose servers must not become conform's fallback.
local tmp = vim.fn.tempname()
local ok, err = xpcall(function()
  assert(vim.wait(5000, function() return Config.later_pending == 0 end), 'Deferred config did not finish')
  vim.fn.mkdir(tmp .. '/.git', 'p')
  tmp = assert(vim.uv.fs_realpath(tmp))

  local check = function(name, server, want)
    vim.fn.writefile({ '' }, tmp .. '/' .. name)
    vim.cmd.edit(tmp .. '/' .. name)
    if server then
      local ready = function()
        local client = vim.lsp.get_clients({ bufnr = 0, name = server })[1]
        return client and client.initialized
      end
      assert(vim.wait(10000, ready, 20), server .. ' did not attach to ' .. name)
    end
    local formatters, lsp = require('conform').list_formatters_to_run(0)
    local got = vim.tbl_map(function(f) return f.name end, formatters)
    if lsp then table.insert(got, 'lsp') end
    assert(vim.deep_equal(got, want), ('%s: want %s, got %s'):format(name, vim.inspect(want), vim.inspect(got)))
  end
  check('a.css', 'cssls', { 'oxfmt' })
  check('a.md', nil, { 'oxfmt' })
  check('a.scss', 'cssls', {})
  check('a.yml', 'yamlls', {})
end, debug.traceback)

vim.fn.delete(tmp, 'rf')
if not ok then
  io.stderr:write(err .. '\n')
  vim.cmd('cquit 1')
end
print('FORMAT OWNER OK')
vim.cmd('qa!')
