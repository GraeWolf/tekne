# Customizing Tekne

Tekne's defaults are meant to be changed. This page lists where each one lives
and how to replace it. For building your own ISO, see
[building.md](building.md).

## How defaults work

- **Your config wins.** Tekne's defaults live in `/usr/share/tekne/` and
  `/etc/`. Each program reads them only when you have no config of your own in
  `~/.config`. Tekne's packages never write to your home directory.
- **Copy, then edit.** For most programs, the quickest start is to copy Tekne's
  file into `~/.config` and change the copy.
- **Edits to `/etc` survive upgrades.** Files under `/etc` that Tekne ships are
  conffiles: if a Tekne update changes one you've edited, dpkg asks which
  version to keep.

## The desktop session

You log in on tty1, which starts X (`startx`), which runs `tekne-session`,
which starts herbstluftwm with Tekne's autostart. The autostart sets the
keybindings, colours and window rules, and starts the session programs: audio
(PipeWire), the bar, notifications, the compositor, the clipboard manager, the
lock screen and the wallpaper. Details: [desktop-stack.md](desktop-stack.md).

| What | Tekne's default | To change it |
|---|---|---|
| Window manager setup, keybindings, startup programs | `/usr/share/tekne/herbstluftwm/autostart` | Copy it to `~/.config/herbstluftwm/autostart` and make it executable. `tekne-session` then runs herbstluftwm with yours instead. Keep the lines that start the session programs, or start them some other way. |
| Keybinding cheat sheet (`Mod+F1`) | `/usr/share/tekne/keybindings.txt` | It lists Tekne's defaults; it doesn't follow your autostart. |
| Bar | `/usr/share/tekne/polybar/config.ini` (bar `tekne`), started by `tekne-bar` from the autostart: one bar per monitor, with the battery, backlight, Wi-Fi and wired modules only where the hardware has them (DEC-047), and the tray on the primary monitor | Copy it to `~/.config/polybar/config.ini` and keep the bar's name, `tekne`; `tekne-bar` uses yours from then on. `tekne-bar` picks the modules on the right; to choose them yourself, replace `${env:TEKNE_MODULES_RIGHT:…}` in your copy with a list. An autostart copied before 0.4 still starts a single bar with 0.3's modules; to get one per monitor, replace its battery loop and `polybar` line with the default's `tekne-bar` lines. Its messages are in `~/.local/state/tekne/bar.log`. |
| Launcher, window switcher, power menu (rofi) | `/etc/rofi.rasi`, which selects `/usr/share/tekne/rofi/tokyonight.rasi` | Create `~/.config/rofi/config.rasi`. rofi reads it after Tekne's file, so you can override single settings, or set your own `@theme`. |
| Notifications (dunst) | `/etc/xdg/dunst/dunstrc.d/50-tekne.conf`, on top of dunst's own `/etc/xdg/dunst/dunstrc` | Create `~/.config/dunst/dunstrc`. dunst then uses only yours, so start from a copy of `/etc/xdg/dunst/dunstrc`. |
| Terminal | `tekne-terminal`: alacritty with `/usr/share/tekne/alacritty.toml` | Copy that file to `~/.config/alacritty/alacritty.toml`; `tekne-terminal` uses yours from then on. To use another terminal everywhere, see "Default applications" below. |
| Compositor | `/usr/share/tekne/picom.conf`, started by the autostart | Change the `picom` line in your autostart copy. |
| Wallpaper | `/usr/share/backgrounds/tekne/tekne.png`, set with `feh` by the autostart | Change the `feh` line in your autostart copy, e.g. `feh --no-fehbg --bg-fill ~/Pictures/wall.png`. |
| Lock screen | `xss-lock` runs `i3lock --color=1a1b26` | Change the `xss-lock` line in your autostart copy. |
| GTK theme, icons, font | Dark Adwaita, Papirus-Dark icons, Noto Sans: `/etc/xdg/gtk-3.0/settings.ini`, `/etc/xdg/gtk-4.0/settings.ini`, and a GSettings default for the dark style | Run `lxappearance`, or write `~/.config/gtk-3.0/settings.ini`. For GTK 4 and libadwaita apps: `sudo apt install libglib2.0-bin`, then `gsettings set org.gnome.desktop.interface color-scheme default`. |
| Colours | Tokyo Night in all of the above (DEC-034) | Each program's own config; there's no single theme switch. |
| Shell defaults: `cat` is `batcat --paging=never`, `bat` is `batcat`, and fastfetch runs when `tekne-terminal` opens a terminal | `/usr/share/tekne/bash/tekne.bashrc`, sourced by the line in `~/.bash_aliases` that new users get from `/etc/skel` | Delete that line to drop all of it, or create `~/.config/tekne/no-fastfetch` to keep the aliases only. Users created before Tekne 0.3 don't have the line; add it to `~/.bash_aliases` to opt in: `[ -r /usr/share/tekne/bash/tekne.bashrc ] && . /usr/share/tekne/bash/tekne.bashrc`. |
| fastfetch output | `/usr/share/tekne/fastfetch/config.jsonc`, with Tekne's logo | Create `~/.config/fastfetch/config.jsonc` (`fastfetch --gen-config`); it's used instead. |
| SSH keys | `/etc/ssh/ssh_config.d/tekne.conf` sets `AddKeysToAgent yes`, so the session's `ssh-agent` (started by Xsession) keeps a key after its passphrase is entered once | Set `AddKeysToAgent no` in `~/.ssh/config`. |
| XDG user directories (Documents, Downloads, ...) | Created by the installer and, if missing, by `tekne-session` at each login (`xdg-user-dirs-update`) | Edit `~/.config/user-dirs.dirs`. |

### Starting the desktop

- **Plain console on tty1:** create `~/.config/tekne/no-startx`. Logging in on
  tty1 then gives a shell; run `startx` yourself when you want the desktop.
- **Your own X session:** a `~/.xsession` or `~/.xinitrc` replaces
  `tekne-session` entirely.
- **Autologin after the LUKS passphrase** (DEC-042, encrypted installs only): new
  installs choose it in the installer. On an existing install, run
  `sudo tekne-autologin on` (or `on USER`), and `sudo tekne-autologin off` to go back.
  `tekne-autologin status` shows the setting. It takes effect at the next boot.
  The lock screen, `sudo` and tty2–6 still ask for your password, and so does
  your keyring, once per session, the first time an app needs a secret. Only the
  first login of each boot is automatic: after you log out, or if X crashes, tty1
  asks for your password. If you turned autologin on with 0.3-rc1 or rc2, run
  `sudo tekne-autologin on` once more to get this.
- **If X fails to start,** tty1 stays on a console shell for the rest of the boot
  instead of retrying, so a broken setup can't loop through autologin. Fix the
  problem (X's log is `~/.local/state/xorg/Xorg.0.log`, and its error messages are
  in `~/.local/state/tekne/startx.log`), then
  `rm ~/.cache/tekne/startx-failed && startx`.

### Cursor, VS Code and VSCodium

Cursor, VS Code and VSCodium are Electron apps, and Electron chooses its
secret store from `XDG_CURRENT_DESKTOP`. Tekne's herbstluftwm session leaves
that variable unset. Electron then sees an unknown desktop and stores secrets
with its `basic_text` fallback. The editor warns "An OS keyring couldn't be
identified..." and offers "Use Weaker Encryption", even when gnome-keyring is
running and the `login` keyring is unlocked (DEC-030). Brave and Melia aren't
affected: their keys are already in that keyring. Setting it to `GNOME` would
make `OnlyShowIn=` autostart entries and portals treat this session as GNOME.

To use the keyring, open the Command Palette, run `Preferences: Configure
Runtime Arguments`, and add this property to the object in `argv.json`:

```json
"password-store": "gnome-libsecret"
```

Restart the editor. Cursor, VS Code and VSCodium each have their own
`argv.json`; add the property in each one you use.

## Default applications

| What | How to change it |
|---|---|
| Web browser (Brave Origin) | `xdg-settings set default-web-browser firefox-esr.desktop`, which writes `~/.config/mimeapps.list`. Programs that call `x-www-browser` use `sudo update-alternatives --config x-www-browser`. |
| Other file types (PDF, images, text, folders) | Tekne's choices are in `/etc/xdg/mimeapps.list`; entries in `~/.config/mimeapps.list` take precedence. |
| Text editor (`editor`, `vi`) | `sudo update-alternatives --config editor` (nano by default) or `--config vi`; `$EDITOR` and `$VISUAL` override it for programs that read them. neovim is `tekne-neovim`, upstream's release (DEC-050), and reads `~/.config/nvim/` as usual. |
| Terminal (`x-terminal-emulator`) | `sudo update-alternatives --config x-terminal-emulator`. `Mod+Return` runs `tekne-terminal`; change that in your autostart copy. |
| Email (Melia, not installed) | `sudo tekne-get-melia` downloads it and installs it only if its signature and checksum verify (DEC-029). |

## System settings

### Firewall

`/etc/tekne/nftables.conf`, loaded at boot by the `tekne-firewall` init
script (DEC-023). Inbound traffic is dropped except replies, loopback, IPv6
housekeeping, and local container and VM bridges (podman, Docker, libvirt).
To open a port, add a rule to the `input` chain, for example `tcp dport 22
accept`, then:

```sh
sudo service tekne-firewall reload
sudo service tekne-firewall status
```

`sudo service tekne-firewall stop` removes it until the next boot.

### Boot screen and console

- **Console colours and messages:** `/etc/default/grub.d/tekne-console.cfg`
  sets the Tokyo Night console palette and `loglevel=3` (DEC-037). Edit it,
  then run `sudo update-grub`.
- **Everything on screen while booting:** remove `quiet` from
  `GRUB_CMDLINE_LINUX_DEFAULT` in `/etc/default/grub`, then `sudo update-grub`.
  Without `quiet`, the banner above the LUKS prompt is also skipped.
- **Hardware quirks on the kernel command line:**
  `/etc/default/grub.d/tekne-asus-gpio-wake.cfg` adds one only on the ASUS ROG
  Zephyrus G15 GA503RM, so an HDMI monitor doesn't wake it from suspend (DEC-044).
  Edit it, then run `sudo update-grub`.
- **GRUB theme:** `/etc/default/grub.d/tekne-theme.cfg` selects
  `/boot/grub/themes/tekne`. Point `GRUB_THEME` elsewhere, or delete the line
  for GRUB's plain menu, then `sudo update-grub`.

### Swap and hibernation

The installer creates `/swapfile` the size of your RAM and configures resume
for it (DEC-017). Hibernation depends on the swapfile's position on disk, so
don't recreate or move it by hand. To resize it:

```sh
sudo tekne-swap-resize 32    # GiB; at least your RAM, to hibernate reliably
```

### Kernel

Tekne's kernel comes from Devuan's `excalibur-backports` (DEC-036). The pin is
`/etc/apt/preferences.d/tekne-backports.pref`. To go back to the stable
kernel, delete that pin, then:

```sh
sudo apt install linux-image-amd64/excalibur
```

Keep the backports kernel installed until the stable one has booted
successfully; GRUB lists both under "Advanced options".

### Kernel log

Installed systems keep the kernel's log, what `dmesg` shows, in
`/var/log/kern.log` (DEC-049). It's rotated weekly, or sooner once it's over
50 MB, and old logs are kept for eight weeks (`kern.log.1`, then compressed).
The rotation is one of cron's daily jobs, which `anacron` runs at boot or within
an hour once they're due, on AC power. To let it run on battery too, set
`ANACRON_RUN_ON_BATTERY_POWER=yes` in `/etc/default/anacron`.
It's readable by root and the `adm` group:

```sh
sudo less /var/log/kern.log
sudo grep -a 'Linux version' /var/log/kern.log    # each boot's first line
sudo zgrep -a 'Linux version' /var/log/kern.log*  # the older logs too
sudo adduser "$USER" adm    # optional: read it without sudo after your next login
```

rsyslog syncs each batch of lines to the disk, so a hang or a power cut keeps
the lines before it. Still, search the log with `grep -a`: a power cut while a
line was being written, or one before 0.4, which didn't sync, can leave NUL bytes
in it. Plain `grep` then treats the file as binary and prints no matching lines
after them, only "binary file matches".

Only the kernel's log is kept; other programs' syslog messages aren't. To keep
those too, load rsyslog's socket input in a file of your own, for example
`/etc/rsyslog.d/50-syslog.conf`:

```
module(load="imuxsock")
*.*;kern.none;auth,authpriv.none	-/var/log/syslog
auth,authpriv.*			/var/log/auth.log
```

then `sudo service rsyslog restart`, and give those files a logrotate entry of
your own in `/etc/logrotate.d/`. Tekne's own configuration, which
`/etc/rsyslog.conf` and `/etc/logrotate.d/rsyslog` link to, is in
`/usr/share/tekne/rsyslog/`; Devuan's is diverted to `/usr/share/tekne/diverted/`.

If you installed rsyslog yourself before 0.4, `tekne-config` replaces its
configuration, and its other logs (`/var/log/syslog`, `auth.log`, `cron.log`,
`mail.log`, `user.log` and their rotated copies) are no longer written. Tekne
doesn't delete them; remove them once you don't need them.

### NVIDIA graphics

Tekne uses the open `nouveau` driver for NVIDIA GPUs. For NVIDIA's own driver,
with PRIME offload on hybrid laptops and the GPU powered off when idle, install
it from NVIDIA's repository (DEC-041). It supports Turing (GTX 16xx, RTX 20xx)
and newer GPUs, and needs Secure Boot off (DEC-016), like Tekne itself:

```sh
sudo apt install tekne-nvidia-repo
sudo apt update
sudo apt install tekne-nvidia
```

`tekne-nvidia-repo` adds NVIDIA's repository, pinned to the driver's own
packages (DEC-026). Systems without it never contact NVIDIA. `tekne-nvidia`
installs the driver and builds its kernel module with DKMS, which takes a few
minutes and needs about 1 GiB, then sets it up for Tekne. Reboot afterwards.

- The desktop stays on the integrated GPU. To run a program on the NVIDIA GPU:
  `tekne-prime-run PROGRAM`, for example `tekne-prime-run glxinfo -B`.
- Each new kernel from `apt upgrade` gets the module rebuilt by DKMS. Tekne's
  build checks that NVIDIA's module builds for every kernel it ships.
- Suspend and hibernate work through the driver itself, with no extra setup.
  Hybrid sleep is turned off (`loginctl hybrid-sleep` is refused), because the
  driver doesn't survive returning from a hibernation without a fresh boot; at
  critical battery the laptop hibernates instead (DEC-041).
- The idle GPU powers off on AC too. TLP keeps devices powered when plugged
  in, so `tekne-nvidia` lists the GPU's PCI functions and the bridges above them
  in `/etc/tlp.d/50-tekne-nvidia.conf`, which TLP reads at boot and at every
  power-source change (DEC-041). A `RUNTIME_PM_ENABLE` of your own in
  `/etc/tlp.conf` replaces it. If the GPU's PCI addresses ever change,
  `sudo dpkg-reconfigure tekne-nvidia` rewrites the file.
- On a laptop whose NVIDIA GPU isn't the boot GPU, `nvidia-drm` loads without its
  framebuffer console (`fbdev=0`), which would otherwise light a monitor plugged into
  the NVIDIA GPU at boot and keep the GPU on. `/usr/libexec/tekne/tekne-nvidia-fbdev`
  decides, and `/etc/modprobe.d/tekne-nvidia.conf` asks it (DEC-041).
- After some boots with a monitor plugged into the NVIDIA GPU, the idle GPU stays on
  anyway, which shortens battery life. The cause isn't known yet (DEC-041). To check,
  read `/sys/bus/pci/devices/0000:01:00.0/power/runtime_status` (with your GPU's
  address from `lspci`) after a minute idle. If it says `active`, reboot, with the
  monitor unplugged if it happens again.
- In hybrid mode, outputs wired to the NVIDIA GPU (often HDMI) don't work;
  outputs on the integrated GPU do. ASUS laptops with a GPU MUX can switch to
  the NVIDIA mode instead (below).

#### The NVIDIA mode (ASUS laptops with a GPU MUX)

Some ASUS laptops, the ROG Zephyrus G15 among them, have a GPU MUX: a switch in
the firmware that wires the panel to the NVIDIA GPU instead of the integrated one.
In the NVIDIA mode the NVIDIA GPU drives the panel and every port, HDMI included;
it stays on for the whole session, so the battery lasts less. Hybrid mode stays
the default (DEC-048). The MUX changes only at boot:

```sh
tekne-gpu-mode                 # the mode now, and after a reboot
sudo tekne-gpu-mode nvidia     # then reboot
sudo tekne-gpu-mode hybrid     # then reboot, to switch back
```

`tekne-gpu-mode nvidia` refuses without a MUX, or unless every installed kernel
has NVIDIA's module. If X doesn't start in the NVIDIA mode, press `Ctrl+Alt+F2`,
log in, run `sudo tekne-gpu-mode hybrid` and reboot.

- X drives the NVIDIA GPU with `modesetting`, not NVIDIA's own X driver, which
  can't drive outputs. Tekne's `xserverrc`, which replaces xinit's (diverted to
  `/usr/share/tekne/diverted/xserverrc`), passes `/etc/X11/tekne-nvidia-mode.conf`
  to X only in this mode. A `~/.xserverrc` of your own replaces Tekne's.
- Monitors connected at login are turned on; one plugged in later is turned on
  with `xrandr` or arandr, as in hybrid mode. Each gets its own bar.
- NVIDIA's driver shows nothing on an output that doesn't start at the desktop's
  top-left corner. Until NVIDIA fixes it, `tekne-bar-watch` gives every such output
  a tenth-of-a-pixel `xrandr` transform, which brings its picture back; `xrandr`
  then reports it one pixel wider.
- `tekne-prime-run` still works, though everything already runs on the NVIDIA GPU.
- Closing the lid doesn't suspend while an external monitor is connected: elogind
  counts the laptop as docked. To suspend anyway, use the power menu, or set
  `HandleLidSwitchDocked=suspend` in a file in `/etc/elogind/logind.conf.d/`.
- Removing `tekne-nvidia` while the MUX is set to the NVIDIA mode sets it back to
  hybrid, from the next boot.

To go back to `nouveau`, remove the driver with `tekne-nvidia-remove`, then
reboot. It purges both packages and everything built from the driver's source
packages, including the configuration that blacklists `nouveau`; apt lists it all
and asks first:

```sh
sudo tekne-nvidia-remove
```

`apt purge --autoremove tekne-nvidia` alone would leave most of the driver
installed. GTK 4 needs `libvulkan1`, which recommends a Vulkan driver, and apt
keeps every installed Vulkan driver it could use, NVIDIA's included. The compiler
and the running kernel's headers stay installed afterwards (apt keeps those), as
does the module-signing key DKMS made in `/var/lib/dkms/`.

### APT repositories

Besides Devuan's, Tekne enables its own repository (DEC-040), Brave's and
XLibre's repositories and `excalibur-backports`, each pinned to the few
packages Tekne takes from it (DEC-026). NVIDIA's is added only by
`tekne-nvidia-repo` (see above). The files are
`/etc/apt/sources.list.d/tekne*.sources`,
`/etc/apt/sources.list.d/brave-browser-release.sources` and
`/etc/apt/preferences.d/tekne*.pref`. To install another package from
backports, name the suite: `sudo apt install foo/excalibur-backports`.

### Updating Tekne

`sudo apt update && sudo apt upgrade` updates everything from 0.2 on,
including Tekne's own `tekne-*` packages, which come from Tekne's APT
repository (DEC-040). A system installed from 0.1 needs one extra step first,
and release candidates are a one-line change: see "Update an installed Tekne"
in the [README](../README.md).

From 0.4, neovim comes from `tekne-neovim` (DEC-050). An upgrade from 0.3
leaves Excalibur's `neovim` 0.10 installed but unused: `nvim`, `vi` and the
other alternatives already run Tekne's. Remove it with
`sudo apt remove neovim neovim-runtime`, then `sudo apt autoremove`.

If you edit `/etc/apt/sources.list.d/tekne.sources` (for example to follow
release candidates), dpkg asks whether to keep your version when a
`tekne-apt-sources` update changes that file. Keep yours unless the update's
notes say the address or key changed.
