-- 'tailwindcss' reports unknown at-rules itself and knows Tailwind's own.
local lint = { lint = { unknownAtRules = 'ignore' } }

return {
  -- Format on save falls back to a server's formatter. 'oxfmt' formats CSS, and
  -- frame leaves SCSS and Less unformatted.
  init_options = { provideFormatter = false },
  settings = { css = lint, scss = lint, less = lint },
}
