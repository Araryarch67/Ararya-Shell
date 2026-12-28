.pragma library
// "wifi password" finds what has both words
function hit(x, q) { const all = (x.name + " " + (x.find ?? "") + " " + (x.note ?? "")).toLowerCase().split(/[\s,]+/), name = x.name.toLowerCase(); return q.split(/\s+/).filter(w => w).every(w => name.includes(w) || all.some(a => a.startsWith(w))); }
// The pages of Ararya Shell Settings, also for the search in Ararya Hub
var list = [
    { id: "network", name: "Wi-Fi and internet", icon: "wifi", file: "PageNetwork.qml", part: "System", find: "wifi wireless network ethernet vpn hotspot campus eduroam enterprise dns mirror mirrors fastest server reflector download speed wireguard openvpn cloudflare encrypted ip password iwd qr code share phone internet" },
    { id: "bluetooth", name: "Bluetooth", icon: "bluetooth", file: "PageBluetooth.qml", find: "headphones mouse controller pair" },
    { id: "sound", name: "Sound", icon: "volume_up", file: "PageSound.qml", find: "audio volume microphone speaker equalizer" },
    { id: "displays", name: "Displays", icon: "desktop_windows", file: "PageDisplays.qml", find: "monitor screen resolution hz scale hdmi night light rotation" },
    { id: "power", name: "Power and battery", icon: "battery_charging_full", file: "PagePower.qml", find: "charge brightness sleep lock idle performance" },
    { id: "drivers", name: "Drivers", icon: "memory", file: "PageDrivers.qml", find: "nvidia intel amd gpu vulkan opengl graphics firmware" },
    { id: "checkup", name: "Check-up", icon: "stethoscope", file: "PageCheckup.qml", find: "firewall security safe ssh problem fix repair broken screen sharing sleep wake keyring portal doctor help" },
    { id: "secure", name: "Secure Boot", icon: "verified_user", file: "PageSecure.qml", find: "secureboot sbctl uefi bios firmware keys sign tpm anti cheat" },
    { id: "gaming", name: "Gaming", icon: "sports_esports", file: "PageGaming.qml", find: "steam proton wine" },
    { id: "apps", name: "Default apps", icon: "apps", file: "PageApps.qml", find: "browser video image open with" },
    { id: "startup", name: "Startup apps", icon: "rocket_launch", file: "PageStartup.qml", find: "autostart login start boot begin" },
    { id: "printers", name: "Printers", icon: "print", file: "PagePrinters.qml", find: "print cups paper ink scanner airprint ipp" },
    { id: "folders", name: "Network folders", icon: "folder_shared", file: "PageFolders.qml", find: "samba smb share windows nas sftp file sharing lan" },
    { id: "system", name: "Date and system", icon: "schedule", file: "PageSystem.qml", find: "time zone clock hostname name keyboard usb drive eject mouse middle click scroll wheel paste" },
    { id: "look", name: "Appearance", icon: "palette", file: "PageLook.qml", part: "Look", find: "font radius animation motion mouse cursor pointer bibata size" },
    { id: "colors", name: "Colors", icon: "wallpaper", file: "PageColor.qml", find: "wine windows roblox studio dialog theme matugen scheme style vibrant expressive tonal spot fidelity content fruit salad rainbow neutral monochrome smart catppuccin everblush gruvbox firefox chatbot gemini ai page" },
    { id: "bar", name: "Bar", icon: "dock_to_right", file: "PageBar.qml", find: "theme position side left right top bottom workspace pacman tray clock" },
    { id: "panels", name: "Panels", icon: "dashboard", file: "PagePanel.qml", find: "notifications clipboard recorder dashboard updates" },
    { id: "visualizer", name: "Visualizer", icon: "graphic_eq", file: "PageVisualizer.qml", find: "music bars" },
    { id: "lock", name: "Lock and login", icon: "lock", file: "PageLock.qml", find: "screen sddm greeter qylock theme password start" },
    { id: "shortcuts", name: "Shortcuts", icon: "keyboard", file: "PageShortcuts.qml", part: "Desktop", find: "keys binds" },
    { id: "hyprland", name: "Hyprland", icon: "water_drop", file: "PageHyprland.qml", find: "window rules gaps border blur input touchpad gestures" },
    { id: "terminal", name: "Terminal", icon: "terminal", file: "PageTerm.qml", find: "kitty font opacity" },
    { id: "about", name: "About", icon: "info", file: "PageAbout.qml", find: "version reset settings copy save restore" }
];
