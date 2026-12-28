# For developers

## Project structure

| Path | Contents |
| --- | --- |
| `config/quickshell` | The shell: `modules`, `services`, `components`, `scripts` |
| `config/hypr` | Hyprland config and scripts |
| `config/matugen` | Color templates, used by wallpaper colors and fixed themes |
| `config/ararya-lock` | Lock screen |
| `qtstyle` | The Qt style |
| `install.sh`, `tools/distro.sh` | The installer, and what it does on other distributions |
| `tools/nix` | The NixOS module, and the programs for distributions that lack them |
| `config/quickshell/scripts/compat` | Passes package questions on to dnf, apt, Nix and others |
| `packaging` | Files for an AUR package |
| `tests` | Tests, run for every change |
