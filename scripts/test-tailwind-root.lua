-- Run: nvim --headless -n -i NONE -c "lua dofile('scripts/test-tailwind-root.lua')"
-- The Tailwind server's root and CSS entry point, in a frame checkout and outside one.
local tmp = vim.fn.tempname()
local ok, err = xpcall(function()
  assert(vim.wait(5000, function() return Config.later_pending == 0 end), 'Deferred config did not finish')

  local write = function(path, text)
    vim.fn.mkdir(vim.fs.dirname(tmp .. path), 'p')
    vim.fn.writefile({ text }, tmp .. path)
  end
  vim.fn.mkdir(tmp .. '/frame/.git', 'p')
  vim.fn.mkdir(tmp .. '/frame/frontend/apps/web', 'p')
  write('/frame/frontend/packages/plain/package.json', '{}')
  write('/frame/frontend/packages/plain/src/a.tsx', '')
  write('/frame/frontend/packages/ui/package.json', '{ "devDependencies": { "tailwindcss": "4" } }')
  write('/frame/frontend/packages/ui/src/a.tsx', '')
  vim.fn.mkdir(tmp .. '/other/.git', 'p')
  write('/other/package.json', '{}')
  write('/other/a.tsx', '')
  tmp = assert(vim.uv.fs_realpath(tmp))

  local config = vim.lsp.config.tailwindcss
  local check_root = function(file, want, why)
    local calls, got = 0, nil
    config.root_dir(vim.fn.bufadd(tmp .. file), function(dir)
      calls, got = calls + 1, dir
    end)
    assert(calls == 1, why .. ': on_dir ran ' .. calls .. ' times')
    assert(got == want, ('%s: want %s, got %s'):format(why, want, got))
  end
  local frame = tmp .. '/frame'
  local ui = frame .. '/frontend/packages/ui'
  check_root('/frame/frontend/packages/ui/src/a.tsx', ui, 'a package with a Tailwind marker is its own root')
  check_root('/frame/frontend/packages/plain/src/a.tsx', frame, 'a package without one falls back to the frame root')
  check_root('/other/a.tsx', nil, 'another repo without a marker has no root')

  for _, root in ipairs({ frame, ui }) do
    local resolved = { settings = {} }
    config.before_init({ rootUri = vim.uri_from_fname(root) }, resolved)
    local got = resolved.settings.tailwindCSS.experimental.configFile
    assert(
      got == ui .. '/src/styles/globals.css',
      ('CSS for root %s must come from its checkout, got %s'):format(root, got)
    )
  end
end, debug.traceback)

vim.fn.delete(tmp, 'rf')
if not ok then
  io.stderr:write(err .. '\n')
  vim.cmd('cquit 1')
end
print('TAILWIND ROOT OK')
vim.cmd('qa!')
