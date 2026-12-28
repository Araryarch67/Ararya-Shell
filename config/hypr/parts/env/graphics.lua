-- The graphics card for all apps, from Ararya Shell Settings > Drivers
local hasGpu, gpu = pcall(require, "gpu-data")
if hasGpu and type(gpu) == "table" then for k, v in pairs(gpu) do hl.env(k, v) end end
-- ararya-session says so in a virtual machine without 3D on an old kernel: apps draw with the processor. Set once Hyprland runs, which needs the card itself
if os.getenv("ARARYA_SOFTWARE") then hl.on("hyprland.start", function() hl.env("LIBGL_ALWAYS_SOFTWARE", "1") end) end
