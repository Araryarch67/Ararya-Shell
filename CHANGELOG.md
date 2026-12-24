# Changes

## 1.1.0

### New
- **The launcher finds more than apps**: files in your home folder, sums (`15% of 240`), units (`5 mi to km`) and money (`100 usd to idr`), stages, and everything the shell itself can do. `/` looks only through files, and `Ctrl+Enter` shows a file in its folder.
- **Emoji** on `Super+.`: search by name or feeling, and `Enter` types it into the window you came from. The ones you use come first.
- **Screen sharing** has its own dialog now, with live pictures of your screens, windows and workspaces, or an area you draw. It can remember what an app may see.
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
