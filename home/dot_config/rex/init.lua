-- Docs: https://www.superlogical.com/rex/docs/customize/config
-- Reload after editing: rex config reload  (or ctrl+alt+,)
--
-- API terms: a tab is a session "window", a pane is a "block", a floating pane
-- is a "layer".
--
-- Every Rex key is a ctrl+alt chord, except alt+cmd+i. Hyper belongs to Raycast,
-- except the keys Rex only forwards to Neovim: Hyper+6/7/8/9, \ and p.

local T = "com.superlogical.terminal"
local SHELL = "com.superlogical.terminal.shell"
local HYPER = "cmd+ctrl+alt+shift+"
local AGENTS = { claude = true, codex = true }
local VIM_KEYS = { h = "left", j = "down", k = "up", l = "right" }

-- Helpers =====================================================================

--- Rex calls return `nil, err`; raise the error as the action's result instead.
local function must(value, err)
	if err then
		error(err, 0)
	end
	return value
end

--- Name of a foreground process, e.g. "nvim" or "claude". `name` alone is not
--- reliable: Claude Code's native binary reports its version there.
local function program_name(fg)
	local n = fg.script or fg.argv0 or fg.name or ""
	return n:gsub("^%-", ""):match("[^/]+$")
end

--- The focused program in a terminal block: its name and its process.
local function fg_program(block_id)
	local p = block_id and rex.block.call(T, "process", { block_id = block_id })
	local fg = p and p.foreground
	if fg then
		return program_name(fg), fg
	end
end

local function is_vim(block_id)
	local prog = fg_program(block_id)
	return prog == "nvim" or prog == "vim"
end

local function is_agent(block_id)
	return AGENTS[fg_program(block_id) or ""] == true
end

--- Type bytes into a terminal.
local function write(block_id, bytes)
	rex.block.call(T, "write", { block_id = block_id, data = bytes })
end

--- Directory of the focused program. Not the terminal's OSC 7 `pwd`: that is the
--- shell's, which goes stale once a program like nvim `:cd`s elsewhere.
local function fg_cwd(block_id)
	local _, fg = fg_program(block_id)
	return fg and fg.cwd
end

local function active_window()
	local view = must(rex.session.view({}))
	for _, w in ipairs(view.windows) do
		if w.window_id == view.active_window_id then
			return w
		end
	end
end

--- Every block in the tiled layer(s) of a window, and with `floats` those in its
--- floating panes too.
local function window_blocks(w, floats)
	local out = {}
	for _, layer in ipairs(w and w.layers or {}) do
		if layer.kind == "tiled" or floats then
			for _, b in ipairs(layer.blocks or {}) do
				table.insert(out, b)
			end
		end
	end
	return out
end

--- A shell that types `cmd` on start, so quitting the program leaves a shell
--- behind instead of closing the pane.
local function shell_running(cmd, cwd)
	return rex.layout.block({
		flavor = SHELL,
		options = { cwd = cwd, initial_input = cmd and (cmd .. "\n") or nil },
	})
end

--- The editor | agent layout every worktree session starts with.
local function dev_layout(cwd)
	return rex.layout.horizontal(0.55, shell_running("nvim", cwd), shell_running("claude", cwd))
end

--- Open `command` (nil = interactive shell) in a centered floating layer,
--- starting in the focused pane's directory. Closes when the program exits.
local function open_float(ctx, command, w, h, label)
	must(rex.session.new_layer({
		bounds = { (1 - w) / 2, (1 - h) / 2, w, h },
		focus = true,
		layout = rex.layout.block({
			flavor = SHELL,
			label = label,
			options = { command = command, cwd = fg_cwd(ctx.block_id) },
		}),
	}))
end

--- Minimize the float labelled `label` in this tab, or restore it if it is
--- minimized. False when the tab has no such float.
local function toggle_minimized(win, label)
	for _, layer in ipairs(win.layers or {}) do
		local b = layer.kind == "floating" and (layer.blocks or {})[1]
		if b and b.label == label then
			local minimized = layer.state == "minimized"
			must(rex.session.set_layer_state({
				layer_id = layer.layer_id,
				state = minimized and "normal" or "minimized",
				focus = minimized,
			}))
			return true
		end
	end
	return false
end

--- Show or minimize a named floating pane that keeps running while minimized.
--- There is one per session: opening it from another tab brings it along.
local function toggle_float(ctx, name, command, w, h)
	local label = "float:" .. name
	local win = active_window()

	local found
	for _, b in ipairs(must(rex.session.list_blocks({})).blocks or {}) do
		if b.label == label then
			found = b
		end
	end
	if found == nil then
		return open_float(ctx, command, w, h, label)
	end

	if found.placement ~= "detached" then
		if found.window_id == win.window_id and toggle_minimized(win, label) then
			return
		end
		rex.session.detach_block({ block_id = found.block_id })
	end

	-- A detached block can't be floated directly: place it as a split first.
	local anchor = window_blocks(win)[1]
	if anchor == nil then
		error("no tiled pane in this tab to place the float beside", 0)
	end
	must(rex.session.move_block({
		block_id = found.block_id,
		anchor_block_id = anchor.block_id,
		direction = "horizontal",
		side = "after",
	}))
	must(rex.session.float_block({
		block_id = found.block_id,
		bounds = { (1 - w) / 2, (1 - h) / 2, w, h },
	}))
	must(rex.session.focus_block({ block_id = found.block_id }))
end

-- Panes =======================================================================

-- ctrl+h/j/k/l moves between Rex panes, but goes to Neovim when it is focused.
-- Neovim hands focus back at a split edge by running `rex focus <dir>` (see
-- nvim/plugin/22_splits.lua). Returning false sends the key to the terminal.
for key, dir in pairs(VIM_KEYS) do
	rex.bind("ctrl+" .. key, function(ctx)
		if is_vim(ctx.block_id) then
			return false
		end
		rex.session.focus_direction({ direction = dir })
		return true
	end)

	rex.bind("ctrl+alt+shift+" .. key, "pane.move", { direction = dir })
end

rex.bind("ctrl+alt+d", "pane.split.right")
rex.bind("ctrl+alt+shift+d", "pane.split.down")

rex.bind("ctrl+alt+x", "pane.close")
rex.bind("ctrl+alt+z", "pane.zoom")
rex.bind("ctrl+alt+f", "pane.float")
rex.bind("ctrl+alt+tab", "pane.focus_next")

-- Resize mode. Exclusive, so stray keys don't reach the shell.
rex.mode("resize", { exclusive = true })
rex.bind("ctrl+alt+r", "client.mode.enter", { name = "resize" })
for key, dir in pairs(VIM_KEYS) do
	rex.bind("resize/" .. key, "pane.resize", { direction = dir })
	rex.bind("resize/shift+" .. key, "pane.resize", { direction = dir, amount = 15 })
end
rex.bind("resize/=", "pane.balance")
rex.bind("resize/enter", "client.mode.exit")
rex.bind("resize/q", "client.mode.exit")

-- Hyper+6/7/8/9 resize like Neovim's `Config.Splits.resize`. With Neovim focused
-- the key goes to Neovim as CSI-u (its `H('6')`..`H('9')` maps), which resizes its
-- own windows and sends `rex=true` back here when it has none that way.
local NVIM_RESIZE_KEYS = { left = "\27[54;15u", up = "\27[55;15u", down = "\27[56;15u", right = "\27[57;15u" }

local function contains(node, id)
	if node.block_id then
		return node.block_id == id
	end
	return node.split ~= nil and (contains(node.split.before, id) or contains(node.split.after, id))
end

local function first_leaf(node)
	if node.block_id then
		return node.block_id
	end
	return first_leaf(node.split.before)
end

--- Move the focused pane's border by `step` of the window: the one on its
--- right/bottom when a pane lies past it, else its left/top one.
local function resize_border(block_id, dir, step)
	local axis = (dir == "left" or dir == "right") and "horizontal" or "vertical"
	local border
	for _, layer in ipairs(active_window().layers or {}) do
		if layer.kind == "tiled" and layer.layout and contains(layer.layout, block_id) then
			local node = layer.layout
			while node.split do
				if node.split.direction == axis then
					border = node
				end
				node = contains(node.split.before, block_id) and node.split.before or node.split.after
			end
		end
	end
	if border == nil then
		return
	end

	local size = axis == "horizontal" and border.rect[3] or border.rect[4]
	local delta = step / size * ((dir == "left" or dir == "up") and -1 or 1)
	local ratio = math.max(0.05, math.min(0.95, border.split.ratio + delta))
	must(rex.session.resize_pane({
		before_block_id = first_leaf(border.split.before),
		after_block_id = first_leaf(border.split.after),
		direction = axis,
		ratio = ratio,
	}))
end

rex.action({
	name = "resize",
	title = "Resize Pane",
	args = { direction = "string", rex = "boolean?" },
	repeats = true,
	run = function(ctx, args)
		if not args.rex and is_vim(ctx.block_id) then
			return write(ctx.block_id, NVIM_RESIZE_KEYS[args.direction])
		end
		resize_border(ctx.block_id, args.direction, args.direction:match("^[lr]") and 0.03 or 0.05)
	end,
})
for key, dir in pairs({ ["6"] = "left", ["7"] = "up", ["8"] = "down", ["9"] = "right" }) do
	rex.bind(HYPER .. key, "resize", { direction = dir })
end

-- Tabs ========================================================================

rex.bind("ctrl+alt+c", "client.tab.new")
rex.bind("ctrl+alt+]", "client.tab.next")
rex.bind("ctrl+alt+[", "client.tab.previous")

-- Sessions ====================================================================

rex.bind("ctrl+alt+s", "session.switch")
rex.bind("ctrl+alt+n", "session.next")
rex.bind("ctrl+alt+p", "session.previous")

-- Misc ========================================================================

rex.bind("ctrl+alt+b", "client.sidebar.toggle")
rex.bind("ctrl+alt+,", "client.config.reload")
rex.bind("ctrl+alt+/", "client.find.open")

-- Shell prompts in the scrollback, from the OSC 133 marks that ~/.zshrc sends.
rex.bind("ctrl+alt+up", "client.prompt.previous")
rex.bind("ctrl+alt+down", "client.prompt.next")

-- Raw bytes, as in ghostty/config ==============================================

local function send(bytes)
	return function(ctx)
		if not ctx.block_id then
			return false
		end
		write(ctx.block_id, bytes)
		return true
	end
end

-- Hyper as CSI-u for Neovim's `H()` maps (docs/pane-chords.md).
rex.bind(HYPER .. "\\", send("\27[92;15u"))
rex.bind(HYPER .. "p", send("\27[112;15u"))

-- Line start/end like a macOS text field.
rex.bind("cmd+left", send("\27[H"))
rex.bind("cmd+right", send("\27[F"))

-- Floats ======================================================================

rex.action({
	name = "lazygit",
	title = "Toggle Lazygit",
	category = "Git",
	run = function(ctx)
		toggle_float(ctx, "lazygit", { "lazygit" }, 0.9, 0.9)
	end,
})
rex.bind("ctrl+alt+g", "lazygit")

rex.action({
	name = "scratch",
	title = "Toggle Scratch Terminal",
	run = function(ctx)
		toggle_float(ctx, "scratch", nil, 0.8, 0.8)
	end,
})
rex.bind("ctrl+alt+o", "scratch")

-- Focus this tab's float, restoring it if minimized; directional focus skips
-- floats. With several, each press goes to the next. Paired with Rex's own
-- alt+cmd+m (minimize), hence not a ctrl+alt chord.
rex.action({
	name = "focus_float",
	title = "Focus Floating Pane",
	run = function()
		local win = active_window()
		local floats, current = {}, 0
		for _, layer in ipairs(win.layers or {}) do
			local b = layer.kind == "floating" and (layer.blocks or {})[1]
			if b then
				table.insert(floats, b.block_id)
			end
		end
		-- Focusing can raise a layer, so order by id to keep the cycle stable.
		table.sort(floats)
		for i, id in ipairs(floats) do
			if id == win.focused_block_id then
				current = i
			end
		end
		if #floats == 0 then
			error("no floating pane in this tab", 0)
		end
		must(rex.session.focus_block({ block_id = floats[current % #floats + 1] }))
	end,
})
rex.bind("alt+cmd+i", "focus_float")

-- The pane's screen and scrollback, in a floating Neovim.
rex.action({
	name = "edit_scrollback",
	title = "Edit Scrollback in Neovim",
	run = function(ctx)
		local r = must(rex.block.call(T, "format", { block_id = ctx.block_id, format = "text", trim = true }))
		local path = os.tmpname() .. ".txt"
		local f = assert(io.open(path, "w"))
		f:write(r.content or "")
		f:close()
		open_float(ctx, { "nvim", "+", path }, 0.9, 0.9)
	end,
})
rex.bind("ctrl+alt+e", "edit_scrollback")

-- Agents ======================================================================

-- Open an agent to the right of the focused pane, in the same directory.
rex.action({
	name = "agent_split",
	title = "Open Agent Beside Pane",
	category = "Agents",
	args = { command = "string?" },
	run = function(ctx, args)
		must(rex.session.new_split({
			block_id = ctx.block_id,
			direction = "horizontal",
			side = "after",
			focus = true,
			layout = shell_running(args.command or "claude", fg_cwd(ctx.block_id)),
		}))
	end,
})
rex.bind("ctrl+alt+a", "agent_split")

-- Agent panes in this session, floating ones included, those in the caller's tab
-- first (`here`). Read by Neovim (nvim/lua/config/host.lua) through
-- `rex do list_agents --json`.
rex.action({
	name = "list_agents",
	title = "List Agent Panes",
	category = "Agents",
	run = function(ctx)
		local view = must(rex.session.view({}))
		local here, elsewhere = {}, {}
		for _, w in ipairs(view.windows) do
			local blocks = window_blocks(w, true)
			local in_tab = false
			for _, b in ipairs(blocks) do
				if b.block_id == ctx.block_id then
					in_tab = true
				end
			end
			for _, b in ipairs(blocks) do
				local prog = fg_program(b.block_id)
				if AGENTS[prog or ""] then
					table.insert(
						in_tab and here or elsewhere,
						{ block_id = b.block_id, window_id = w.window_id, program = prog, here = in_tab }
					)
				end
			end
		end
		for _, a in ipairs(elsewhere) do
			table.insert(here, a)
		end
		return { agents = here }
	end,
})

-- Zoom the agent pane in this tab, or (with editor=true) the first non-agent
-- pane, so the agent keeps running out of sight. Press again to restore.
rex.action({
	name = "zoom_agent",
	title = "Zoom Agent Pane",
	category = "Agents",
	args = { editor = "boolean?" },
	run = function(_, args)
		local w = active_window()
		for _, b in ipairs(window_blocks(w)) do
			if is_agent(b.block_id) ~= (args.editor == true) then
				rex.session.zoom_block({ window_id = w.window_id, block_id = b.block_id })
				return
			end
		end
	end,
})
rex.bind("ctrl+alt+m", "zoom_agent", { editor = true })

-- Move the agent, still running, between its own "Claude" tab and a split right of
-- nvim in the "Vim" tab. Rex can't make a tab around an existing block, so a
-- missing Claude tab starts with a placeholder shell that is closed afterwards.
rex.action({
	name = "agent_move",
	title = "Move Agent: Claude Tab / Vim Split",
	category = "Agents",
	run = function(ctx)
		local view = must(rex.session.view({}))

		local vim_w, claude_w, agent, agent_w
		for _, w in ipairs(view.windows) do
			local label = (w.label or ""):lower()
			if label == "vim" then
				vim_w = w
			elseif label == "claude" then
				claude_w = w
			end
			for _, b in ipairs(window_blocks(w)) do
				-- Prefer an agent in the active tab, else the session's first.
				if is_agent(b.block_id) and (agent == nil or w.window_id == view.active_window_id) then
					agent, agent_w = b, w
				end
			end
		end
		if agent == nil then
			error("no agent pane in this session", 0)
		end

		local function move_beside(anchor_id, ratio)
			must(rex.session.move_block({
				block_id = agent.block_id,
				anchor_block_id = anchor_id,
				direction = "horizontal",
				side = "after",
				ratio = ratio,
			}))
		end

		if vim_w and agent_w.window_id == vim_w.window_id then
			local others = claude_w and window_blocks(claude_w) or {}
			if #others > 0 then
				move_beside(others[#others].block_id)
			else
				local w = must(
					rex.session.new_window({ window_label = "Claude", layout = rex.layout.block({ flavor = SHELL }) })
				)
				local placeholder = w.block_ids[1]
				move_beside(placeholder)
				rex.call("block.close", { session_id = ctx.session_id, block_id = placeholder })
			end
		else
			if vim_w == nil then
				error("no Vim tab in this session", 0)
			end
			local blocks = window_blocks(vim_w)
			local anchor = blocks[1]
			for _, b in ipairs(blocks) do
				if fg_program(b.block_id) == "nvim" then
					anchor = b
					break
				end
			end
			move_beside(anchor.block_id, 0.55)
		end
		rex.session.focus_block({ block_id = agent.block_id })
	end,
})
rex.bind("ctrl+alt+v", "agent_move")

-- Worktrees ===================================================================
-- "Open worktree" and "worktree session" are defined in CONTEXT.md. `worktrees`
-- and `worktree_open` own the concept; two pickers only show and choose:
--   ctrl+alt+w         scripts/worktree-pick.sh in a float. It also creates
--                      worktrees with `wt`, whose hooks can outlast an action's
--                      30 seconds and need a terminal.
--   nvim `space g w`   vim.ui.select (nvim/lua/config/host.lua)
-- Switching the app's session from the CLI needs Remote Control (README.md).

--- The repo's worktrees as `{ path, branch?, detached }`, main checkout first.
local function git_worktrees(cwd)
	local r = must(rex.exec({ "git", "worktree", "list", "--porcelain" }, { cwd = cwd, timeout = 5 }))
	if not r.ok then
		error("not a Git repository: " .. cwd, 0)
	end
	local list, cur = {}, nil
	for line in (r.stdout .. "\n"):gmatch("(.-)\n") do
		local path = line:match("^worktree (.+)")
		if path then
			cur = { path = path, detached = false }
			table.insert(list, cur)
		elseif cur then
			cur.branch = line:match("^branch refs/heads/(.+)") or cur.branch
			cur.detached = cur.detached or line == "detached"
		end
	end
	return list
end

local function within(dir, root)
	return dir == root or dir:sub(1, #root + 1) == root .. "/"
end

--- The worktree containing `dir`, longest path winning, so the main checkout
--- doesn't claim worktrees nested inside it.
local function owning_worktree(worktrees, dir)
	local best
	for _, w in ipairs(worktrees) do
		if within(dir, w.path) and (best == nil or #w.path > #best.path) then
			best = w
		end
	end
	return best
end

--- Every tiled pane of a session, in tab order, as `{ window_id, dir, program }`.
--- Reading another session needs attaching to it; the action's own session is
--- already attached.
local function session_panes(session_id, own_session_id)
	local attached = session_id ~= own_session_id and rex.call("session.attach", { session_id = session_id })
	local view = rex.call("session.view", { session_id = session_id })
	local panes = {}
	for _, w in ipairs(view and view.windows or {}) do
		for _, b in ipairs(window_blocks(w)) do
			local p = rex.block.call(T, "process", { session_id = session_id, block_id = b.block_id })
			local fg = p and p.foreground
			if fg and fg.cwd then
				table.insert(panes, { window_id = w.window_id, dir = fg.cwd, program = program_name(fg) })
			end
		end
	end
	if attached then
		rex.call("session.detach", { session_id = session_id })
	end
	return panes
end

--- Where each worktree is open, keyed by worktree path:
--- `{ session_id, label, window_id }`. The first tab with nvim in the worktree
--- wins, else the first tab with any pane there.
local function worktree_sessions(worktrees, own_session_id)
	local found = {}
	local list = rex.call("session.list")
	for _, s in ipairs(list and list.sessions or {}) do
		for _, pane in ipairs(session_panes(s.session_id, own_session_id)) do
			local w = owning_worktree(worktrees, pane.dir)
			local seen = w and found[w.path]
			if w and (seen == nil or (not seen.editor and pane.program == "nvim")) then
				found[w.path] = {
					session_id = s.session_id,
					label = s.label,
					window_id = pane.window_id,
					editor = pane.program == "nvim",
				}
			end
		end
	end
	return found
end

rex.action({
	name = "worktrees",
	title = "List Worktrees",
	category = "Worktrees",
	description = "The repo's worktrees, with the session each one is open in.",
	args = { cwd = "string" },
	run = function(ctx, args)
		local list = git_worktrees(args.cwd)
		local open = worktree_sessions(list, ctx.session_id)
		for _, w in ipairs(list) do
			local s = open[w.path]
			if s then
				w.session_id, w.label, w.window_id = s.session_id, s.label, s.window_id
			end
		end
		return { worktrees = list }
	end,
})

rex.action({
	name = "worktree_open",
	title = "Open Worktree Session",
	category = "Worktrees",
	description = "Return to the tab where a worktree is open, or create its worktree session; select=false skips switching.",
	args = { path = "string", select = "boolean?" },
	run = function(ctx, args)
		local path = args.path:gsub("/+$", "")
		local list = git_worktrees(path)
		local target
		for _, w in ipairs(list) do
			if w.path == path then
				target = w
			end
		end
		if target == nil then
			error("not a worktree root: " .. path, 0)
		end

		local open = worktree_sessions(list, ctx.session_id)[target.path]
		local id, window_id = open and open.session_id, open and open.window_id
		if id == nil then
			id = must(rex.call("session.create", {
				label = target.branch or target.path:match("[^/]+$"),
				initial_windows = { { window_label = "Vim", layout = dev_layout(target.path) } },
			})).session_id
		end
		if args.select ~= false then
			rex.client.queue("session.select", { session_id = id, window_id = window_id })
		end
		return { session_id = id, window_id = window_id, created = open == nil }
	end,
})

local CONFIG_DIR = (os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")) .. "/rex"

rex.action({
	name = "worktree_picker",
	title = "Worktrees…",
	category = "Worktrees",
	run = function(ctx)
		local label = "popup:worktrees"
		if not toggle_minimized(active_window(), label) then
			open_float(ctx, { "sh", CONFIG_DIR .. "/scripts/worktree-pick.sh" }, 0.85, 0.75, label)
		end
	end,
})
rex.bind("ctrl+alt+w", "worktree_picker")
