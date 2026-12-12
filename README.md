# Material 3 Wayland dotfiles

Personal Arch/EndeavourOS desktop configuration for **Umbriel** and **Hyprland**,
with a Material You (matugen) theme, a Waybar/SwayNC/rofi UI, a TUXEDO power
profile switcher and a matching SDDM login theme.

The repository is intentionally limited to portable configuration. Caches,
browser profiles, Discord data, SSH/GPG keys, tokens and app databases are not
included.

## What is inside

| Area | Files |
|---|---|
| Compositors | `~/.config/hypr`, `~/.config/umbriel` |
| Bar / notifications / launcher | `~/.config/waybar`, `~/.config/swaync`, `~/.config/rofi`, `~/.config/wlogout` |
| Terminal & shell | `~/.config/kitty`, `~/.config/fish`, `~/.config/fastfetch`, `~/.config/cava` |
| Theming | `~/.config/matugen`, generated color files, GTK/dconf preferences |
| Input / display | `~/.config/fcitx5`, `~/.config/nwg-displays` |
| Gaming | `~/.config/MangoHud`, `~/.config/vkBasalt`, `~/.config/vkSumi`, `gamemode.ini` |
| Wallpapers | `~/Pictures/Wallpapers` |
| System files | SDDM theme/config, TUXEDO Control Center profiles |
| Installer | `install.sh`, package lists in `packages/` |

### Power profiles (TUXEDO Control Center)

SwayNC exposes four modes:

| Button | TCC profile | CPU max | Fan / platform |
|---|---|---|---|
| Performance | `__default_custom_profile__` | 4.97 GHz | Balanced / performance |
| Default | `__legacy_cool_and_breezy__` | 2.48 GHz | Quiet / performance |
| Cool | `__custom_cool_mid__` | 1.44 GHz | Silent / balanced |
| Eco | `__legacy_powersave_extreme__` | 405 MHz | Silent / power-saver |

`system/etc/tcc/profiles` is installed by the installer when
`tuxedo-control-center` is present. A backup of the old file is kept next to it.

## Requirements

* Arch Linux or an Arch-based distribution (EndeavourOS, CachyOS, …).
* A regular user account with `sudo` access.
* Network access during installation.
* For the power buttons: TUXEDO Control Center + a supported laptop.
* For the Umbriel session: the `umbriel` package from the Arch repositories.

### CachyOS notes

The installer is CachyOS-aware:

* it uses `paru` when available, otherwise `yay`, and bootstraps `yay-bin` only
  if neither helper exists;
* virtual providers (`libliftoff`, `qt6-multimedia-backend`) are pinned
  explicitly, so pacman does not ask which repository
  (`cachyos-extra-znver4` vs `extra`) to use;
* a standalone `jack2`/`jack` package is replaced with `pipewire-jack` before
  the transaction, avoiding the `jack` conflict;
* the default package list is intentionally minimal, so CachyOS kernels,
  drivers, schedulers and gaming stacks are not touched.

When pacman still asks about an optional provider, choose the
`cachyos-extra-znver4` entry (usually `1`).

The installer assumes the same username (`$HOME` layout is used everywhere) and
the same laptop display names (`eDP-1` / `eDP-2`). Adjust those two files after
installation if your hardware differs:

* `~/.config/umbriel/config.toml`
* `~/.config/hypr/hyprland.lua`

## Installation

```bash
git clone https://github.com/<your-user>/<your-repo>.git ~/dotfiles
cd ~/dotfiles
./install.sh
```

The default installation is deliberately lean: it installs only what the
compositor, bar, panels, scripts and theme engine need. Applications, extra
fonts, gaming tools and tray applets are listed in `packages/optional.txt` and
are **not** installed unless you pass `--optional`.

The script will:

1. Install official packages from `packages/official.txt`.
2. Install AUR packages from `packages/aur.txt` using `paru`/`yay`
   (bootstraps `yay-bin` if needed).
3. Back up replaced files to `~/.dotfiles-backup/<timestamp>/home`.
4. Copy `home/` into `$HOME`.
5. Install the SDDM theme/config and the TCC profile list (with `sudo`).
6. Enable SDDM, NetworkManager, Bluetooth, firewalld, power-profiles-daemon and
   TCC services.
7. Refresh fonts, load GTK/dconf preferences, generate the Material You cursor
   theme and tint the wlogout icons.
8. Set `fish` as the login shell.

### Useful installer flags

```bash
./install.sh --optional      # also install Spotify, spicetify, vkBasalt, etc.
./install.sh --no-packages   # only copy configs (dependencies already present)
./install.sh --no-system     # do not write to /etc or /usr
./install.sh --no-wallpapers # keep the current ~/Pictures/Wallpapers
./install.sh --dry-run       # print what would happen
```

After the first boot select **Umbriel** (recommended) or **Hyprland** in SDDM.
Then run once:

```bash
~/.config/hypr/scripts/set-wallpaper.sh --init
```

## Keybindings (both sessions)

| Shortcut | Action |
|---|---|
| `Super + T` | kitty |
| `Super + B` | firefox |
| `Super + D` | discord |
| `Super + E` | nautilus |
| `Super + S` | spotify |
| `Super + Z` | zed |
| `Super + A` | rofi launcher |
| `Super + Q` | close window |
| `Super + W` | toggle floating |
| `Super + Shift + W` | wallpaper menu |
| `Super + N` | swaync panel |
| `Super + M` | media player menu |
| `Super + Esc` | power menu |
| `Super + L` | lock |
| `Super + Shift + V` | clipboard history |
| `Print` / `Super + Shift + S` | screenshot area |
| `Super + Space` | fcitx5 toggle |

Hardware keys (volume, brightness, media) use `wpctl`, `brightnessctl` and
`playerctl` and work in both sessions.

## Theming

`~/.config/matugen/config.toml` renders the Material 3 palette into:

* `~/.config/hypr/colors.lua`
* `~/.config/hypr/colors-hypr.conf`
* `~/.config/waybar/colors.css`
* `~/.config/rofi/colors.rasi`
* `~/.config/swaync/colors.css`
* `~/.config/wlogout/colors.css`
* `~/.config/kitty/colors.conf`

Generated files are committed so the desktop looks correct immediately after a
fresh install. Change wallpaper/accent with:

```bash
~/.config/hypr/scripts/set-wallpaper.sh --toggle-mode
~/.config/hypr/scripts/set-wallpaper.sh --toggle-accent
~/.config/hypr/scripts/wallpaper-menu.sh
```

## Directory layout

```text
dotfiles/
├── install.sh
├── packages/
│   ├── official.txt
│   ├── aur.txt
│   ├── optional.txt
│   └── *-reference.txt
├── home/                     # copied verbatim into $HOME
│   ├── .config/…
│   ├── .bashrc, .bash_profile, .zshrc
│   ├── .gitconfig
│   └── Pictures/Wallpapers/
└── system/                   # copied with sudo
    ├── etc/sddm.conf.d/10-theme.conf
    ├── etc/tcc/profiles
    └── usr/share/sddm/themes/catppuccin-mocha-mauve/
```

## What is deliberately excluded

* Browser/app data: `mozilla`, `discord`, `spotify`, `tuxedo-control-center`,
  `GitHub Desktop`, `Happ`, `metrolist`, etc.
* Caches, logs, thumbnails, `~/.cache`, `~/.local/share/Trash`.
* SSH/GPG keys, keyrings, `.pki`, `.gnupg`.
* `~/.config/opencode/service.json` (contains a local service password).
* `~/.bash_history`, shell histories and editor histories.
* VPN/zapret helper scripts and `/opt` installations.

If you need any of those, back them up separately. Never commit secrets.

## Known limitations

* Helper scripts in `~/.config/hypr/scripts` and `~/.config/umbriel/scripts`
  share the same code and some of them call `hyprctl`. Wallpaper, screenshot,
  clipboard, media and power-profile actions work in both sessions; scripts
  that read monitor state or request a compositor exit are Hyprland-first.
* Monitor names and modes (`eDP-1`, `2560x1600@300`) are specific to this
  laptop. Adjust `umbriel/config.toml` and `hypr/hyprland.lua` for other screens.
* The TCC CPU frequencies and `gamemode.ini` GPU index are hardware-specific.
* `wlogout` icons are generated into `~/.cache/wlogout-icons`; the CSS uses a
  home-relative path so it works for any username.

## Troubleshooting

**Two brightness sliders in SwayNC** — the configuration intentionally exposes
only `amdgpu_bl1`. If your laptop has a different backlight device, edit
`~/.config/swaync/config.json`:

```bash
ls /sys/class/backlight
```

**Power buttons do nothing** — check that `tccd` is running and the custom
profile exists:

```bash
systemctl status tccd
busctl call com.tuxedocomputers.tccd /com/tuxedocomputers/tccd \
  com.tuxedocomputers.tccd GetProfilesJSON
~/.config/hypr/scripts/tcc-profile.sh get
```

**Waybar shows `umbriel/workspaces` errors in Hyprland** — that module is
provided by Umbriel. In a pure Hyprland session replace it in
`~/.config/waybar/config.jsonc`.

**Cursor theme is missing** — install `catppuccin-cursors-mocha` and run:

```bash
~/.config/umbriel/scripts/matugen-cursor.sh
```

**GitHub Desktop says “The name is not activatable”** — the desktop has no
Secret Service provider to store the OAuth token. Install and start GNOME
Keyring (already included in `packages/official.txt`):

```bash
sudo pacman -S --needed gnome-keyring
systemctl --user enable --now gnome-keyring-daemon.socket
secret-tool lookup test test   # should no longer fail with “not activatable”
```

Then restart GitHub Desktop and sign in again.

**SDDM theme not applied** — verify the theme directory and config:

```bash
ls /usr/share/sddm/themes/catppuccin-mocha-mauve
cat /etc/sddm.conf.d/10-theme.conf
```

**Restore files replaced by the installer**

```bash
ls ~/.dotfiles-backup/
cp -a ~/.dotfiles-backup/<timestamp>/home/.config ~/
```

## License

Configuration files are provided as-is under the MIT license. Third-party
themes, fonts and cursor assets keep their upstream licenses.
