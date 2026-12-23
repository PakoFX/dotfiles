-- Dashboard: un comodín de Balatro al azar (lua/balatro/raws, formato alpha-nvim de img2art)
-- convertido a secciones de snacks.dashboard, con el nombre de la carta debajo.
-- En ventanas chicas (menos de 30 renglones) no pone arte, para que quepa el menú.
local M = {}

local function pick()
  local cards = vim.fn.globpath(vim.fn.stdpath("config") .. "/lua/balatro/raws", "*.lua", false, true)
  if #cards == 0 or vim.o.lines < 30 then return nil end
  math.randomseed(vim.uv.hrtime())
  return cards[math.random(#cards)]
end

function M.section()
  local card = pick()
  if not card then return {} end
  local ok, art = pcall(dofile, card) -- dofile: re-aplica los highlights I2A* cada vez
  if not ok or type(art) ~= "table" or not art.val then return {} end

  -- quitar la sangría común para que quede centrada
  local indent = math.huge
  for _, line in ipairs(art.val) do
    if line:match("%S") then indent = math.min(indent, #line:match("^(%s*)")) end
  end
  if indent == math.huge then indent = 0 end

  local items = {}
  for i, line in ipairs(art.val) do
    local chunks, prev = {}, nil
    for _, h in ipairs((art.opts and art.opts.hl and art.opts.hl[i]) or {}) do
      local s, e = math.max(h[2], indent), h[3]
      if e > s then
        local txt = line:sub(s + 1, e)
        if prev and prev.hl == h[1] then
          prev[1] = prev[1] .. txt -- junta celdas contiguas del mismo color
        else
          prev = { txt, hl = h[1] }
          chunks[#chunks + 1] = prev
        end
      end
    end
    if #chunks == 0 then chunks = { { line:sub(indent + 1) } } end
    items[#items + 1] = { text = chunks, align = "center" }
  end

  local name = vim.fn.fnamemodify(card, ":t:r"):gsub("_", " ")
  items[#items + 1] = { text = { { name, hl = "SnacksDashboardHeader" } }, align = "center", padding = 1 }
  return items
end

return M
