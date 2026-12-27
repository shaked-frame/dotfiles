-- Keymap catalog. What a mapping does lives in its own file ('21_pickers.lua',
-- '22_splits.lua', '23_terminal.lua', ...), reached at press time.

-- General mappings ===========================================================

-- Hyper key (the ZSA Voyager sends <M-C-S-D-*>). Neovim decodes Shift away:
-- letters arrive uppercase (`Hyper+p` as `<M-C-D-P>`), other keys lose it
-- (`Hyper+\` as `<M-C-D-\>`). Map the decoded form.
local H = function(key) return '<M-C-D-' .. key .. '>' end

local nmap = function(lhs, rhs, desc) vim.keymap.set('n', lhs, rhs, { desc = desc }) end

nmap('[p', '<Cmd>exe "iput! " . v:register<CR>', 'Paste Above')
nmap(']p', '<Cmd>exe "iput "  . v:register<CR>', 'Paste Below')

nmap('H', '<Cmd>bprevious<CR>', 'Previous buffer')
nmap('L', '<Cmd>bnext<CR>', 'Next buffer')

nmap('<Leader><Leader>', function() Config.Pickers.buffers() end, 'Buffers')

local multicursor_ns = vim.api.nvim_create_namespace('nvim.multicursor')
local has_multicursors = function() return #vim.api.nvim_buf_get_extmarks(0, multicursor_ns, 0, -1, { limit = 1 }) > 0 end
local clear_multicursors = function() vim.api.nvim_buf_clear_namespace(0, multicursor_ns, 0, -1) end
nmap('<Esc>', function()
  if vim.v.hlsearch == 1 then vim.cmd('nohlsearch') end
  vim.lsp.buf.clear_references()
  clear_multicursors()
end, 'Clear highlights and multicursors')

-- Multicursor (VS Code: `cmd-d`). `1Q` forces a cursor here, so repeating
-- `<C-n>` never toggles one off; `*` jumps to the next match.
nmap('<C-n>', '1Q*', 'Multicursor: add next match')

-- Charwise/linewise Visual `I`/`A` edit every selected line: `Q` puts a cursor
-- on each, cleared on leaving Insert mode. Blockwise keeps the built-in.
local insert_on_each_line = function(key)
  return function()
    if not vim.fn.mode():match('^[vV]') then return key end
    vim.api.nvim_create_autocmd('InsertLeave', {
      buf = 0,
      once = true,
      desc = 'Clear multicursors',
      callback = function() vim.schedule(clear_multicursors) end,
    })
    return 'Q' .. key
  end
end
vim.keymap.set('x', 'I', insert_on_each_line('I'), { expr = true, desc = 'Insert on each line' })
vim.keymap.set('x', 'A', insert_on_each_line('A'), { expr = true, desc = 'Append on each line' })

-- Splits (Zed: `s s` SplitDown, `s v` SplitAndMoveRight, `s h`/`s l` move item)
nmap('ss', '<Cmd>split<CR>', 'Split horizontally')
nmap('sv', function() Config.Splits.split_and_move('vsplit') end, 'Split and move buffer right')
nmap('sl', function() Config.Splits.move_to_side('l') end, 'Move buffer to right split')
nmap('sh', function() Config.Splits.move_to_side('h') end, 'Move buffer to left split')

-- Zed: `g w` = HelixJumpToWord
nmap('gw', function() MiniJump2d.start(MiniJump2d.builtin_opts.word_start) end, 'Jump to word')

local pick_lsp_references = function()
  vim.cmd.cclose()
  vim.cmd.lclose()
  Snacks.picker.lsp_references()
end

nmap('gd', '<Cmd>lua vim.lsp.buf.definition()<CR>', 'Go to definition')
nmap('gD', '<Cmd>lua vim.lsp.buf.declaration()<CR>', 'Go to declaration')
nmap('gy', '<Cmd>lua vim.lsp.buf.type_definition()<CR>', 'Go to type definition')
nmap('grr', pick_lsp_references, 'References')
nmap('gri', '<Cmd>lua vim.lsp.buf.implementation()<CR>', 'Go to implementation')
nmap('K', function()
  local line = vim.api.nvim_win_get_cursor(0)[1] - 1
  local diagnostics = vim.diagnostic.get(0, { lnum = line })

  if #diagnostics > 0 then
    vim.diagnostic.open_float({ scope = 'line' })
  else
    vim.lsp.buf.hover()
  end
end, 'Show diagnostics or hover')
-- `gr` alone is the replace operator ('mini.operators'), so typing this
-- slowly waits out 'timeoutlen'; `graq` (replace around quote) needs no pause.
nmap('gra', '<Cmd>lua vim.lsp.buf.code_action()<CR>', 'Actions')

vim.keymap.set({ 'n', 'x' }, '$', 'g_', { desc = 'End of line (last char)' })
vim.keymap.set({ 'n', 'x' }, '^', '0', { desc = 'Start of line (column 0)' })

-- In a CodeDiff tab either pane can be a git revision, which mini.diff never
-- attaches to and would error on.
local goto_hunk = function(direction)
  if vim.t.codediff then
    require('codediff')[direction .. '_hunk']()
  elseif MiniDiff.get_buf_data() then
    MiniDiff.goto_hunk(direction)
  else
    return vim.notify('No git hunks in this buffer', vim.log.levels.INFO)
  end
  vim.cmd('normal! zz')
end
nmap('[h', function() goto_hunk('prev') end, 'Previous hunk')
nmap(']h', function() goto_hunk('next') end, 'Next hunk')
nmap(H('P'), function() goto_hunk('next') end, 'Next hunk')

-- Rex sends these only while Neovim is focused, and gets them back at a split
-- edge.
nmap(H('6'), function() Config.Splits.resize('h') end, 'Resize: border left')
nmap(H('7'), function() Config.Splits.resize('k') end, 'Resize: border up')
nmap(H('8'), function() Config.Splits.resize('j') end, 'Resize: border down')
nmap(H('9'), function() Config.Splits.resize('l') end, 'Resize: border right')

nmap(H('\\'), function()
  vim.diagnostic.jump({ count = 1, float = true })
  vim.cmd('normal! zz')
end, 'Next diagnostic')

vim.keymap.set({ 'n', 't' }, '<C-/>', function() Config.Terminal.toggle() end, { desc = 'Toggle terminal dock' })
-- Windows' console layer delivers Ctrl-/ as Ctrl-_. WSL only: on macOS Ctrl-_
-- stays zsh's undo.
if vim.fn.has('wsl') == 1 then
  vim.keymap.set({ 'n', 't' }, '<C-_>', function() Config.Terminal.toggle() end, { desc = 'Toggle terminal dock' })
end

-- Off a path these return the original mouse key, so selection still works.
for _, key in ipairs({ '<2-LeftMouse>', '<C-LeftMouse>' }) do
  vim.keymap.set(
    { 'n', 't' },
    key,
    function() return Config.TerminalLinks.mouse(key) end,
    { expr = true, desc = 'Open terminal file at mouse' }
  )
end

-- Without 'wrap' the built-in wheel slides the view until the longest visible
-- line has left the window, even when every line fits.
local scroll_right_if_cut_off = function()
  local win = vim.fn.getmousepos().winid
  local info = vim.fn.getwininfo(win ~= 0 and win or vim.api.nvim_get_current_win())[1]
  local last_col = info.leftcol + info.width - info.textoff
  for lnum = info.topline, info.botline do
    if vim.fn.virtcol({ lnum, '$' }, false, info.winid) - 1 > last_col then return '<ScrollWheelRight>' end
  end
  return ''
end
vim.keymap.set(
  { 'n', 'x', 'i' },
  '<ScrollWheelRight>',
  scroll_right_if_cut_off,
  { expr = true, desc = 'Scroll right while a line is cut off' }
)

vim.keymap.set({ 'n', 't' }, '<C-h>', function() Config.Splits.navigate('h') end, { desc = 'Go to left window/pane' })
vim.keymap.set({ 'n', 't' }, '<C-j>', function() Config.Splits.navigate('j') end, { desc = 'Go to lower window/pane' })
vim.keymap.set({ 'n', 't' }, '<C-k>', function() Config.Splits.navigate('k') end, { desc = 'Go to upper window/pane' })
-- Keeps its built-in role (`:h mcursor-clear`) while the buffer has cursors.
vim.keymap.set({ 'n', 't' }, '<C-l>', function()
  if vim.fn.mode() == 'n' and has_multicursors() then return clear_multicursors() end
  Config.Splits.navigate('l')
end, { desc = 'Clear multicursors, else go to right window/pane' })

nmap('-', function() Config.Explorer.open_at_file() end, 'Explore at file')

-- Leader mappings ============================================================
-- Where a pair has a global and a local version, lowercase is global and
-- uppercase local (`<Leader>fs` workspace symbols, `<Leader>fS` document).

-- Group names for 'mini.clue'. `scripts/smoke-keymaps.lua` fails when a group
-- is missing here.
Config.leader_group_clues = {
  { mode = 'n', keys = '<Leader>a', desc = '+AI' },
  { mode = 'n', keys = '<Leader>b', desc = '+Buffer' },
  { mode = 'n', keys = '<Leader>e', desc = '+Explore/Edit' },
  { mode = 'n', keys = '<Leader>f', desc = '+Find' },
  { mode = 'n', keys = '<Leader>g', desc = '+Git' },
  { mode = 'n', keys = '<Leader>gp', desc = '+Pull request' },
  { mode = 'n', keys = '<Leader>l', desc = '+Language' },
  { mode = 'n', keys = '<Leader>o', desc = '+Other' },
  { mode = 'n', keys = '<Leader>r', desc = '+Replace' },
  { mode = 'n', keys = '<Leader>s', desc = '+Session' },
  { mode = 'n', keys = '<Leader>t', desc = '+Terminal' },
  { mode = 'n', keys = '<Leader>v', desc = '+Visits' },
  { mode = 'n', keys = '<Leader>x', desc = '+Trouble' },

  { mode = 'x', keys = '<Leader>a', desc = '+AI' },
  { mode = 'x', keys = '<Leader>f', desc = '+Find' },
  { mode = 'x', keys = '<Leader>g', desc = '+Git' },
  { mode = 'x', keys = '<Leader>l', desc = '+Language' },
  { mode = 'x', keys = '<Leader>r', desc = '+Replace' },
}

-- One line per mapping, aligned by hand.
-- stylua: ignore start
local nmap_leader = function(suffix, rhs, desc)
  vim.keymap.set('n', '<Leader>' .. suffix, rhs, { desc = desc })
end
local xmap_leader = function(suffix, rhs, desc)
  vim.keymap.set('x', '<Leader>' .. suffix, rhs, { desc = desc })
end

-- b: buffer ------------------------------------------------------------------
local new_scratch_buffer = function()
  vim.api.nvim_win_set_buf(0, vim.api.nvim_create_buf(true, true))
end
-- Unloaded buffers count too: a session restore, `nvim a b c` and `:badd` list
-- files without loading them.
local close_other_buffers = function()
  local current = vim.api.nvim_get_current_buf()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if buf ~= current and vim.bo[buf].buflisted then
      MiniBufremove.delete(buf)
    end
  end
end

-- Unsaved, or different from the Git index or HEAD.
local has_changes = function(buf)
  if vim.bo[buf].modified then return true end
  local diff_data = MiniDiff.get_buf_data(buf)
  if diff_data and #diff_data.hunks > 0 then return true end
  local git_data = MiniGit.get_buf_data(buf)
  if git_data and git_data.status then return git_data.status ~= '  ' and git_data.status ~= '!!' end

  -- 'mini.git' tracks only buffers it has seen loaded.
  local name = vim.api.nvim_buf_get_name(buf)
  if name == '' then return false end
  local res = vim.system({ 'git', '-C', vim.fs.dirname(name), 'status', '--porcelain', '--', name }, { text = true }):wait()
  return res.code == 0 and vim.trim(res.stdout) ~= ''
end

local close_clean_buffers = function()
  local closed = 0
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.bo[buf].buflisted and vim.bo[buf].buftype == '' and not has_changes(buf) then
      MiniBufremove.delete(buf)
      closed = closed + 1
    end
  end
  vim.notify(string.format('Closed %d clean buffer%s', closed, closed == 1 and '' or 's'), vim.log.levels.INFO)
end

nmap_leader('ba', '<Cmd>b#<CR>', 'Alternate')
nmap_leader('bd', '<Cmd>lua MiniBufremove.delete()<CR>', 'Delete')
nmap_leader('bD', '<Cmd>lua MiniBufremove.delete(0, true)<CR>', 'Delete!')
nmap_leader('bg', function() Config.Pickers.buffer_lines() end, 'Grep open buffers')
nmap_leader('bm', close_clean_buffers, 'Only modified (git)')
nmap_leader('bn', '<Cmd>enew<CR>', 'New file')
nmap_leader('bo', close_other_buffers, 'Only current')
nmap_leader('bs', new_scratch_buffer, 'Scratch')
nmap_leader('bw', '<Cmd>lua MiniBufremove.wipeout()<CR>', 'Wipeout')
nmap_leader('bW', '<Cmd>lua MiniBufremove.wipeout(0, true)<CR>', 'Wipeout!')

-- e: explore and edit --------------------------------------------------------
local plugin_file = function(command, filename)
  return string.format('<Cmd>%s %s/plugin/%s<CR>', command, vim.fn.stdpath('config'), filename)
end

nmap_leader('eb', function() Snacks.picker.lsp_symbols({ filter = { default = true } }) end, 'Outline (symbols)')
nmap_leader('ed', function() Config.Explorer.open_cwd() end, 'Directory')
nmap_leader('ee', function() Snacks.explorer() end, 'File tree')
nmap_leader('ef', function() Config.Explorer.open_at_file() end, 'File directory')
nmap_leader('ei', '<Cmd>edit $MYVIMRC<CR>', 'init.lua')
nmap_leader('ek', plugin_file('edit', '20_keymaps.lua'), 'Keymaps config')
nmap_leader('em', plugin_file('edit', '30_mini.lua'), 'MINI config')
nmap_leader('en', '<Cmd>lua MiniNotify.show_history()<CR>', 'Notifications')
nmap_leader('eM', '<Cmd>messages<CR>', 'Messages (native)')
nmap_leader('eo', plugin_file('edit', '10_options.lua'), 'Options config')
nmap_leader('ep', plugin_file('edit', '40_plugins.lua'), 'Plugins config')
nmap_leader('eq', function() require('quicker').toggle() end, 'Quickfix list')
nmap_leader('eQ', function() require('quicker').toggle({ loclist = true }) end, 'Location list')
nmap_leader('eR', plugin_file('source', '20_keymaps.lua'), 'Reload keymaps')

-- f: find --------------------------------------------------------------------
nmap_leader('f/', function() Snacks.picker.search_history() end, '"/" history')
nmap_leader('f:', function() Snacks.picker.command_history() end, '":" history')
nmap_leader('fa', function() Config.Pickers.git_diff({ staged = true, group = false }) end, 'Added hunks (all)')
nmap_leader('fA', function() Config.Pickers.git_diff({ staged = true, group = false }, true) end, 'Added hunks (buf)')
nmap_leader('fb', function() Config.Pickers.buffers() end, 'Buffers')
nmap_leader('fc', function() Config.Pickers.git_log() end, 'Commits (all)')
nmap_leader('fC', function() Config.Pickers.git_log(true) end, 'Commits (buf)')
nmap_leader('fd', function() Snacks.picker.diagnostics({ filter = { cwd = false } }) end, 'Diagnostic workspace')
nmap_leader('fD', function() Snacks.picker.diagnostics_buffer() end, 'Diagnostic buffer')
nmap_leader('ff', function() Snacks.picker.files() end, 'Files')
nmap_leader('fF', function() Config.Pickers.files_all() end, 'Files (hidden+ignored)')
nmap_leader('fg', function() Snacks.picker.grep() end, 'Grep live')
nmap_leader('fG', function() Snacks.picker.grep({ search = vim.fn.expand('<cword>'), live = false, regex = false }) end, 'Grep current word')
xmap_leader('fg', function()
  local text = vim.trim((table.concat(Config.visual_selection(), ' '):gsub('%s+', ' ')))
  if text == '' then return end
  Snacks.picker.grep({ search = text, live = false, regex = false })
end, 'Grep selection')
nmap_leader('fe', function() Config.Pickers.frontend_files() end, 'Files (frontend)')
nmap_leader('fE', function() Config.Pickers.frontend_grep() end, 'Grep (frontend)')
nmap_leader('fh', function() Snacks.picker.help() end, 'Help tags')
nmap_leader('fk', function() Config.Pickers.keymaps() end, 'Keymaps')
nmap_leader('fH', function() Snacks.picker.highlights() end, 'Highlight groups')
nmap_leader('fl', function() Config.Pickers.buffer_lines() end, 'Lines (all)')
nmap_leader('fL', function() Snacks.picker.lines() end, 'Lines (buf)')
nmap_leader('fm', function() Config.Pickers.git_diff({ staged = false, group = false }) end, 'Modified hunks (all)')
nmap_leader('fM', function() Config.Pickers.git_diff({ staged = false, group = false }, true) end, 'Modified hunks (buf)')
nmap_leader('fr', function() Snacks.picker.resume() end, 'Resume')
nmap_leader('fR', function() Snacks.picker.lsp_references() end, 'References (LSP)')
nmap_leader('fs', function() Snacks.picker.lsp_workspace_symbols({ filter = { default = true } }) end, 'Symbols workspace (live)')
nmap_leader('fS', function() Snacks.picker.lsp_symbols({ filter = { default = true } }) end, 'Symbols document')
nmap_leader('fv', function() Config.Pickers.visits('') end, 'Visit paths (all)')
nmap_leader('fV', function() Config.Pickers.visits(nil) end, 'Visit paths (cwd)')

-- g: git ---------------------------------------------------------------------
local stage_buffer = function()
  local buf = vim.api.nvim_get_current_buf()
  local data = MiniDiff.get_buf_data(buf)
  if data and #data.hunks > 0 then
    MiniDiff.do_hunks(buf, 'apply')
    vim.notify('Staged buffer hunks', vim.log.levels.INFO)
  else
    vim.cmd('Git add -- %')
    vim.notify('Staged ' .. vim.fn.expand('%:.'), vim.log.levels.INFO)
  end
end

local restore_buffer = function()
  local ok, err = pcall(MiniDiff.do_hunks, vim.api.nvim_get_current_buf(), 'reset')
  if not ok then vim.notify(tostring(err), vim.log.levels.WARN) end
end

nmap_leader('ga', function() Config.Pickers.git_diff({ staged = true, group = true }) end, 'Added diff')
nmap_leader('gA', function() Config.Pickers.git_diff({ staged = true, group = true }, true) end, 'Added diff buffer')
nmap_leader('gb', '<Cmd>Git blame -- %<CR>', 'Blame buffer')
nmap_leader('gc', '<Cmd>Git commit<CR>', 'Commit')
nmap_leader('gC', '<Cmd>Git commit --amend<CR>', 'Commit amend')
vim.keymap.set('x', '<Leader>gc', function() return MiniDiff.operator('apply') end, { expr = true, desc = 'Stage selection' })
nmap_leader('gd', function() Config.Pickers.git_diff({ group = true }) end, 'Diff files')
nmap_leader('gD', function() Config.Pickers.git_diff({ group = true }, true) end, 'Diff buffer')
vim.keymap.set('n', '<Leader>gh', function() return MiniDiff.operator('apply') .. 'gh' end, { expr = true, remap = true, desc = 'Stage hunk' })
vim.keymap.set('x', '<Leader>gh', function() return MiniDiff.operator('apply') end, { expr = true, desc = 'Stage selection' })
nmap_leader('gl', function() Config.Pickers.git_log() end, 'Log')
nmap_leader('gL', function() Config.Pickers.git_log(true) end, 'Log buffer')
nmap_leader('go', '<Cmd>lua MiniDiff.toggle_overlay()<CR>', 'Toggle overlay')
vim.keymap.set('n', '<Leader>gr', function() return MiniDiff.operator('reset') .. 'gh' end, { expr = true, remap = true, desc = 'Restore hunk' })
vim.keymap.set('x', '<Leader>gr', function() return MiniDiff.operator('reset') end, { expr = true, desc = 'Restore selection' })
nmap_leader('gR', restore_buffer, 'Restore buffer')
nmap_leader('gs', '<Cmd>lua MiniGit.show_at_cursor()<CR>', 'Show at cursor')
nmap_leader('gS', stage_buffer, 'Stage buffer')
nmap_leader('gu', function()
  if vim.t.codediff then
    vim.cmd('tabclose')
  else
    vim.cmd('CodeDiff')
  end
end, 'Uncommitted changes')
-- The host opens worktrees, so there is nothing to map outside one.
if require('config.host').kind() then
  nmap_leader('gw', function() require('config.host').pick_worktree() end, 'Worktrees')
end

xmap_leader('gs', '<Cmd>lua MiniGit.show_at_cursor()<CR>', 'Show at selection')

-- l: language ----------------------------------------------------------------
nmap_leader('la', '<Cmd>lua vim.lsp.buf.code_action()<CR>', 'Actions')
nmap_leader('ld', '<Cmd>lua vim.diagnostic.open_float()<CR>', 'Diagnostic popup')
nmap_leader('lf', '<Cmd>lua require("conform").format()<CR>', 'Format')
nmap_leader('li', '<Cmd>lua vim.lsp.buf.implementation()<CR>', 'Implementation')
nmap_leader('lh', '<Cmd>lua vim.lsp.buf.hover()<CR>', 'Hover')
nmap_leader('ll', '<Cmd>lua vim.lsp.codelens.run()<CR>', 'Lens')
-- Leaves the command line open (no `<CR>`): inc-rename previews while typing.
vim.keymap.set('n', '<Leader>lr', function() return ':IncRename ' .. vim.fn.expand('<cword>') end,
  { expr = true, desc = 'Rename' })
nmap_leader('lR', pick_lsp_references, 'References')
nmap_leader('ls', '<Cmd>lua vim.lsp.buf.definition()<CR>', 'Source definition')
nmap_leader('lt', '<Cmd>lua vim.lsp.buf.type_definition()<CR>', 'Type definition')

xmap_leader('la', '<Cmd>lua vim.lsp.buf.code_action()<CR>', 'Actions')
xmap_leader('lf', '<Cmd>lua require("conform").format()<CR>', 'Format selection')

-- Windows (Zed: `space m` and `space M` ToggleZoom, `space m f`
-- OpenModifiedFiles, `space =` ResetPaneSizes)
nmap_leader('m', '<Cmd>lua MiniMisc.zoom()<CR>', 'Zoom toggle')
nmap_leader('mf', function() Snacks.picker.git_status() end, 'Modified files')
nmap_leader('=', '<Cmd>wincmd =<CR>', 'Equalize window sizes')
nmap_leader('M', '<Cmd>lua MiniMisc.zoom()<CR>', 'Maximize (zoom) window')

-- r: replace -----------------------------------------------------------------
nmap_leader('rr', '<Cmd>GrugFar<CR>', 'Search and replace')
xmap_leader('rr', function() require('grug-far').with_visual_selection() end, 'Search and replace selection')
nmap_leader('rw', function()
  require('grug-far').open({ prefills = { search = vim.fn.expand('<cword>') } })
end, 'Replace current word')

local map_replace_in = function(suffix, where, get_paths)
  local opts = function() return { prefills = { paths = get_paths() } } end
  nmap_leader(suffix, function() require('grug-far').open(opts()) end, 'Replace in ' .. where)
  xmap_leader(suffix, function() require('grug-far').with_visual_selection(opts()) end, 'Replace selection in ' .. where)
end
map_replace_in('rf', 'current file', function() return vim.fn.expand('%') end)
map_replace_in('rb', 'open buffers', function() return '<buflist>' end)
map_replace_in('rq', 'quickfix files', function() return '<qflist>' end)

-- x: trouble -----------------------------------------------------------------
nmap_leader('xx', '<Cmd>Trouble diagnostics toggle<CR>', 'Diagnostics')
nmap_leader('xX', '<Cmd>Trouble diagnostics toggle filter.buf=0<CR>', 'Diagnostics buffer')
nmap_leader('xq', '<Cmd>Trouble qflist toggle<CR>', 'Quickfix')
nmap_leader('xl', '<Cmd>Trouble loclist toggle<CR>', 'Location list')
nmap_leader('xr', '<Cmd>Trouble lsp_references toggle<CR>', 'References')

-- o: other -------------------------------------------------------------------
-- `<Leader>o` itself opens a line below; 'mini.clue' keeps the submenu, so
-- there it takes `<Leader>o<CR>`.
local open_without_comment = function(key)
  return function()
    return '<Cmd>setlocal formatoptions-=o<CR>' .. key
      .. '<Cmd>setlocal formatoptions=' .. vim.bo.formatoptions .. '<CR>'
  end
end
vim.keymap.set('n', '<Leader>o', open_without_comment('o'), { expr = true, desc = 'Open below without comment' })
vim.keymap.set('n', '<Leader>O', open_without_comment('O'), { expr = true, desc = 'Open above without comment' })

nmap_leader('ob', function() Config.toggle_transparency() end, 'Transparent background')
nmap_leader('oc', '<Cmd>TSContext toggle<CR>', 'Treesitter context')
nmap_leader('or', '<Cmd>lua MiniMisc.resize_window()<CR>', 'Resize to default width')
nmap_leader('ot', '<Cmd>lua MiniTrailspace.trim()<CR>', 'Trim trailspace')

-- s: session -----------------------------------------------------------------
nmap_leader('sd', '<Cmd>lua MiniSessions.select("delete")<CR>', 'Delete')
nmap_leader('sn', '<Cmd>lua vim.ui.input({ prompt = "Session name: " }, MiniSessions.write)<CR>', 'New')
nmap_leader('sr', '<Cmd>lua MiniSessions.select("read")<CR>', 'Read')
nmap_leader('sR', '<Cmd>lua MiniSessions.restart()<CR>', 'Restart')
nmap_leader('sw', '<Cmd>lua MiniSessions.write()<CR>', 'Write current')

-- t: terminal ----------------------------------------------------------------
nmap_leader('tt', function() Config.Terminal.toggle() end, 'Toggle dock')
nmap_leader('tn', function() Config.Terminal.new() end, 'New tab')
nmap_leader('tx', function() Config.Terminal.close() end, 'Close tab')
nmap_leader('tr', function() Config.Terminal.rename() end, 'Rename tab')
nmap_leader('tl', function() Config.Terminal.next() end, 'Next tab')
nmap_leader('th', function() Config.Terminal.prev() end, 'Previous tab')
nmap_leader('tf', function() Config.Terminal.pick() end, 'Pick tab')
nmap_leader('tv', function() Config.Terminal.toggle() end, 'Toggle dock')

-- v: visits ------------------------------------------------------------------
nmap_leader('vc', function() Config.Pickers.visits('', 'core', 'Core visits (all)') end, 'Core visits (all)')
nmap_leader('vC', function() Config.Pickers.visits(nil, 'core', 'Core visits (cwd)') end, 'Core visits (cwd)')
nmap_leader('vv', '<Cmd>lua MiniVisits.add_label("core")<CR>', 'Add "core" label')
nmap_leader('vV', '<Cmd>lua MiniVisits.remove_label("core")<CR>', 'Remove "core" label')
nmap_leader('vl', '<Cmd>lua MiniVisits.add_label()<CR>', 'Add label')
nmap_leader('vL', '<Cmd>lua MiniVisits.remove_label()<CR>', 'Remove label')
-- stylua: ignore end
