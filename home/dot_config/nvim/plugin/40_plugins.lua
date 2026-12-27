local add = vim.pack.add
local now_if_args, later = Config.now_if_args, Config.later

-- Tree-sitter ================================================================

-- At source time, so that `nvim foo.mdx` gets its filetype.
vim.filetype.add({ extension = { mdx = 'mdx' } })

now_if_args(function()
  Config.new_autocmd('PackChanged', '*', function(ev)
    if ev.data.spec.name ~= 'nvim-treesitter' or ev.data.kind ~= 'update' then return end
    if not ev.data.active then vim.cmd.packadd('nvim-treesitter') end
    vim.cmd('TSUpdate')
  end, ':TSUpdate')

  add({
    'https://github.com/nvim-treesitter/nvim-treesitter',
    'https://github.com/nvim-treesitter/nvim-treesitter-textobjects',
    'https://github.com/nvim-treesitter/nvim-treesitter-context',
    'https://github.com/windwp/nvim-ts-autotag',
    'https://github.com/HiPhish/rainbow-delimiters.nvim',
  })

  require('rainbow-delimiters.setup').setup({
    -- Defined in the color scheme section below.
    -- stylua: ignore
    highlight = {
      'ConfigRainbow1', 'ConfigRainbow2', 'ConfigRainbow3',
      'ConfigRainbow4', 'ConfigRainbow5', 'ConfigRainbow6',
    },
    -- queries/tsx/rainbow-delimiters.scm leaves JSX tag names to the theme.
    blacklist = { 'html', 'xml' },
  })

  require('treesitter-context').setup({ max_lines = 3, multiline_threshold = 1 })
  require('nvim-ts-autotag').setup()

  -- Missing parsers are installed at the next start.
  local languages = {
    'lua',
    'vimdoc',
    'markdown',
    'go',
    'typescript',
    'tsx',
    'javascript',
    'terraform',
    'yaml',
    'zsh',
    'toml',
    'json',
    'css',
    'bash',
    'html', -- Lets 'render-markdown.nvim' hide HTML in GitHub comments
  }

  -- The parser alone is not enough: after a change of data directory its query
  -- files can be missing, and buffers silently lose their highlighting.
  local has_parser_and_query = function(lang, query)
    return #vim.api.nvim_get_runtime_file('parser/' .. lang .. '.*', false) > 0
      and vim.treesitter.query.get(lang, query) ~= nil
  end
  local to_install = vim.tbl_filter(function(lang) return not has_parser_and_query(lang, 'highlights') end, languages)
  if #to_install > 0 then require('nvim-treesitter').install(to_install, { force = true }) end

  -- Before `get_filetypes()` below, which these extend.
  vim.treesitter.language.register('json', 'jsonc')
  vim.treesitter.language.register('markdown', { 'mdx', 'octo' })

  local ts_filetypes = {}
  for _, lang in ipairs(languages) do
    for _, ft in ipairs(vim.treesitter.language.get_filetypes(lang)) do
      ts_filetypes[ft] = true
    end
  end

  -- Folds by syntax where the language has a query for them, else by indent.
  local attach_treesitter_and_folds = function(ev)
    local ft = vim.bo[ev.buf].filetype
    if ft == '' then return end
    if ts_filetypes[ft] then pcall(vim.treesitter.start, ev.buf) end

    local by_syntax = has_parser_and_query(vim.treesitter.language.get_lang(ft), 'folds')
    for _, win in ipairs(vim.fn.win_findbuf(ev.buf)) do
      vim.wo[win].foldmethod = by_syntax and 'expr' or 'indent'
      if by_syntax then vim.wo[win].foldexpr = 'v:lua.vim.treesitter.foldexpr()' end
    end
  end

  Config.new_autocmd('FileType', '*', attach_treesitter_and_folds, 'Start tree-sitter and configure folds')
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) then attach_treesitter_and_folds({ buf = buf }) end
  end
end)

-- Language servers ===========================================================

-- Mason prepends this itself, but its setup is deferred: a server spawned
-- before that would not be found.
local mason_bin = vim.fs.joinpath(vim.fn.stdpath('data'), 'mason', 'bin')
if not (vim.env.PATH or ''):find(mason_bin, 1, true) then vim.env.PATH = mason_bin .. ':' .. (vim.env.PATH or '') end

now_if_args(function()
  add({
    'https://github.com/neovim/nvim-lspconfig',
    'https://github.com/b0o/schemastore.nvim', -- Used in 'after/lsp/jsonls.lua'
    'https://github.com/mason-org/mason.nvim',
  })
  require('mason').setup()

  vim.lsp.config('copilot', {
    settings = { telemetry = { telemetryLevel = 'off' } },
  })
  vim.lsp.enable({
    'bashls',
    'lua_ls',
    'tsc', -- TypeScript 7; lspconfig's 'tsgo' is a deprecated alias
    'tailwindcss',
    'jsonls',
    'cssls',
    'yamlls',
    'copilot',
    'harper_ls',
    'oxlint',
  })

  Config.new_autocmd('LspAttach', nil, function(args)
    local client = vim.lsp.get_client_by_id(args.data.client_id)
    if client and client:supports_method('textDocument/inlineCompletion', args.buf) then
      vim.lsp.inline_completion.enable(true, { bufnr = args.buf })
    end
  end, 'Enable inline completion')
end)

-- Formatting =================================================================

later(function()
  add({ 'https://github.com/stevearc/conform.nvim' })

  require('conform').setup({
    default_format_opts = { lsp_format = 'fallback' },
    formatters_by_ft = {
      lua = { 'stylua' },
      javascript = { 'oxfmt' },
      javascriptreact = { 'oxfmt' },
      typescript = { 'oxfmt' },
      typescriptreact = { 'oxfmt' },
      json = { 'oxfmt' },
      jsonc = { 'oxfmt' },
      toml = { 'oxfmt' },
      css = { 'oxfmt' },
      markdown = { 'oxfmt' },
    },
  })
  Config.conform_ready = true -- Turns on format on save ('10_options.lua')
end)

-- Snippet files for 'mini.snippets'.
later(function() add({ 'https://github.com/rafamadriz/friendly-snippets' }) end)

-- Snacks and Markdown rendering ==============================================

later(function()
  add({
    'https://github.com/folke/snacks.nvim',
    'https://github.com/MeanderingProgrammer/render-markdown.nvim',
  })

  require('snacks').setup({
    -- Guides on every level; 'mini.indentscope' draws the cursor's scope.
    indent = {
      enabled = true,
      scope = { enabled = false },
      animate = { enabled = false },
    },
    picker = {
      ui_select = false, -- `Config.Pickers.setup_select()` below
      -- Snacks' `default` and `vertical` with the prompt at the bottom, next to
      -- the best match, and room under it for the completion menu.
      layout = {
        preset = function() return vim.o.columns >= 120 and 'prompt_bottom' or 'prompt_bottom_vertical' end,
      },
      layouts = {
        prompt_bottom = {
          reverse = true,
          layout = {
            box = 'horizontal',
            width = 0.8,
            min_width = 120,
            height = 0.65,
            {
              box = 'vertical',
              border = true,
              title = '{title} {live} {flags}',
              { win = 'list', border = 'none' },
              { win = 'input', height = 1, border = 'top' },
            },
            { win = 'preview', title = '{preview}', border = true, width = 0.5 },
          },
        },
        prompt_bottom_vertical = {
          reverse = true,
          layout = {
            backdrop = false,
            width = 0.5,
            min_width = 80,
            height = 0.65,
            min_height = 16,
            box = 'vertical',
            border = true,
            title = '{title} {live} {flags}',
            title_pos = 'center',
            { win = 'preview', title = '{preview}', height = 0.4, border = 'bottom' },
            { win = 'list', border = 'none' },
            { win = 'input', height = 1, border = 'top' },
          },
        },
      },
      actions = vim.tbl_extend('error', Config.Pickers.prompt_actions, {
        sidekick_send = function(...) return require('sidekick.cli.picker.snacks').send(...) end,
      }),
      win = {
        input = {
          keys = vim.tbl_extend('error', Config.Pickers.prompt_keys, {
            ['<a-a>'] = { 'sidekick_send', mode = { 'n', 'i' } },
            ['<Esc>'] = { 'cancel', mode = { 'n', 'i' } },
          }),
        },
      },
      sources = {
        -- Entering a directory makes it the root of the tree; `;;` goes back up.
        explorer = {
          actions = {
            explorer_enter = function(picker, item, action)
              if item and item.dir and not picker.input.filter.meta.searching then
                picker:set_cwd(item.file)
                picker:find()
              else
                require('snacks.explorer.actions').actions.confirm(picker, item, action)
              end
            end,
            -- Stops at the directory Neovim was opened from.
            explorer_top_or_up = function(picker)
              if picker.list.cursor > 1 then return picker.list:move(1, true) end
              local rel = vim.fs.relpath(Config.launch_dir, picker:cwd())
              if rel and rel ~= '.' then picker:action('explorer_up') end
            end,
          },
          win = {
            list = {
              keys = {
                ['<CR>'] = 'explorer_enter',
                ['l'] = 'explorer_enter',
                ['h'] = 'explorer_top_or_up',
                [';;'] = 'explorer_up',
              },
            },
          },
        },
      },
    },
  })
  -- Snacks waits for `BufReadPost`, which already fired for `nvim <file>`.
  Snacks.indent.enable()

  Config.Pickers.setup_select()

  require('render-markdown').setup({
    file_types = { 'markdown', 'mdx', 'octo' },
    html = {
      tag = {
        details = { icon = '' },
        summary = { icon = '▸ ', highlight = 'RenderMarkdownH6' },
        a = { icon = '󰌹 ', highlight = 'RenderMarkdownLink' },
        img = { icon = '󰥶 ', highlight = 'RenderMarkdownLink' },
      },
    },
  })
end)

-- Editing extras =============================================================

later(function()
  add({
    'https://github.com/gbprod/yanky.nvim',
    'https://github.com/monaqa/dial.nvim',
    'https://github.com/smjonas/inc-rename.nvim',
    'https://github.com/folke/trouble.nvim',
    'https://github.com/stevearc/quicker.nvim',
    'https://github.com/MagicDuck/grug-far.nvim',
    'https://github.com/esmuellert/codediff.nvim',
  })

  require('yanky').setup()
  require('inc_rename').setup()
  require('trouble').setup()
  require('quicker').setup({
    keys = {
      {
        '>',
        function() require('quicker').expand({ before = 2, after = 2, add_to_existing = true }) end,
        desc = 'Expand quickfix context',
      },
      {
        '<',
        function() require('quicker').collapse() end,
        desc = 'Collapse quickfix context',
      },
    },
  })
  require('grug-far').setup()

  local pick_grug_paths = function(inst, source_kind)
    local fill_paths = function(items)
      if #items == 0 then return end
      local paths = vim.tbl_map(function(item)
        local path = type(item) == 'table' and vim.api.nvim_buf_get_name(item.bufnr) or item
        return (vim.fn.fnamemodify(path, ':.'):gsub(' ', '\\ '))
      end, items)
      vim.schedule(function()
        if inst:is_valid() then inst:update_input_values({ paths = table.concat(paths, '\n') }, false) end
      end)
    end

    MiniPick.builtin[source_kind](nil, {
      source = {
        name = 'GrugFar Paths (' .. source_kind .. '; <C-x> mark, <CR> fill)',
        choose = function(item)
          local marked = MiniPick.get_picker_matches().marked
          fill_paths(#marked > 0 and marked or { item })
        end,
        choose_marked = fill_paths,
      },
    })
  end

  Config.new_autocmd('FileType', 'grug-far', function(ev)
    local buf = ev.buf
    local inst = require('grug-far').get_instance(buf)
    if not inst then return end

    local custom_actions = {
      {
        text = 'Paths: Buffers',
        keymap = { n = '<localleader>u' },
        description = 'Fill Paths with <buflist> (all open listed buffers).',
        action = function() inst:update_input_values({ paths = '<buflist>' }, false) end,
      },
      {
        text = 'Paths: Quickfix',
        keymap = { n = '<localleader>Q' },
        description = 'Fill Paths with <qflist> (all files in the quickfix list).',
        action = function() inst:update_input_values({ paths = '<qflist>' }, false) end,
      },
      {
        text = 'Pick Path Files',
        keymap = { n = '<localleader>g' },
        description = 'Pick project files via mini.pick (<C-x> to mark multiple) and fill Paths.',
        action = function() pick_grug_paths(inst, 'files') end,
      },
      {
        text = 'Pick Path Buffers',
        keymap = { n = '<localleader>B' },
        description = 'Pick open buffers via mini.pick (<C-x> to mark multiple) and fill Paths.',
        action = function() pick_grug_paths(inst, 'buffers') end,
      },
      {
        text = 'Toggle Flags Help',
        keymap = { n = '<localleader>h' },
        description = 'Toggle --help in Flags to view ripgrep flag documentation in the results list.',
        action = function() inst:toggle_flags({ '--help' }) end,
      },
    }

    inst:when_ready(function()
      if not vim.api.nvim_buf_is_valid(buf) then return end
      for _, action in ipairs(custom_actions) do
        -- Lists the action in the header and in the `g?` help.
        table.insert(inst._context.actions, action)
        require('grug-far.utils').setBufKeymap(buf, action.text, action.keymap, action.action)
      end
      require('grug-far.render')(buf, inst._context)
    end)
  end, 'Extend grug-far with path pickers and flag help')

  local vscode = Config.vscode_diff
  require('codediff').setup({
    highlights = {
      line_insert = vscode.line_insert,
      line_delete = vscode.line_delete,
      char_insert = vscode.char_insert,
      char_delete = vscode.char_delete,
    },
    diff = { compute_moves = true },
    explorer = { view_mode = 'tree', line_stats = { enabled = true } },
    keymaps = {
      view = {
        -- The defaults shadow the Explore and Buffer groups, the `t` motion and
        -- the `gc` operator.
        toggle_explorer = false,
        focus_explorer = false,
        toggle_layout = '<Leader>gi',
        toggle_compact = '<Leader>gz',
        -- As outside CodeDiff ('20_keymaps.lua').
        stage_hunk = '<Leader>gh',
        unstage_hunk = '<Leader>gH',
        discard_hunk = '<Leader>gr',
      },
    },
  })
  -- Marks the tab for `<Leader>gu` and the hunk jumps ('20_keymaps.lua').
  vim.api.nvim_create_autocmd('User', {
    pattern = 'CodeDiffOpen',
    callback = function(ev) vim.t[ev.data.tabpage].codediff = true end,
  })

  local dial_map = require('dial.map')
  local dial = function(mode, lhs, direction, kind, desc)
    vim.keymap.set(mode, lhs, function() dial_map.manipulate(direction, kind) end, { desc = desc })
  end

  dial('n', '<C-Up>', 'increment', 'normal', 'Increment')
  dial('n', '<C-Down>', 'decrement', 'normal', 'Decrement')
  dial('x', '<C-Up>', 'increment', 'visual', 'Increment')
  dial('x', '<C-Down>', 'decrement', 'visual', 'Decrement')
  dial('n', 'g<C-Up>', 'increment', 'gnormal', 'Increment sequentially')
  dial('n', 'g<C-Down>', 'decrement', 'gnormal', 'Decrement sequentially')
  dial('x', 'g<C-Up>', 'increment', 'gvisual', 'Increment sequentially')
  dial('x', 'g<C-Down>', 'decrement', 'gvisual', 'Decrement sequentially')

  vim.keymap.set({ 'n', 'x' }, 'p', '<Plug>(YankyPutAfter)')
  vim.keymap.set({ 'n', 'x' }, 'P', '<Plug>(YankyPutBefore)')
  vim.keymap.set({ 'n', 'x' }, 'gp', '<Plug>(YankyGPutAfter)')
  vim.keymap.set({ 'n', 'x' }, 'gP', '<Plug>(YankyGPutBefore)')
  vim.keymap.set('n', ']y', '<Plug>(YankyCycleForward)', { desc = 'Next yank' })
  vim.keymap.set('n', '[y', '<Plug>(YankyCycleBackward)', { desc = 'Previous yank' })
end)

-- Color scheme ===============================================================

-- Solarized Osaka as VS Code's extension of the same name draws it
-- (sherloach.solarized-osaka), over the terminal's own background.
Config.now(function()
  add({ 'https://github.com/craftzdog/solarized-osaka.nvim' })

  -- VS Code's dark `diffEditor.*Background` and `diagonalFill`, blended over a
  -- dark background since terminals have no alpha.
  local vscode = {
    line_insert = '#3f483b',
    line_delete = '#53232a',
    char_insert = '#32534e',
    char_delete = '#751c22',
    fill = '#494c52',
  }
  Config.vscode_diff = vscode

  local theme_config = {
    transparent = true,
    -- A solid float background draws hard rectangles over Rex's gradient.
    styles = { floats = 'transparent' },
    -- Replace the darkest background with VS Code's `editor.background`.
    -- scripts/gen-themes.lua carries it to the terminal themes.
    on_colors = function(c)
      local old, new = c.base04, '#00141a'
      for k, v in pairs(c) do
        if v == old then c[k] = new end
      end
    end,
    on_highlights = function(hl, c)
      -- The picker's only edge, now that floats have no background.
      hl.SnacksPickerBorder = { fg = c.base01 }

      -- Plain `:diffthis` uses delta's dark defaults, as in lazygit.
      -- `fg = 'none'` keeps syntax highlighting on changed lines.
      hl.DiffAdd = { fg = 'none', bg = '#002800' }
      hl.DiffDelete = { fg = '#5c6370', bg = '#3f0001' }
      hl.DiffChange = { fg = 'none', bg = '#2a2f38' }
      hl.DiffText = { fg = 'none', bg = '#006000' }
      hl.CodeDiffFiller = { fg = vscode.fill }
      hl.OctoReviewDiffAdd = { bg = vscode.line_insert }
      hl.OctoReviewDiffAddText = { fg = 'none', bg = vscode.char_insert }
      hl.OctoReviewDiffDelete = { bg = vscode.line_delete }
      hl.OctoReviewDiffDeleteText = { fg = 'none', bg = vscode.char_delete }

      -- `editorBracketHighlight.foreground1..6`
      for i, fg in ipairs({ '#49aef5', c.cyan, c.blue, '#25aac2', c.green, c.yellow }) do
        hl['ConfigRainbow' .. i] = { fg = fg }
      end
      hl.SnacksIndent = { fg = c.base02 }
      hl.MiniIndentscopeSymbol = { fg = c.blue }

      -- `breadcrumb.*`, and `menu.*` for the dropdowns, which need a solid
      -- background to be read over code.
      hl.WinBar = { fg = c.base0 }
      hl.WinBarNC = { fg = c.base01 }
      hl.DropBarIconUISeparator = { fg = c.base0 }
      hl.DropBarMenuNormalFloat = { fg = c.base0, bg = c.base03 }
      hl.DropBarMenuFloatBorder = { fg = c.base03, bg = c.base03 }
      hl.DropBarMenuCurrentContext = { bg = c.base02 }
      hl.DropBarMenuHoverEntry = { bg = c.base02 }
      -- VS Code's default `symbolIcon.*` colors.
      local symbol_icons = {
        ['#b180d7'] = { 'Function', 'Method', 'Constructor' },
        ['#ee9d28'] = { 'Class', 'Enum', 'Event' },
        ['#75beff'] = { 'Variable', 'Field', 'Interface', 'EnumMember' },
      }
      for fg, kinds in pairs(symbol_icons) do
        for _, kind in ipairs(kinds) do
          hl['DropBarIconKind' .. kind] = { fg = fg }
        end
      end

      -- Tokens that the plugin and the extension color differently.
      hl.Comment = { fg = c.base01, italic = true }
      hl.LineNr = { fg = c.base01 }
      hl.CursorLineNr = { fg = c.base0 }
      hl.CursorLine = { bg = '#002630' } -- #002b36cb blended over the background
      hl.Delimiter = { fg = c.base0 }
      hl['@variable.member'] = { fg = c.blue }
      hl['@variable.typescript'] = { fg = c.base0 }
      hl['@variable.javascript'] = { fg = c.base0 }
    end,
  }
  local load_theme = function()
    require('solarized-osaka').setup(theme_config)
    vim.cmd.colorscheme('solarized-osaka')
  end
  load_theme()

  Config.toggle_transparency = function()
    theme_config.transparent = not theme_config.transparent
    load_theme()
  end
end)

-- Breadcrumbs ================================================================

now_if_args(function()
  add({ 'https://github.com/Bekaboo/dropbar.nvim' })

  require('dropbar').setup({
    icons = {
      kinds = { dir_icon = '' }, -- As in VS Code
      ui = { bar = { separator = '  ' } },
    },
  })
end)

-- File tabs ==================================================================

Config.now(function()
  add({ 'https://github.com/akinsho/bufferline.nvim' })

  local bufferline = require('bufferline')
  local codediff_labels = {}
  bufferline.setup({
    options = {
      style_preset = bufferline.style_preset.default,
      separator_style = 'slant',
      diagnostics = 'nvim_lsp',
      diagnostics_indicator = function(count) return ' (' .. count .. ')' end,
      persist_buffer_sort = false, -- Keep the order that `H`/`L` follow
      -- CodeDiff revision buffers (`codediff:///<root>///<rev>/<path>`) share
      -- the real file's name. Title them as VS Code does: `file.ts (HEAD)`.
      name_formatter = function(buf)
        local root, rev = buf.path:match('^codediff:///(.-)///([^/]+)/')
        if not rev then return end
        if not codediff_labels[buf.path] then
          local labels = { [':0'] = 'Index', [':1:'] = 'Base', [':2:'] = 'Ours', [':3:'] = 'Theirs' }
          local label = labels[rev] or labels[rev .. ':'] or rev
          if rev:match('^%x+$') then
            local head = vim.fn.system({ 'git', '-C', root, 'rev-parse', 'HEAD' }):gsub('%s+$', '')
            label = head == rev and 'HEAD' or rev:sub(1, 7)
          end
          codediff_labels[buf.path] = label
        end
        return buf.name .. ' (' .. codediff_labels[buf.path] .. ')'
      end,
      get_element_icon = function(element) return MiniIcons.get('file', element.path) end,
      close_command = function(buf) require('mini.bufremove').delete(buf) end,
      right_mouse_command = false,
    },
    -- Bufferline derives tab colors from Normal's background, which is empty
    -- here. Paint the bar in base02, tabs in base03 and the current tab in the
    -- editor background.
    highlights = function(defaults)
      local c = require('solarized-osaka.colors').setup()
      local fill, tab, current = c.base02, c.base03, c.base04
      local hl = {}
      for name, spec in pairs(defaults.highlights) do
        local bg = name:match('selected$') and current or tab
        hl[name] = vim.tbl_extend('force', spec, { bg = name == 'fill' and fill or bg })
        -- A slant is drawn in the bar color against its tab's background.
        if name:match('separator') then hl[name].fg = fill end
      end
      hl.tab_selected.fg = c.yellow500
      return hl
    end,
  })
end)
