# Desktop Stack

herbstluftwm on Xorg. Everything a desktop environment would normally provide is
chosen explicitly here. All of it is pulled in by the `tekne-desktop` metapackage
and configured by `tekne-config`.

> Phase 2 checked every package: all exist in Excalibur (or in the Brave and
> XLibre repositories, DEC-026), and resolving the whole stack from an empty
> system pulls in no systemd package. Substitutions are in the Notes column.
> `packages/tekne-desktop/debian/control` is the authoritative list.

## 1. Components

| Role | Choice | Notes |
|---|---|---|
| Display server | `xlibre` (metapackage), `xserver-xlibre-video-fbdev`, `xinit` | X11 only (DEC-004). `fbdev` is the fallback when no GPU kernel driver runs (`nomodeset`, or a blacklisted `nouveau`): Debian's kernel has no `simpledrm`, so X would otherwise find no screen. XLibre from its third-party repo (DEC-027); Excalibur backports aren't needed. Runs NVIDIA's driver for PRIME offload. Outputs wired to the NVIDIA GPU work only when it's the boot GPU, as in the GPU MUX's NVIDIA mode, where `tekne-nvidia`'s `xserverrc` has X drive it with `modesetting` (DEC-041, DEC-048) |
| Login | tty1 login → `startx` (DEC-014) | Encrypted installs: optional autologin on tty1 after the LUKS passphrase (DEC-042, `tekne-autologin`). Live session: autologin on tty1–6 |
| Seat/session | `elogind`, `libpam-elogind`, `polkitd` | Rootless X, device access, lid/power keys. Devuan's `libelogind-compat` replaces `libsystemd0` in the desktop image, and `udev` is Devuan's transitional package for `eudev` |
| Window manager | `herbstluftwm` | |
| Bar | `polybar` | All nine tags (active, occupied, empty), window title, the clock in the centre, then volume, brightness, network, battery and the tray, with Nerd Font icons (DEC-043). `tekne-bar` starts one per monitor and leaves out the modules for hardware the machine doesn't have (DEC-047); the tray goes on the primary monitor. `tekne-bar-watch` restarts the bars when monitors come or go |
| Launcher | `rofi` | App launcher, window switcher, power menu |
| Notifications | `dunst` | |
| Compositor | `picom` | Tear-free, minimal effects |
| Polkit agent | `lxpolkit` | Needed for GUI privilege prompts |
| Screen lock | `xss-lock` + `i3lock` | Locks on suspend and idle |
| Network UI | `network-manager` (`nmcli`, `nmtui`) | DEC-011. No tray applet. Clicking polybar's network module runs `tekne-nmtui`: `nmtui` in a floating, centred terminal |
| Audio | `pipewire`, `pipewire-pulse`, `wireplumber`, `pavucontrol`, `pamixer` | DEC-012 |
| Bluetooth | `bluez`, `blueman` | |
| Power/laptop | elogind (lid/suspend/hibernate, DEC-017), `brightnessctl`, `tlp`, `upower` | tlp has no systemd dependency. Its sleep hook is in a directory Devuan's elogind doesn't read, so tekne-config's `/usr/libexec/system-sleep/49-tekne-tlp` runs it (DEC-025). UPower hybrid-sleeps at 2% battery, its default (DEC-017), and gives apps battery status over D-Bus. tekne-config's `tekne-no-ac-wake` hook stops AC adapters from waking the system (DEC-046) |
| Kernel log | `rsyslog`, `logrotate` (from `cron` and `anacron`) | DEC-049. Installed systems keep the kernel's log, what `dmesg` shows, in `/var/log/kern.log` (`root:adm` 0640), synced to disk after each batch of lines, rotated weekly or past 50 MB and kept for eight weeks. tekne-config diverts rsyslog's configuration and rotation to its own, in `/usr/share/tekne/rsyslog/`. No `/dev/log` socket, so other programs' syslog messages aren't kept. anacron runs cron's daily and weekly jobs that a sleeping laptop missed, at boot and hourly on AC. The live session runs neither rsyslog nor anacron (`0163-tekne-live-services`) |
| Terminal | `alacritty` | Started through `tekne-terminal`, Tekne's `x-terminal-emulator` alternative, which adds Tekne's config (DEC-034) |
| File manager | `thunar` + `gvfs`, `tumbler` | Removable media and trash. `tumbler` provides Thunar's thumbnails |
| Editor | `tekne-neovim` (CLI) + `mousepad` (GUI) | DEC-050. neovim 0.12 from upstream's release tarball, pinned by SHA-256, in `/usr/lib/tekne-neovim/` with `/usr/bin/nvim` linked to it; Excalibur has 0.10. It registers the `vi`, `vim`, `view`, `ex`, `vimdiff` and `editor` alternatives at Debian's priority, so nano stays the default `editor`. If Debian's `neovim` is also installed (an upgrade from 0.3), its `nvim`, man page, desktop entry and icon are diverted to `/usr/share/tekne/diverted/`. Tekne ships no neovim configuration |
| Browser | `brave-origin` (default), `firefox-esr` (fallback) | DEC-028. Brave Origin from Brave's APT repo (DEC-026). Default set by `/etc/xdg/mimeapps.list` (tekne-config) and by pointing the `x-www-browser` alternative at `brave-origin-stable` on first install (tekne-desktop postinst). Firefox policies in tekne-config |
| Keyring | `gnome-keyring`, `libpam-gnome-keyring` | DEC-030. Secret Service for Brave, Melia, Firefox and NetworkManager. Unlocked by PAM at tty1 login, through tekne-config's `tekne-gnome-keyring` PAM profile (Excalibur's own profile covers password changes only). With autologin it starts locked, and the first app that needs a secret asks for the password once per session. Cursor, VS Code and VSCodium need `"password-store": "gnome-libsecret"` in their runtime arguments to use it (docs/customizing.md) |
| Email | Melia, not preinstalled | DEC-029. `tekne-get-melia` downloads and verifies the signed `.deb` on demand |
| Screenshots | `maim` + `xclip` | `tekne-screenshot`, bound to `Mod+p` / `Mod+Shift+p` |
| Clipboard | `xclip`, `copyq` | `clipmenu` isn't packaged in Excalibur; CopyQ replaces it (`Mod+v`). `cliphist` and `clipman` are Wayland-only |
| Images/PDF | `feh` (also sets wallpaper), `zathura` | |
| Shell and media tools | `bat`, `fastfetch`, `ffmpeg`, `imagemagick`, `openssh-client` | `cat` is aliased to `batcat --paging=never`, and fastfetch runs, with Tekne's logo, when `tekne-terminal` opens a terminal, through `/usr/share/tekne/bash/tekne.bashrc`, which new users source from `/etc/skel/.bash_aliases`. openssh-client is the client only, for `ssh` and the session's `ssh-agent` (no server, DEC-023) |
| Fonts | `fonts-noto`, `fonts-noto-color-emoji`, `fonts-jetbrains-mono`; Nerd Fonts "Symbols Only" in tekne-config | The symbols fonts aren't packaged in Devuan: tekne-config vendors a checksum-pinned release (DEC-043) and adds them as fontconfig's fallback after JetBrains Mono |
| Theming | Tokyo Night colours; dark Adwaita (GTK) and `papirus-icon-theme`, `lxappearance` | DEC-034. No Tokyo Night GTK theme is packaged in Devuan |
| Firewall | `nftables` + Tekne ruleset | DEC-023 |
| Time sync | `chrony` | DEC-024. Must not use systemd-timesyncd |

Developer tools aren't in the ISO (DEC-033); see the README for the one-line install.

## 2. Session startup

With no systemd user services, the X session itself starts everything. It uses
Debian's standard `startx` → `Xsession` path, so a user's own `~/.xinitrc` or
`~/.xsession` still takes precedence. Order matters:

1. **tty1 login.** On encrypted installs with autologin (DEC-042), tty1's getty runs
   through `tekne-autologin-getty USER`, set by the installer or `tekne-autologin on`, so
   the LUKS passphrase is the only one before the desktop. Only the first login of each
   boot is automatic: the wrapper creates `/run/tekne-autologin` when it uses it, and
   later tty1 logins in that boot (after a logout or an X crash) ask for the password.
   tty2–6 and the serial getty never log in automatically. `/etc/profile.d/tekne-startx.sh` exports `LIBSEAT_BACKEND=logind`
   (unless already set) and runs `startx` on tty1 if `$DISPLAY` is unset. To opt out, a
   user creates `~/.config/tekne/no-startx`.
   - **No restart loop.** `startx` isn't `exec`ed. When it returns after 15 seconds or more
     (a normal logout or a later crash), the shell logs out, and tty1 asks for the
     password. When it returns sooner, whatever its status (`xinit` reports success
     when the session client fails), the shell writes the boot ID to
     `~/.cache/tekne/startx-failed` and stays on the console, and tty1 doesn't start X
     again in that boot. The message names X's log, `~/.local/state/xorg/Xorg.0.log`, and
     `~/.local/state/tekne/startx.log`, where `startx`'s output goes (X's own error
     messages included; the previous run's is kept as `.old`). The marker isn't in
     `/run/user/UID`, which elogind removes at logout.

   In the live session, Tekne's live-config component `0161-tekne-autologin` adds agetty's
   `--autologin` to the tty1–6 gettys. live-config's own `0160-sysvinit` component never
   works on Excalibur: it checks for a package named `sysvinit`, which no longer exists,
   and its `sh -c "/bin/login -f"` inittab line leaves `login` stopped by job control.
   live-config's `0140-xinit` is turned off (`nocomponents=xinit` in the live boot
   options): its `/etc/profile.d/zz-live-config_xinit.sh` would run `startx` on tty1
   in an endless loop after `tekne-startx.sh`, bypassing the guard above.
   With `tekne.console` on the kernel command line (GRUB's "Tekne live (console, no
   desktop)" entry), the live component `0162-tekne-console` creates the live user's
   `~/.config/tekne/no-startx`, so tty1 stays on a console, and puts the installer's
   command in `/etc/motd`.
2. **`/etc/X11/Xsession`** (from `x11-common`). Its `75dbus_dbus-launch` step starts the
   D-Bus session bus (`dbus-x11`), then it runs the `x-session-manager` alternative.
   Its `90x11-common_ssh-agent` step starts `ssh-agent` (`use-ssh-agent` in
   `/etc/X11/Xsession.options`), which `/etc/ssh/ssh_config.d/tekne.conf`
   (`AddKeysToAgent yes`) fills on a key's first use.
3. **`tekne-session`**, registered as `x-session-manager` by `tekne-config`:
   - `xdg-user-dirs-update` creates the user's XDG directories if they're missing
     (desktop environments do this from XDG autostart, which herbstluftwm doesn't read).
   - `gnome-keyring-daemon --start --components=secrets` attaches to the keyring that
     PAM started and unlocked at login (DEC-030), and exports its environment.
   - It runs `exec herbstluftwm --autostart /usr/share/tekne/herbstluftwm/autostart`,
     or plain `herbstluftwm` if the user has `~/.config/herbstluftwm/autostart`.
4. **The herbstluftwm autostart** sets keybindings, tags, theme and rules, then starts
   each of these once via `tekne-run-once` (herbstluftwm re-runs autostart on reload):
   - `pipewire`, `wireplumber` and `pipewire-pulse` as three processes, because Debian's
     PipeWire config doesn't start the other two
   - `lxpolkit`, `picom` (with `/usr/share/tekne/picom.conf`), `dunst`,
     `copyq --start-server`, `blueman-applet`
   - `xss-lock --transfer-sleep-lock -- i3lock`
   - the wallpaper, `/usr/share/backgrounds/tekne/tekne.png` from `tekne-branding`, set with `feh` (it isn't a running process)
   - `tekne-bar`: `polybar` with `/usr/share/tekne/polybar/config.ini`, once per monitor, and `tekne-bar-watch`

`herbstluftwm`, `polybar`, `dunst` and `nftables` each own their default config file as a
conffile. Tekne never overwrites or diverts those files. It passes its own files from
`/usr/share/tekne/` with each program's config option, or uses a place the program reads
in addition to its own file: `/etc/xdg/dunst/dunstrc.d/` for dunst, `/etc/rofi.rasi` for
rofi.

### Seat and sleep hooks
- **Seat (DEC-045).** XLibre opens its DRM and input devices through libseat. With
  `LIBSEAT_BACKEND=logind` it takes them from elogind, which also manages Tekne's
  sessions, instead of from seatd (installed because `libseat1` depends on
  `seatd | logind`). Under seatd, X sometimes didn't get its seat back after a
  suspend's VT switch, which the NVIDIA driver forces on every suspend. X is
  always rootless: tekne-config adds `needs_root_rights=no` to
  `/etc/X11/Xwrapper.config` (unless it already says otherwise), because
  `Xorg.wrap` would run X as root on the `fbdev` fallback, which has no KMS device.
- **Sleep hooks.** Devuan's elogind runs executables in `/usr/libexec/system-sleep/`
  (and `/etc/elogind/system-sleep/`) with `pre`/`post` and the sleep operation, not in
  `/usr/lib/elogind/system-sleep/`. tekne-config ships four there:
  - `49-tekne-tlp` runs tlp's own hook (`tlp suspend` / `tlp resume`), which tlp
    installs where elogind doesn't look (DEC-025).
  - `tekne-asus-keyboard` re-probes the ASUS N-KEY keyboard (`0b05:19b6`) after resume,
    because deep sleep resets its controller. It does nothing on other machines
    (DEC-044).
  - `tekne-asus-i8042-wake` turns off the i8042 keyboard port's wakeup before sleep
    where that keyboard is, because the firmware raises the port's interrupt with
    every 1% battery drop (DEC-044, DEC-046).
  - `tekne-no-ac-wake` turns off the AC adapter's wakeup before sleep (DEC-046).
- **Input quirk (DEC-044).** `61-tekne-asus-nkey.rules` (udev) tags the ASUS N-KEY
  keyboard's input device and its event node as a keyboard only, and
  `/usr/share/libinput/50-tekne-asus-nkey.quirks` hides its pointer axes and wheels
  from libinput, which reads it when X starts. Tagged as a mouse too, or with a
  wheel, it's split by X's libinput driver, and XLibre's libseat backend doesn't
  re-enable the keyboard half after a VT switch, so it stopped typing in X after
  `Ctrl+Alt+F2` and back.
- **Wake quirk (DEC-044).** On the ASUS GA503RM, tekne-branding's
  `/etc/default/grub.d/tekne-asus-gpio-wake.cfg` adds
  `gpiolib_acpi.ignore_wake=AMDI0030:00@16` to the kernel command line: the
  firmware raises that GPIO when HDMI's hot-plug state changes, which woke every
  suspend while a monitor was plugged in. Other machines' command lines don't change.

## 3. Keybindings (defaults)

`Mod` = Super. The full list ships as `/usr/share/tekne/keybindings.txt` and is
shown by `tekne-keys` on `Mod+F1`. The bindings themselves are in
`/usr/share/tekne/herbstluftwm/autostart`.

| Keys | Action |
|---|---|
| `Mod+Return` | Terminal (`tekne-terminal`) |
| `Mod+Space` | rofi launcher |
| `Mod+Shift+Space` | Cycle frame layout (herbstluftwm's default was `Mod+Space`) |
| `Mod+Tab` | rofi window switcher |
| `Mod+v` | Clipboard history (`copyq toggle`) |
| `Mod+1..9` / `Mod+Shift+1..9` | Switch to / move window to tag |
| `Mod+h/j/k/l` | Focus left/down/up/right |
| `Mod+Shift+h/j/k/l` | Move window |
| `Mod+Ctrl+h/j/k/l` | Resize frame |
| `Mod+u` / `Mod+o` | Split vertical / horizontal |
| `Mod+r` | Remove frame |
| `Mod+f` / `Mod+s` | Fullscreen / toggle floating |
| `Mod+w` | Close window |
| `Mod+Shift+r` | Reload herbstluftwm |
| `Mod+Escape` | Lock screen |
| `Mod+Shift+e` | rofi power menu (logout, suspend, hibernate, reboot, poweroff) |
| `Mod+F1` | Keybinding cheatsheet |
| `Mod+p` / `Mod+Shift+p` | Screenshot full / selection (replaces herbstluftwm's default `Mod+p` pseudotile, which is left unbound) |
| Media / brightness keys | pamixer / brightnessctl |

## 4. Configuration ownership

- System defaults live under `/usr/share/tekne/`, shipped by `tekne-config`, and are used only when the user has no config of their own.
- User config under `~/.config` always wins. Tekne never writes to an existing home directory after install.
- `tekne-config` upgrades never touch user files. Changes to `/etc/skel` only affect newly created users.
