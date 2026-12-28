-- Questions of Hyprland itself ("not responding") are asked by the shell: scripts/bin comes first
local shellBin = os.getenv("HOME") .. "/.config/quickshell/scripts/bin"
local path = os.getenv("PATH") or "/usr/local/bin:/usr/bin"
-- On NixOS the programs that ask for a password work only from this folder
local wrapped = io.open("/run/wrappers/bin/pkexec")
if wrapped then wrapped:close(); if not path:find("^[^:]*/run/wrappers/bin") then path = "/run/wrappers/bin:" .. path; hl.env("PATH", path) end end
if not path:find(shellBin, 1, true) then path = shellBin .. ":" .. path; hl.env("PATH", path) end
-- Without systemd the shell brings a small stand-in for it. Last, so that nothing real is hidden
local services = "/usr/local/lib/ararya/services"
local real = io.open("/run/systemd/system")
if real then real:close() elseif not path:find(services, 1, true) then hl.env("PATH", path .. ":" .. services) end
