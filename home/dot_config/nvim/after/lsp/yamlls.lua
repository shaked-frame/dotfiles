-- SchemaStore gives files like GitHub workflows completion, hover and
-- validation without a modeline.
return {
  settings = {
    yaml = {
      schemas = require('schemastore').yaml.schemas(),
      schemaStore = { enable = false, url = '' }, -- The server's own copy
      format = { enable = false },
    },
  },
  -- Replaces the stock `on_init`, which turns formatting on. Format on save falls
  -- back to a server's formatter, and frame leaves YAML unformatted.
  on_init = function(client) client.server_capabilities.documentFormattingProvider = false end,
}
