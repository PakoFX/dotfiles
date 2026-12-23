-- Muestra en Discord (Vesktop) qué archivo se edita en Neovim
return {
  {
    "vyfor/cord.nvim",
    build = ":Cord update",
    event = "VeryLazy",
    opts = {},
  },
}
