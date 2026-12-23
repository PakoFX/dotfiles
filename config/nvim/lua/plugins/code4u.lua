-- CODE4U · tokyonight repintado con la paleta de la terminal
return {
  {
    "folke/tokyonight.nvim",
    opts = {
      style = "night",
      transparent = true,
      styles = { sidebars = "transparent", floats = "transparent" },
      on_colors = function(c)
        c.bg, c.bg_dark = "#1d1010", "#261818"
        c.bg_highlight = "#2b1c1c"
        c.bg_float, c.bg_popup, c.bg_sidebar = "#261818", "#2b1c1c", "#1d1010"
        c.fg, c.fg_dark, c.comment = "#f8dcdc", "#dbc0c1", "#f6b8a9"
        c.blue, c.border, c.border_highlight = "#f6b8a9", "#423031", "#ffb2b7"
        c.magenta, c.purple = "#ffb2b7", "#ffdadb"
        c.red, c.green = "#d8323c", "#7fd6a8"
        c.yellow, c.orange, c.cyan = "#f2c76b", "#ffdadb", "#6bc9d6"
      end,
      on_highlights = function(hl, c)
        local none = "NONE"
        -- todo transparente: que se vea el mapa de fondo
        for _, g in ipairs({
          "Normal", "NormalNC", "NormalFloat", "NormalSB", "SignColumn", "FoldColumn",
          "EndOfBuffer", "StatusLine", "StatusLineNC", "TabLine", "TabLineFill", "WinBar", "WinBarNC",
          "FloatTitle", "Pmenu", "NeoTreeNormal", "NeoTreeNormalNC", "NeoTreeEndOfBuffer",
          "SnacksNormal", "SnacksNormalNC", "SnacksPicker", "SnacksPickerList", "SnacksPickerInput",
          "SnacksPickerPreview", "SnacksPickerBox", "SnacksDashboardNormal", "WhichKeyNormal",
          "TelescopeNormal", "TelescopePromptNormal", "TelescopeResultsNormal", "TelescopePreviewNormal",
          "LazyNormal", "MasonNormal", "NoiceCmdlinePopup", "NotifyBackground",
        }) do
          local cur = type(hl[g]) == "table" and hl[g] or {}
          hl[g] = vim.tbl_extend("force", cur, { bg = none })
        end
        -- bordes en azul de ruta, títulos en magenta
        hl.FloatBorder = { fg = "#f6b8a9", bg = none }
        hl.FloatTitle = { fg = "#ffb2b7", bg = none, bold = true }
        hl.WinSeparator = { fg = "#423031", bg = none }
        hl.SnacksPickerBorder = { fg = "#f6b8a9", bg = none }
        hl.SnacksPickerTitle = { fg = "#ffb2b7", bold = true }
        hl.NotifyBackground = { bg = "#1d1010" }
        -- únicos tintes: cursor, selección y menú
        hl.CursorLine = { bg = "#2b1c1c" }
        hl.CursorLineNr = { fg = "#ffdadb", bold = true }
        hl.LineNr = { fg = "#423031" }
        hl.Visual = { bg = "#920029" }
        hl.PmenuSel = { bg = "#920029", fg = "#f8dcdc", bold = true }
        hl.PmenuSbar = { bg = none }
        hl.PmenuThumb = { bg = "#f6b8a9" }
        hl.Search = { bg = "#f6b8a9", fg = "#1d1010" }
        hl.IncSearch = { bg = "#ffb2b7", fg = "#f8dcdc" }
      end,
    },
  },
  { "LazyVim/LazyVim", opts = { colorscheme = "tokyonight" } },
  {
    "nvim-lualine/lualine.nvim",
    opts = function(_, opts)
      opts.options.section_separators = ""
      opts.options.component_separators = "·"
      -- lualine sin fondo en el centro, bloques de modo en magenta
      local t = require("lualine.themes.tokyonight-night")
      for _, m in pairs(t) do if m.c then m.c.bg = "NONE" end end
      t.normal.a.bg = "#ffb2b7"; t.normal.b = { bg = "#2b1c1c", fg = "#f8dcdc" }
      opts.options.theme = t
    end,
  },
}
