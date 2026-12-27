-- Windows that only ask something float in the middle instead of splitting your work
hl.window_rule({
    name  = "dialogs",
    match = { class = "^(xdg-desktop-portal-gtk|org\\.pulseaudio\\.pavucontrol|nm-connection-editor|blueman-manager|qt[56]ct|org\\.kde\\.polkit.*|zenity)$" },
    float = true, center = true,
})
