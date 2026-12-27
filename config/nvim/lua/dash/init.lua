-- The start page: Rara, what you can do, the last files, and Pac-Man on his way to the ghosts.
-- Takes the place of nvchad.nvdash, so :Nvdash and opening Neovim without a file show this one.
local rara = require "dash.rara"
local colors = require "dash.colors"
local M = {}

local api = vim.api
local ns = api.nvim_create_namespace "ararya_dash"
local width = api.nvim_strwidth
local LIST, GAP = 44, 8 -- how wide the list is, and how far from Rara

local state = {} ---@type table

---------------------------------------------------------------- what is shown
local function recent()
  local out, seen, home = {}, {}, vim.env.HOME
  for _, f in ipairs(vim.v.oldfiles) do
    if #out == 5 then
      break
    end
    if not seen[f] and not f:find "^%a+://" and not f:find "/%.git/" and not f:find "^/tmp/" and vim.uv.fs_stat(f) then
      seen[f] = true
      local name, dir = vim.fs.basename(f), vim.fs.dirname(f)
      dir = home and dir:sub(1, #home) == home and "~" .. dir:sub(#home + 1) or dir
      local icon = require("nvim-web-devicons").get_icon(name, nil, { default = true })
      out[#out + 1] = { icon = icon, text = name, note = dir, keys = tostring(#out + 1), file = f }
    end
  end
  return out
end

local function greeting()
  local h = tonumber(os.date "%H")
  return h < 5 and "The arcade is closed. You are not." or h < 11 and "Good morning" or h < 17 and "Good afternoon" or h < 21 and "Good evening" or "Good night, one more round?"
end

--- ~/a/long/way/to/here becomes ~/…/to/here
local function short(path, max)
  if width(path) <= max then
    return path
  end
  local parts, out = vim.split(path, "/"), ""
  for i = #parts, 2, -1 do
    local more = "/" .. parts[i] .. out
    if width(parts[1] .. "/…" .. more) > max then
      break
    end
    out = more
  end
  return out ~= "" and parts[1] .. "/…" .. out or ""
end

--- One entry as pieces of { text, highlight }, always LIST wide
local function entry(it, on)
  local note = it.note and short(it.note, LIST - width(it.text) - width(it.keys) - 12) or ""
  local space = LIST - 8 - width(it.icon .. it.text .. note .. it.keys)
  local row = {
    { "  " .. it.icon .. "  ", "DashIcon" }, { it.text .. (" "):rep(math.max(1, space)), "DashText" }, { note .. " ", "DashDim" },
    { " " .. it.keys .. " ", "DashKey" },
  }
  for _, piece in ipairs(on and row or {}) do
    piece[2] = "DashOn"
  end
  return row
end

--- Pac-Man has eaten everything up to where you are in the list
local function maze(w)
  local ghosts = { { "󰊠", "DashRed" }, { "󰊠", "DashPink" }, { "󰊠", "DashOrange" } }
  local dots = math.floor((w - 12) / 2)
  local at = math.floor((state.on - 1) / math.max(1, #state.items - 1) * (dots - 3) + 0.5) + 1
  at = math.min(at, state.eaten or at)
  local row = {}
  for i = 1, dots do
    if i == at then
      row[#row + 1] = { "󰮯 ", "DashPac" }
    else
      row[#row + 1] = { i < at and "  " or i % 8 == 0 and "● " or "· ", "DashDot" }
    end
  end
  row[#row + 1] = { "  " }
  for _, g in ipairs(ghosts) do
    row[#row + 1] = { g[1] .. " ", g[2] }
    row[#row + 1] = { " " }
  end
  return row
end

---------------------------------------------------------------- drawing
local function render()
  local buf, win = state.buf, state.win
  if not (buf and api.nvim_buf_is_valid(buf) and api.nvim_win_is_valid(win) and api.nvim_win_get_buf(win) == buf) then
    return
  end
  local W, H = api.nvim_win_get_width(win), api.nvim_win_get_height(win)
  local wide = W >= rara.width + GAP + LIST + 4
  local total = wide and rara.width + GAP + LIST or LIST

  -- the list, and which row belongs to which entry
  local list, at = {}, {}
  local tight = H < #state.items + 8
  for i, it in ipairs(state.items) do
    if i == 1 then
      list[#list + 1] = { { "  " .. greeting(), "DashTitle" } }
      if not tight then list[#list + 1] = {} end
    elseif it.file and not state.items[i - 1].file then
      if not tight then list[#list + 1] = {} end
      list[#list + 1] = { { "  Recent", "DashTitle" } }
      if not tight then list[#list + 1] = {} end
    end
    list[#list + 1] = entry(it, i == state.on)
    at[#list] = i
  end

  local rows, left = {}, wide and rara.width + GAP or 0
  local pic = {}
  if wide then
    local on = (state.on - 1) / math.max(1, #state.items - 1)
    pic = rara.draw({ 1, on < 0.34 and -1 or on > 0.66 and 1 or 0 }, state.step, state.shut)
    pic[#pic + 1] = {}
    pic[#pic + 1] = { { (" "):rep(4) }, { "Rara keeps the light", "DashDim" } }
  end
  local n = math.max(#list, #pic)
  local pt, lt = math.floor((n - #pic) / 2), math.floor((n - #list) / 2)
  local hit = {}
  for i = 1, n do
    local row, w = {}, 0
    if wide then
      for _, c in ipairs(pic[i - pt] or {}) do
        row[#row + 1] = c
        w = w + width(c[1])
      end
      row[#row + 1] = { (" "):rep(left - w) }
    end
    vim.list_extend(row, list[i - lt] or {})
    rows[i] = row
    hit[i] = at[i - lt]
  end

  if H >= #rows + 8 then
    vim.list_extend(rows, { {}, { { ("─"):rep(total), "DashWall" } }, maze(total), { { ("─"):rep(total), "DashWall" } }, {} })
    local s = require("lazy").stats()
    local foot = ("%d of %d plugins in %d ms  ·  %s"):format(s.loaded, s.count, s.startuptime, vim.fn.fnamemodify(vim.uv.cwd() or "", ":~"))
    rows[#rows + 1] = { { (" "):rep(math.max(0, math.floor((total - width(foot)) / 2))) }, { foot, "DashDim" } }
  end

  -- text and colors
  local top, pad = math.max(0, math.floor((H - #rows) / 2)), (" "):rep(math.max(0, math.floor((W - total) / 2)))
  local lines, marks = {}, {}
  for _ = 1, top do
    lines[#lines + 1] = ""
  end
  state.rows = {}
  for i, row in ipairs(rows) do
    local s = pad
    for _, c in ipairs(row) do
      if c[2] and c[1] ~= "" then
        marks[#marks + 1] = { #lines, #s, #s + #c[1], c[2] }
      end
      s = s .. c[1]
    end
    lines[#lines + 1] = s
    if hit[i] then
      state.rows[#lines] = hit[i]
    end
  end
  vim.bo[buf].modifiable = true
  api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  for _, m in ipairs(marks) do
    api.nvim_buf_set_extmark(buf, ns, m[1], m[2], { end_col = m[3], hl_group = m[4] })
  end
  for line, i in pairs(state.rows) do
    if i == state.on then
      pcall(api.nvim_win_set_cursor, win, { line, 0 })
    end
  end
end

---------------------------------------------------------------- moving about
local function go(i)
  state.on = (i - 1) % #state.items + 1
  state.step = 3 - state.step
  render()
end

local function run(it)
  if it.file then
    vim.cmd.edit(vim.fn.fnameescape(it.file))
  else
    vim.cmd(it.run)
  end
end

--- He runs in once, and Rara blinks now and then. Nothing moves while you look at something else
local function live()
  local timer = assert(vim.uv.new_timer())
  local tick, last = 0, 0
  state.timer, state.eaten = timer, 1
  timer:start(40, 40, vim.schedule_wrap(function()
    if state.timer ~= timer then
      return
    end
    tick = tick + 1
    if state.eaten then
      state.eaten = state.eaten + 2
      if state.eaten > 60 then
        state.eaten = nil
        timer:set_repeat(150)
        last = tick
      end
      render()
    elseif api.nvim_get_current_buf() == state.buf and state.focus ~= false then
      local shut = (tick - last) % 34 == 33
      if shut ~= state.shut then
        state.shut = shut
        render()
      end
    end
  end))
end

local shown -- the cursor as it was
local function cursor(hide)
  if hide and not shown then
    shown = vim.o.guicursor
    vim.o.guicursor = "a:DashCursor"
  elseif not hide and shown then
    vim.o.guicursor = shown
    shown = nil
  end
end

local function stop()
  cursor(false)
  if state.timer then
    state.timer:stop()
    state.timer:close()
    state.timer = nil
  end
  vim.g.nvdash_displayed = false
end

M.open = function()
  if not vim.bo.buflisted and vim.t.bufs and vim.t.bufs[1] then
    local w = vim.fn.bufwinid(vim.t.bufs[1])
    if w ~= -1 then
      api.nvim_set_current_win(w)
    end
  end
  if state.timer then
    stop()
  end
  local buf, win = api.nvim_create_buf(false, true), api.nvim_get_current_win()
  state = { buf = buf, win = win, on = 1, step = 1, shut = false }
  state.items = vim.list_extend(vim.deepcopy(require "dash.items"), recent())
  vim.g.nvdash_buf, vim.g.nvdash_win = buf, win
  api.nvim_win_set_buf(win, buf)
  colors()
  require("nvchad.utils").set_cleanbuf_opts("nvdash", buf)
  render()

  local function map(keys, f)
    for _, k in ipairs(keys) do
      vim.keymap.set("n", k, f, { buffer = buf, nowait = #k == 1, silent = true })
    end
  end
  for _, it in ipairs(state.items) do
    map({ it.keys }, function() run(it) end)
  end
  map({ "j", "<Down>", "<Tab>", "<ScrollWheelDown>" }, function() go(state.on + 1) end)
  map({ "k", "<Up>", "<S-Tab>", "<ScrollWheelUp>" }, function() go(state.on - 1) end)
  map({ "<CR>", "l", "<Right>" }, function() run(state.items[state.on]) end)
  map({ "h", "<Left>" }, function() end)
  map({ "<LeftMouse>" }, function()
    local m = vim.fn.getmousepos()
    local i = m.winid == state.win and state.rows[m.line]
    if i then
      go(i)
      run(state.items[i])
    elseif m.winid ~= 0 then
      api.nvim_set_current_win(m.winid)
    end
  end)

  local group = api.nvim_create_augroup("AraryaDash", { clear = true })
  local function on(event, f, opts)
    api.nvim_create_autocmd(event, vim.tbl_extend("force", { group = group, callback = f }, opts or {}))
  end
  on({ "BufEnter", "WinEnter" }, function() cursor(true) end, { buffer = buf })
  on({ "BufLeave", "WinLeave", "CmdlineEnter" }, function() cursor(false) end, { buffer = buf })
  on("CmdlineLeave", function() cursor(true) end, { buffer = buf })
  on("BufWinLeave", function()
    stop()
    pcall(api.nvim_del_augroup_by_id, group)
  end, { buffer = buf })
  on({ "WinResized", "VimResized" }, render)
  on("FocusLost", function() state.focus = false end)
  on("FocusGained", function() state.focus = true end)
  on("User", function()
    colors()
    render()
  end, { pattern = "NvThemeReload" })
  -- the time it took to start is only known a little later
  on("User", render, { pattern = "VeryLazy" })
  if api.nvim_get_current_buf() == buf then
    cursor(true)
  end
  live()
end

return M
