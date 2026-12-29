# Rex keymap

Every key set in `init.lua`, plus the Neovim keys that work with Rex.
Check what is loaded with `rex keymap`.

No prefix key: every Rex key is a `ctrl+alt` chord, except `option+cmd+i`, which
pairs with Rex's own `option+cmd+m`. `Hyper` (the Voyager key,
cmd+ctrl+alt+shift) is left to Raycast, except the few keys Rex forwards to
Neovim.

## Moving around

| Key | Does |
| --- | --- |
| `ctrl+h` / `j` / `k` / `l` | Focus the pane in that direction. In Neovim it moves between nvim splits first, then crosses into the next Rex pane at the edge |
| `ctrl+alt+tab` | Focus the next pane |
| `ctrl+alt+up` / `ctrl+alt+down` | Jump to the previous / next shell prompt in the scrollback |
| `ctrl+alt+/` | Find in the terminal |

## Panes

| Key | Does |
| --- | --- |
| `ctrl+alt+d` | Split right |
| `ctrl+alt+shift+d` | Split down |
| `ctrl+alt+x` | Close pane |
| `ctrl+alt+z` | Zoom pane (toggle) |
| `ctrl+alt+f` | Turn the pane into a floating pane |
| `option+cmd+i` | Focus the tab's floating pane, restoring it if minimized. With several, press again for the next |
| `option+cmd+m` | Minimize the floating pane (Rex default) |
| `ctrl+alt+shift+h` / `j` / `k` / `l` | Move the pane in that direction |
| `Hyper+6` / `7` / `8` / `9` | Resize: move the border left / up / down / right (hold to repeat). In Neovim it resizes nvim windows first, then the Rex pane when there's no nvim split that way |
| `ctrl+alt+r` | Resize mode (see below) |

### Resize mode

`ctrl+alt+r` enters it. Other keys do nothing until you leave.

| Key | Does |
| --- | --- |
| `h` / `j` / `k` / `l` | Resize toward that direction |
| `shift+h` / `j` / `k` / `l` | Resize in bigger steps |
| `=` | Make splits equal |
| `enter`, `q`, `escape` | Leave resize mode |

## Tabs

| Key | Does |
| --- | --- |
| `ctrl+alt+c` | New tab |
| `ctrl+alt+]` | Next tab |
| `ctrl+alt+[` | Previous tab |
| `cmd+1` … `cmd+9` | Go to tab N (Rex default) |

## Sessions and worktrees

One session per Git worktree, named after the branch, opened as nvim | claude.

| Key | Does |
| --- | --- |
| `ctrl+alt+w` | Worktree picker (floating fzf). `●` means a session is already open. Typing a new branch name creates the worktree with `wt`. Pressing again minimizes or restores it |
| `space g w` (Neovim) | The same worktree picker, inside Neovim |
| `ctrl+alt+s` | Rex's session switcher |
| `ctrl+alt+n` / `ctrl+alt+p` | Next / previous session |
| `ctrl+alt+b` | Toggle the sidebar |

## Floating tools

These keep running while minimized. Press once to show, again to minimize, and from
another tab to bring it there. Each session has its own. Quitting the program
(`q`, `exit`) closes it, and the next press starts a fresh one.

| Key | Does |
| --- | --- |
| `ctrl+alt+g` | lazygit |
| `ctrl+alt+o` | Scratch shell |
| `ctrl+alt+e` | Open this pane's screen and scrollback in Neovim (a new float each time) |

## Agents

| Key | Does |
| --- | --- |
| `ctrl+alt+a` | Open Claude in a split to the right, in this pane's directory |
| `ctrl+alt+v` | Move the agent between its own "Claude" tab and a split right of nvim in the "Vim" tab. It keeps running |
| `ctrl+alt+m` | Zoom the editor so the agent runs out of sight (toggle) |

From Neovim, `space a *` sends to the agent. It goes to the sidekick chat if
one is open in this nvim tab, otherwise to a Rex agent pane, otherwise sidekick
opens.

| Key (Neovim) | Does |
| --- | --- |
| `space a a`, `cmd+r` | Focus the agent |
| `space a f` / `space a F` | Attach / send the current file |
| `space a t` / `space a T` | Attach / send the cursor location |
| `space a v` / `space a V` (visual) | Attach / send the selection |
| `space a p` | Type a prompt and send it |

Lowercase attaches without pressing Enter and moves you to the agent;
uppercase sends right away and keeps you in Neovim.

## Passed through to Neovim

Rex sends these to the pane as raw key codes for nvim's `H()` mappings.

| Key | Neovim |
| --- | --- |
| `Hyper+\` | Next diagnostic |
| `Hyper+p` | Next hunk |
| `cmd+left` / `cmd+right` | Start / end of line |

## Misc

| Key | Does |
| --- | --- |
| `ctrl+alt+,` | Reload `init.lua` |
| `cmd+shift+p` | Command palette (Rex default). Every custom action above is in it too |
