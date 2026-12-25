-- Sends the request under the cursor of a .http file with curl and shows the answer beside it.
--   @host = http://localhost:3000
--   ### name
--   POST {{host}}/users
--   Content-Type: application/json
--
--   { "name": "Rara" }
local M = {}

--- The request around line `at`: { method, url, headers, body }, or nil and the reason
M.parse = function(lines, at)
  local vars = {}
  for _, l in ipairs(lines) do
    local k, v = l:match "^@([%w_.-]+)%s*=%s*(.-)%s*$"
    if k then
      vars[k] = v
    end
  end
  local function fill(s)
    for _ = 1, 5 do
      local n
      s, n = s:gsub("{{%s*(%$?[%w_.-]+)%s*}}", function(k)
        return vars[k] or vim.env[k:gsub("^%$", "")]
      end)
      if n == 0 then
        break
      end
    end
    return s
  end
  local from, to = 1, #lines
  for i = math.min(at, #lines), 1, -1 do
    if lines[i]:match "^###" then
      from = i + 1
      break
    end
  end
  for i = from, #lines do
    if lines[i]:match "^###" then
      to = i - 1
      break
    end
  end
  local req, i = nil, from
  while i <= to do
    local l = lines[i]
    i = i + 1
    if not (l:match "^%s*$" or l:match "^#" or l:match "^//" or l:match "^@") then
      local method, url = l:match "^(%u+)%s+(%S+)"
      url = url or l:match "^(https?://%S+)"
      if not url then
        return nil, "This is not a request: " .. l
      end
      req = { method = method or "GET", url = fill(url), headers = {} }
      break
    end
  end
  if not req then
    return nil, "No request here"
  end
  while i <= to and not lines[i]:match "^%s*$" do
    local more = lines[i]:match "^%s+([?&].+)$"
    if more then
      req.url = req.url .. fill(vim.trim(more))
    elseif lines[i]:match "^[%w-]+%s*:" then
      req.headers[#req.headers + 1] = fill(lines[i])
    end
    i = i + 1
  end
  local body = table.concat(vim.list_slice(lines, i + 1, to), "\n"):gsub("%s+$", "")
  if body ~= "" then
    req.body = fill(body)
  end
  if not req.url:match "^https?://" then
    return nil, "The address must start with http:// or https://: " .. req.url
  end
  return req
end

M.args = function(r)
  local a = { "curl", "-sS", "-i", "--max-time", "60", "-X", r.method }
  if r.method == "HEAD" then
    a = { "curl", "-sS", "--max-time", "60", "-I" }
  end
  for _, h in ipairs(r.headers) do
    vim.list_extend(a, { "-H", h })
  end
  if r.body then
    vim.list_extend(a, { "--data-raw", r.body })
  end
  a[#a + 1] = "--"
  a[#a + 1] = r.url
  return a
end

local function show(text, ft)
  local win = vim.t.http_win
  if not (win and vim.api.nvim_win_is_valid(win)) then
    vim.cmd "botright vsplit | enew"
    win = vim.api.nvim_get_current_win()
    vim.t.http_win = win
    vim.cmd "wincmd p"
  end
  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = "wipe"
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, vim.split(text, "\n"))
  vim.api.nvim_win_set_buf(win, buf)
  vim.bo[buf].filetype = ft
  vim.keymap.set("n", "q", "<cmd>close<CR>", { buffer = buf })
end

M.run = function()
  local r, why = M.parse(vim.api.nvim_buf_get_lines(0, 0, -1, false), vim.fn.line ".")
  if not r then
    return vim.notify(why, vim.log.levels.WARN)
  end
  local from = vim.uv.hrtime()
  vim.notify(r.method .. " " .. r.url)
  vim.system(M.args(r), { text = true }, function(o)
    local ms = math.floor((vim.uv.hrtime() - from) / 1e6)
    vim.schedule(function()
      if o.code ~= 0 then
        return vim.notify(vim.trim(o.stderr), vim.log.levels.ERROR)
      end
      local text = o.stdout:gsub("\r", "")
      -- "100 Continue" comes with its own block of headers
      while text:match "^HTTP/%S+ 1%d%d" do
        text = text:gsub("^.-\n\n", "", 1)
      end
      local head, body = text:match "^(.-)\n\n(.*)$"
      head, body = head or text, body or ""
      local kind = (head:lower():match "content%-type:%s*([^;\n]+)" or "")
      local ft = kind:match "json" and "json" or kind:match "html" and "html" or kind:match "xml" and "xml" or kind:match "javascript" and "javascript" or "text"
      if ft == "json" and vim.fn.executable "jq" == 1 then
        local nice = vim.system({ "jq", "." }, { stdin = body, text = true }):wait()
        body = nice.code == 0 and nice.stdout:gsub("%s+$", "") or body
      end
      local mark = ft == "html" and { "<!-- ", " -->" } or { "// ", "" }
      local notes = { ("%d ms, %d bytes"):format(ms, #body) }
      vim.list_extend(notes, vim.split(head, "\n"))
      show(table.concat(vim.tbl_map(function(l) return mark[1] .. l .. mark[2] end, notes), "\n") .. "\n\n" .. body, ft == "json" and "jsonc" or ft)
    end)
  end)
end

M.copy = function()
  local r, why = M.parse(vim.api.nvim_buf_get_lines(0, 0, -1, false), vim.fn.line ".")
  if not r then
    return vim.notify(why, vim.log.levels.WARN)
  end
  local a = vim.tbl_filter(function(x) return x ~= "-sS" and x ~= "-i" and x ~= "--" end, M.args(r))
  vim.fn.setreg("+", table.concat(vim.tbl_map(function(x) return x:match "^[%w%-/:._]+$" and x or vim.fn.shellescape(x) end, a), " "))
  vim.notify "Copied as curl"
end

return M
