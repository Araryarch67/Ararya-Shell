-- The graphics card for all apps, from Ararya Shell Settings > Drivers
local hasGpu, gpu = pcall(require, "gpu-data")
if hasGpu and type(gpu) == "table" then for k, v in pairs(gpu) do hl.env(k, v) end end
