# Changes

## Next

### New
- **Keyboard**: every window and panel works without a mouse. `Tab`, the arrows, `Enter` and `Esc`, with a ring that shows where you are.
- **Reduce motion** in Settings, under Appearance: things fade instead of moving, also windows and workspaces. GTK apps and websites are asked to do the same.

### Fixed
- Restarting the shell after installing a font keeps the automatic restart after a crash.

## 1.0.0

The first numbered version.

### New
- **Notification center** on `Super+A` or the bell in the bar: what you missed, by app. Buttons and replies still work there, and it survives a restart of the shell.
- **Do not disturb**, for an hour, until the morning, or until you turn it off. Critical notifications still come through.
- **Update button**: new versions of the shell show up in Ararya Updates with what changed, and install with one click.
- Config files you changed yourself stay yours in an update. The new version is put next to them, ending in `.new`.

### Better
- The installer only asks for your password when a package is missing.

### Fixed
- The dashboard no longer shows an empty battery on computers without one.
