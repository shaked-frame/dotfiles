-- Run: nvim --headless -n -i NONE -c "lua dofile('scripts/test-wheel-scroll.lua')"
-- The wheel scrolls right only while a visible line is cut off at the right edge.
local getmousepos = vim.fn.getmousepos
local ok, err = xpcall(function()
  assert(vim.wait(5000, function() return Config.later_pending == 0 end), 'Deferred config did not finish')

  vim.cmd('enew')
  vim.wo.wrap = false
  local leftcol = function() return vim.fn.winsaveview().leftcol end
  -- 'm' so the mapping runs, 'x' so it has run by the time this returns.
  local wheel = function(dir) vim.api.nvim_feedkeys(vim.keycode('<ScrollWheel' .. dir .. '>'), 'mx', false) end
  local info = vim.fn.getwininfo(vim.api.nvim_get_current_win())[1]
  local text_width = info.width - info.textoff

  vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'short', 'longer, but it fits', 'x' })
  wheel('Right')
  assert(leftcol() == 0, 'lines that fit must not scroll, got leftcol ' .. leftcol())
  assert(vim.fn.line('.') == 1, 'a refused scroll must leave the cursor alone')

  local long = text_width + 20
  vim.api.nvim_buf_set_lines(0, 1, 2, false, { ('a'):rep(long) })
  wheel('Right')
  assert(leftcol() > 0, 'a cut-off line must scroll')
  for _ = 1, 50 do
    wheel('Right')
  end
  local past_end = leftcol() + text_width - long
  assert(past_end >= 0, 'scrolling must reach the end of the longest line')
  assert(past_end < 6, 'scrolling must stop once nothing is cut off, overshot by ' .. past_end)
  for _ = 1, 50 do
    wheel('Left')
  end
  assert(leftcol() == 0, 'the wheel must scroll back to the first column')

  -- The wheel scrolls the window under the pointer, not the current one.
  local long_win = vim.api.nvim_get_current_win()
  vim.cmd('vnew')
  vim.wo.wrap = false
  local press = vim.fn.maparg('<ScrollWheelRight>', 'n', false, true).callback
  local pointer_win = 0
  vim.fn.getmousepos = function() return { winid = pointer_win } end
  assert(press() == '', 'without a pointer the empty current window decides')
  pointer_win = long_win
  assert(press() == '<ScrollWheelRight>', 'the window under the pointer decides')
  pointer_win = vim.api.nvim_get_current_win()
  assert(press() == '', 'an empty window under the pointer must not scroll')
  vim.cmd('only!')
end, debug.traceback)

vim.fn.getmousepos = getmousepos
if not ok then
  io.stderr:write(err .. '\n')
  vim.cmd('cquit 1')
end
print('WHEEL SCROLL OK')
vim.cmd('qa!')
