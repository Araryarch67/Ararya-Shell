-- Questions of Hyprland itself ("not responding") are asked by the shell: scripts/bin comes first
local shellBin = os.getenv("HOME") .. "/.config/quickshell/scripts/bin"
local path = os.getenv("PATH") or "/usr/local/bin:/usr/bin"
if not path:find(shellBin, 1, true) then hl.env("PATH", shellBin .. ":" .. path) end
