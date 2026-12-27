-- Rara, drawn with half blocks: two pixels on top of each other in every cell.
local M = {}

-- # body, . nothing. The eyes are put in afterwards, because they move
local body = {
  "..........########..........",
  ".......##############.......",
  ".....##################.....",
  "....####################....",
  "...######################...",
  "..########################..",
  "..########################..",
  ".##########################.",
  ".##########################.",
  ".##########################.",
  "############################",
  "############################",
  "############################",
  "############################",
  "############################",
  "############################",
  "############################",
  "############################",
  "############################",
  "############################",
  "############################",
  "############################",
  "############################",
  "############################",
}
local feet = {
  { "############################", "####..######....######..####", "###....####......####....###", "##......##........##......##" },
  { "############################", "######....######..######....", ".####......####....####.....", "..##........##......##......" },
}
local eye = { ".####.", "######", "######", "######", "######", "######", ".####." }

M.width, M.height = #body[1], (#body + #feet[1]) / 2

--- Rows of { text, highlight }. look = { x, y } from -1 to 1, step = 1 or 2 for the feet, shut = eyes closed
M.draw = function(look, step, shut)
  local px = {}
  for _, rows in ipairs { body, feet[step] } do
    for _, r in ipairs(rows) do
      px[#px + 1] = vim.split(r, "")
    end
  end
  local ex, ey = look[1], look[2]
  for _, x0 in ipairs { 6 + ex, 17 + ex } do
    for y, r in ipairs(eye) do
      for x = 1, #r do
        if r:sub(x, x) == "#" then
          local pupil = math.abs(x - 3.5 - ex * 1.5) < 1.2 and math.abs(y - 4 - ey * 1.6) < 1.6
          px[7 + y + ey][x0 + x] = shut and (y == 4 and "o" or "#") or pupil and "o" or "w"
        end
      end
    end
  end

  local group = { ["#"] = "DashRara", w = "DashEye", o = "DashHole" }
  local out = {}
  for y = 1, #px, 2 do
    local row = {}
    for x = 1, M.width do
      local a, b = px[y][x], px[y + 1][x]
      if a == "." and b == "." then
        row[x] = { " " }
      elseif a == b then
        row[x] = { "█", group[a] }
      elseif a == "." then
        row[x] = { "▄", group[b] }
      elseif b == "." then
        row[x] = { "▀", group[a] }
      else
        row[x] = { "▀", group[a] .. "On" .. group[b] }
      end
    end
    out[#out + 1] = row
  end
  return out
end

return M
