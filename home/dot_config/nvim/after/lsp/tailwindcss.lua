-- Frame's Tailwind v4 entry point, from the checkout the server runs in.
local globals_css = function(root)
  local frontend = Config.frontend(root) or Config.frontend() or (vim.env.HOME .. '/frame/frontend')
  return frontend .. '/packages/ui/src/styles/globals.css'
end

-- The first match is nvim-lspconfig's file; this one is in 'after/'.
local stock = dofile(vim.api.nvim_get_runtime_file('lsp/tailwindcss.lua', false)[1])

return {
  -- Some frame packages use Tailwind classes without depending on `tailwindcss`,
  -- so the stock lookup finds no root for them.
  root_dir = function(buf, on_dir)
    stock.root_dir(buf, function(dir) on_dir(dir or Config.frame_root(vim.api.nvim_buf_get_name(buf))) end)
  end,
  settings = {
    tailwindCSS = { classFunctions = { 'cn', 'cva', 'clsx', 'twMerge' } },
  },
  -- Replaces the stock `before_init`, so it has to set `tabSize` too.
  before_init = function(params, config)
    config.settings = vim.tbl_deep_extend('keep', config.settings, {
      editor = { tabSize = vim.lsp.util.get_effective_tabstop() },
      tailwindCSS = { experimental = { configFile = globals_css(vim.uri.to_fname(params.rootUri)) } },
    })
  end,
}
