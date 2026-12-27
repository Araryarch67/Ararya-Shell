-- X11 apps draw at the real resolution, so they stay sharp on a scaled screen. Their size comes from scripts/x11-scale.sh
hl.config({ xwayland = { force_zero_scaling = true } })
