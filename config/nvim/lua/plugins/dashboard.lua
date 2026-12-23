-- dashboard: comodín de Balatro al azar (ver lua/code4u/header.lua)
return {
  "folke/snacks.nvim",
  opts = function(_, opts)
    opts.dashboard = opts.dashboard or {}
    opts.dashboard.sections = {
      function() return require("code4u.header").section() end,
      { section = "keys", gap = 1, padding = 1 },
      { section = "startup" },
    }
  end,
}
