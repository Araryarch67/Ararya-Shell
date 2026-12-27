-- Programs that would otherwise run blurry or blank on Wayland
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")     -- Discord, VS Code, Slack
hl.env("MOZ_ENABLE_WAYLAND", "1")
hl.env("_JAVA_AWT_WM_NONREPARENTING", "1")         -- Java programs stay grey without it
