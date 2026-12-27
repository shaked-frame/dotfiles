-- Run: nvim --headless -u NONE -l scripts/install-mason.lua <package>...
-- Installs the Mason packages that are missing. `chezmoi apply` runs it with
-- `packages.mason` from home/.chezmoidata/packages.yaml.
vim.pack.add({ 'https://github.com/mason-org/mason.nvim' }, { confirm = false, load = true })
require('mason').setup()

local registry = require('mason-registry')
local missing = vim.tbl_filter(function(name) return not registry.is_installed(name) end, vim.list_slice(arg, 1))
if #missing == 0 then
  print('install-mason: up to date')
  return
end
-- Headless, this blocks until done and exits 1 on a failure.
require('mason.api.command').MasonInstall(missing)
