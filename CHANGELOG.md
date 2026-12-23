# Changelog

## Unreleased

<!-- For the release commit: rename this heading (docs/building.md, "Release");
fill in the kernel and driver versions under "Tested"; and drop the 7.3 kernel
limitation once Phase 20's check has passed with NVIDIA 620.85.02 or later
(DEC-041). -->

Tekne 0.4 finishes the hybrid-graphics laptop (SPEC §10).
- **HDMI works** on ASUS laptops whose HDMI port is wired to the NVIDIA GPU, in an
  opt-in mode that takes a reboot.
- **The idle NVIDIA GPU powers off on AC too,** not only on battery.
- **Quieter sleep:** the development laptop no longer wakes with every 1% the
  battery drops, or because a monitor is plugged in.
- **A bar on every monitor,** showing only what the hardware has.
- **neovim 0.12,** and a kernel log that survives a crash.

Tested in CI on every build (BIOS and UEFI, plain and LUKS, hibernation
included), and on the development laptop, an ASUS ROG Zephyrus G15 GA503RM (AMD
and NVIDIA RTX 3060).

**Upgrading from 0.3:**

```sh
sudo apt update && sudo apt upgrade
```

Use `apt`, not `apt-get upgrade`, which would hold `tekne-desktop` back for its
new dependencies. Then reboot, which several of the fixes need. After that:
- **Debian's neovim** is no longer used. Remove it with
  `sudo apt remove neovim neovim-runtime`, then `sudo apt autoremove`.
- **If you copied the herbstluftwm autostart,** yours still starts a single bar.
  [docs/customizing.md](https://github.com/GraeWolf/tekne/blob/master/docs/customizing.md),
  "The desktop session", says which lines to replace.
- **If you installed rsyslog yourself,** Tekne's configuration replaces yours, and
  only the kernel's log is written from then on. "Kernel log" in the same guide says
  how to keep the others.

### What's new
- **HDMI through the GPU MUX** (DEC-048): on ASUS laptops with a GPU MUX and
  `tekne-nvidia`, `sudo tekne-gpu-mode nvidia` and a reboot make the NVIDIA GPU
  drive the panel and every port, HDMI included. `sudo tekne-gpu-mode hybrid`
  switches back. Hybrid mode stays the default, because the NVIDIA mode keeps the
  GPU on and shortens battery life.
- **NVIDIA's idle GPU powers off on AC** (DEC-041): `tekne-nvidia` tells TLP to
  leave the GPU, its audio and its PCI port on automatic power management.
  `nvidia-drm` also no longer lights a monitor at boot in hybrid mode.
- **The bar** (DEC-047): one per monitor, with the tray on the primary one. The
  battery, brightness, Wi-Fi and wired modules appear only where the hardware has
  them, and brightness is new.
- **neovim 0.12** (DEC-050): `tekne-neovim` packages upstream's release, pinned by
  checksum, in place of Excalibur's 0.10.
- **A kernel log on disk** (DEC-049): installed systems keep `/var/log/kern.log`,
  synced as it's written and rotated weekly.
- **Packages:** `tekne-neovim`, `rsyslog`, `logrotate`, `cron`, `anacron`.

### Fixed
- **Wakes with the lid closed** (DEC-044, DEC-046): on laptops with the ASUS N-KEY
  USB keyboard, each 1% the battery dropped woke the system through the old
  keyboard port. That port no longer wakes it.
- **Wakes with an HDMI monitor plugged in** (DEC-044): on the ASUS GA503RM, every
  suspend ended at once. A kernel parameter, added on that model only, stops it.
- **The built-in keyboard after a console switch** (DEC-044): ASUS N-KEY keyboards
  stopped typing in X after `Ctrl+Alt+F2` and back.

**Known limitations:**
- On 7.3 kernels the idle NVIDIA GPU never powers off with NVIDIA's driver before
  620.85.02 (DEC-041).
- After some boots in hybrid mode with a monitor plugged into the NVIDIA GPU, the
  idle GPU stays on, which shortens battery life. The cause isn't known.
- In hybrid mode, monitors on the NVIDIA GPU still don't work, and laptops without
  an ASUS GPU MUX have no other mode. Monitors on the development laptop's USB-C
  ports haven't been tested.
- Desktops with only an NVIDIA GPU haven't been tested with 0.4's `tekne-nvidia`.
- With NVIDIA's driver, hybrid sleep is off (UPower hibernates instead). The
  hibernation that failed for lack of memory in 0.3 didn't recur in 0.4's checks,
  including one after three days of uptime.
- With the lid closed, the development laptop's battery drains about 1.7% an hour.
- XLibre aborting as the laptop suspends, and the hard hangs, both listed under 0.3,
  haven't been seen on the development laptop since 0.3's release. Their causes were
  never found.
- Secure Boot must be off (DEC-016), and NVIDIA's DKMS module is unsigned.
- The installer takes a whole disk: no dual-boot or manual partitioning (DEC-005).
- The artwork is a placeholder, and the console login greeting still names
  Devuan (DEC-035).

## 0.3 (2026-10-24)

Tekne 0.3 makes a hybrid-graphics laptop a daily driver (SPEC §9).
- **NVIDIA's own driver,** as an opt-in install, with PRIME offload and the idle
  GPU powered off.
- **One passphrase to the desktop:** encrypted installs can go from the LUKS
  passphrase straight to the desktop.
- **Suspend, hibernate and resume are more reliable** on every machine, and a
  laptop left asleep no longer drains its battery or loses its session at a
  flat battery.
- **Less rough everyday use:** an icon bar, floating pop-ups, and shell defaults.

Tested in CI on every build (BIOS and UEFI, plain and LUKS, hibernation
included), and on two machines: the development laptop, an ASUS ROG Zephyrus
G15 (AMD and NVIDIA RTX 3060, kernel 7.2.9), and a desktop with an NVIDIA RTX
4060 Ti, which runs on X's `fbdev` driver.

**Upgrading from 0.2:**

```sh
sudo apt update && sudo apt upgrade
```

Use `apt`, not `apt-get upgrade`: `tekne-desktop` gains new dependencies,
which `apt-get upgrade` would hold it back for. Then, optionally:
- **Shell defaults** for users created before 0.3: add this line to
  `~/.bash_aliases`:
  `[ -r /usr/share/tekne/bash/tekne.bashrc ] && . /usr/share/tekne/bash/tekne.bashrc`
- **Autologin** on an encrypted install: `sudo tekne-autologin on`, then reboot.
- **NVIDIA's driver:** the three commands in
  [docs/customizing.md](https://github.com/GraeWolf/tekne/blob/v0.3/docs/customizing.md#nvidia-graphics), "NVIDIA graphics".

**From a 0.3 release candidate:** `sudo apt update && sudo apt upgrade`. If you
turned autologin on with 0.3-rc1 or rc2, run `sudo tekne-autologin on` once
more; `tekne-autologin status` says whether you need to. Systems that follow
`excalibur-rc` also get later candidates; to follow releases only, change
`Suites: excalibur-rc` back to `Suites: excalibur` in
`/etc/apt/sources.list.d/tekne.sources`.

### What's new
- **NVIDIA's driver, opt-in** (DEC-041): `tekne-nvidia-repo` adds NVIDIA's
  repository, pinned to the display driver, and `tekne-nvidia` installs the
  driver (615, open kernel modules, Turing and newer) with PRIME offload
  (`tekne-prime-run`), power-off of the idle GPU, and suspend and hibernate
  without systemd. `sudo tekne-nvidia-remove` goes back to `nouveau`.
- **Autologin after the LUKS passphrase** (DEC-042): the installer asks
  (default yes), and existing installs run `sudo tekne-autologin on`. Only the
  first login of each boot is automatic. The lock screen, `sudo`, tty2–6 and
  later logins still ask for the password, and the keyring asks for it once
  per session.
- **Battery:** AC adapters no longer wake a sleeping laptop (DEC-046), and
  UPower saves the session to disk at 2% battery (DEC-017).
- **Resume:** X takes its seat from elogind (DEC-045), ASUS N-KEY keyboards come
  back after deep sleep (DEC-044), and TLP's sleep hook runs (DEC-025).
- **Desktops without a usable GPU driver:** a console boot entry for
  installing, X's `fbdev` driver, and the installer keeping `nomodeset`.
- **Desktop polish:** the bar shows all nine tags, a centred clock and Nerd
  Font icons (DEC-043); `nmtui`, Blueman and Pavucontrol float; `cat` is
  `batcat` and fastfetch greets new terminals; `ssh-agent` keeps a key once
  unlocked; XDG user directories exist.
- **Packages:** `bat`, `fastfetch`, `ffmpeg`, `imagemagick`, `openssh-client`,
  `upower`, `xserver-xlibre-video-fbdev`.

**Known limitations:**
- With NVIDIA's driver, monitors on the NVIDIA GPU (HDMI on the development
  laptop, every output on the desktop) don't work yet (DEC-041); that's 0.4's
  work. External monitors on the laptop's AMD ports haven't been tested.
- With NVIDIA's driver, the GPU stays powered on AC, and hybrid sleep is off
  (UPower hibernates instead). After days of uptime, a hibernation can fail
  for lack of memory, and the laptop then can't suspend until it's powered
  off; rebooting every few days avoids it.
- On the development laptop, a closed lid still wakes the system about every
  20 minutes for ~25 seconds (DEC-046), and XLibre occasionally aborts as the
  laptop suspends; the session is then lost, and tty1 asks for the password.
- Two hard hangs in 0.3's first week (2026-10-10) are unexplained; none has
  recurred.
- Secure Boot must be off (DEC-016), and NVIDIA's DKMS module is unsigned.
- The installer takes a whole disk: no dual-boot or manual partitioning (DEC-005).
- The artwork is a placeholder, and the console login greeting still names
  Devuan (DEC-035).

### Changes since 0.3-rc1
- **0.3-rc2:** AC adapters don't wake the system; `upower` for critical battery.
- **0.3-rc3:** autologin only for a boot's first login, after an XLibre abort
  at suspend let autologin start an unlocked desktop mid-suspend; X's error
  output kept in `startx.log`.
- **0.3-rc4:** the console boot entry, X's `fbdev` driver, the installer
  keeping `nomodeset`, and X never running as root.
- **0.3-rc5:** no hybrid sleep with NVIDIA's driver.
- **Since 0.3-rc5:** the build fetches Devuan's packages through
  `pkgmaster.devuan.org`, so one lagging mirror can't break it; installed
  systems still use `deb.devuan.org` (DEC-003).

## 0.3-rc5 (2026-10-24)

### Fixed
- **Critical battery with NVIDIA's driver:** the hybrid sleep that UPower runs
  at 2% battery could leave NVIDIA's driver broken: after it, the laptop
  couldn't suspend, and reboot and poweroff hung until the power button was
  held. Any return from a hibernation without a fresh boot does this to the
  driver. With `tekne-nvidia` installed, hybrid sleep is now turned off, and
  UPower hibernates instead, which powers off (DEC-041). Systems without
  NVIDIA's driver keep hybrid sleep.

**Known limitations** (added to the earlier candidates'):
- After days of uptime, a hibernation can fail for lack of memory to build the
  image. With NVIDIA's driver, the laptop then can't suspend until it's powered
  off. Rebooting every few days avoids it.

## 0.3-rc4 (2026-10-21)

Installing Tekne on a desktop whose NVIDIA GPU drives its monitors, where the
live desktop didn't start and the installed system hung at boot.

### Added
- **"Tekne live (console, no desktop)" in the boot menu** (hotkey `t`). It
  boots without the GPU driver (`nomodeset`) and leaves tty1 at a shell, with
  `sudo tekne-install` in the login message, for machines where no desktop
  comes up.
- **A desktop without a GPU driver.** X's `fbdev` driver is installed, so X can
  draw on the firmware's framebuffer: one display, at the firmware's
  resolution, with no acceleration. This is what "safe graphics" uses, and any
  system booted with `nomodeset` or with its GPU driver blacklisted.

### Changed
- **The installer keeps `nomodeset`** when the live session was booted with it
  ("safe graphics" or the console entry). It's set in
  `/etc/default/grub.d/tekne-nomodeset.cfg`, and the installer says so. To use
  the GPU driver later, delete that file and run `sudo update-grub`.
- **X always runs as your user, never as root.** X's wrapper used to run X as
  root when there was no GPU driver to use. `tekne-config` now adds
  `needs_root_rights=no` to `/etc/X11/Xwrapper.config`, unless that file
  already sets `needs_root_rights` (DEC-045).

### Fixed
- **"Safe graphics" never reached a desktop:** with `nomodeset` there was no X
  driver at all. It works on UEFI machines now.
- **A broken X restarted forever in the live session:** live-config's own
  `startx` loop on tty1 ran after Tekne's, which stops after a failure. It's
  turned off, so tty1 falls back to a console as installed systems do (DEC-042).

**Known limitations** (added to 0.3-rc3's):
- With BIOS, "safe graphics" ends at a console: `nomodeset` leaves X no
  framebuffer there.
- On an NVIDIA RTX 4060 Ti (Ada), `nouveau` hangs the boot at "Waiting for
  /dev to be fully populated". Install from "safe graphics" or the console
  entry, which keeps `nomodeset`. The NVIDIA driver (`tekne-nvidia`) can't
  drive monitors plugged into the NVIDIA GPU yet (DEC-041); that's 0.4's work.

## 0.3-rc3 (2026-10-18)

Fixes from 0.3-rc2's first night on the development laptop.

### Fixed
- **Autologin could leave an unlocked desktop and keep the laptop awake.** When
  X crashed as the laptop suspended (an XLibre bug, rare), tty1's autologin
  started a new X at once: unlocked, and in the middle of the suspend. Once,
  the suspend then never finished, and the battery ran flat with the lid
  closed. Now only the first login of each boot is automatic; after a logout or
  a crash, tty1 asks for the password (DEC-042). **If you turned autologin on
  with 0.3-rc1 or rc2, run `sudo tekne-autologin on` again**: `tekne-autologin
  status` shows whether you need to.

### Changed
- Logging out of the desktop with autologin on returns to a password prompt,
  instead of logging straight back in.
- X's own error messages are kept in `~/.local/state/tekne/startx.log`.

**Known limitations** (added to 0.3-rc2's):
- XLibre occasionally aborts when the laptop suspends (seen twice in one night
  on the development laptop). The session is lost; tty1 then asks for the
  password. `startx.log` holds the reason for an upstream report.

## 0.3-rc2 (2026-10-17)

Fixes from dogfooding 0.3-rc1 on the development laptop.

### Fixed
- **Battery drained while suspended:** with the lid closed, the laptop woke
  every ~30 seconds and went back to sleep, until the battery died. Its
  firmware sends "AC changed" notifications with nothing plugged in, and an AC
  adapter was allowed to wake the system. AC adapters no longer wake any Tekne
  system (DEC-046); the lid, keyboard and power button still do.

### Added
- **Critical battery:** `upower` is installed. At 2% battery it hybrid-sleeps:
  the session is saved to disk and the laptop suspends, so a flat battery no
  longer loses it (DEC-017). Apps also get battery status from it.

**Known limitations** (added to 0.3-rc1's):
- On the development laptop, a closed lid still wakes the system about every
  20 minutes for ~25 seconds, on an ACPI notification from the firmware
  (DEC-046). It sleeps deeply in between.
- Two hard hangs on 2026-10-10 are unexplained: the laptop kept no kernel log
  then. If you see one, the kernel log from that boot is the useful part.

## 0.3-rc1 (2026-10-06)

Tekne 0.3 makes a hybrid-graphics laptop a daily driver (SPEC §9).
- NVIDIA's own driver is an opt-in install, with PRIME offload and the idle
  GPU powered off.
- Encrypted installs can go from the LUKS passphrase straight to the desktop.
- Resume is more reliable on every machine.
- The bar, the shell and a few pop-ups are less rough.

Tested in CI on every build (BIOS and UEFI, plain and LUKS, hibernation
included), and on the development laptop, an ASUS ROG Zephyrus G15 (AMD and
NVIDIA RTX 3060), with kernel 7.2.6.

**Upgrading from 0.2:**

```sh
sudo apt update && sudo apt upgrade
```

Use `apt`, not `apt-get upgrade`: `tekne-desktop` gains new dependencies,
which `apt-get upgrade` would hold it back for. Then, optionally:
- **Shell defaults** for users created before 0.3: add this line to
  `~/.bash_aliases`:
  `[ -r /usr/share/tekne/bash/tekne.bashrc ] && . /usr/share/tekne/bash/tekne.bashrc`
- **Autologin** on an encrypted install: `sudo tekne-autologin on`, then reboot.
- **NVIDIA's driver:** the three commands in
  [docs/customizing.md](https://github.com/GraeWolf/tekne/blob/v0.3-rc1/docs/customizing.md#nvidia-graphics), "NVIDIA graphics".

**Testing a release candidate** on 0.2: in
`/etc/apt/sources.list.d/tekne.sources`, change `Suites: excalibur` to
`Suites: excalibur-rc`, then upgrade as above. A system installed from a
candidate's ISO follows `excalibur` and gets 0.3 when it's released.

### Added
- **NVIDIA's driver, opt-in** (DEC-041): `tekne-nvidia-repo` adds NVIDIA's
  repository, pinned to the display driver, and `tekne-nvidia` installs the driver
  (615, open kernel modules, Turing and newer) with PRIME offload
  (`tekne-prime-run`), power-off of the idle GPU, and suspend and hibernate
  without systemd. Neither is in the ISO; docs/customizing.md has the three
  commands, and `sudo tekne-nvidia-remove` goes back to `nouveau`. Every build
  checks that NVIDIA's module builds for its kernel.
- **Autologin after the LUKS passphrase** (DEC-042): on encrypted installs, one
  passphrase from power-on to the desktop. The installer asks (default yes), and
  existing installs run `sudo tekne-autologin on`. The lock screen, `sudo` and
  tty2–6 still ask for the password, and the keyring asks for it once per
  session. If X fails within 15 seconds, tty1 stays on a console shell for the
  rest of the boot instead of looping.
- **Bar:** all nine tags (active, occupied or empty), the clock in the centre,
  and icons instead of text for volume, Wi-Fi, Ethernet, battery and the clock,
  from Nerd Fonts' "Symbols Only" fonts (v3.5.1, pinned by checksum, DEC-043).
  The same fonts are fontconfig's fallback after JetBrains Mono, so icons also
  render in the terminal.
- **Floating windows:** `nmtui` (from the bar's network modules, through the new
  `tekne-nmtui`), Blueman's manager and Pavucontrol open floating and centred.
- **Shell defaults** for new users, through `~/.bash_aliases` from `/etc/skel`:
  `cat` runs `batcat --paging=never`, and fastfetch, with Tekne's logo, runs
  when `tekne-terminal` opens a terminal. Users created before 0.3 can opt in
  with one line (above, and in docs/customizing.md).
- **SSH keys:** `AddKeysToAgent yes`, so the session's `ssh-agent` asks for a
  key's passphrase once per session. `openssh-client` is now installed (the
  client only; there's still no SSH server).
- **XDG user directories** (Documents, Downloads, ...): created by the
  installer, and by `tekne-session` at each login if they're missing.
- **Packages:** `bat`, `fastfetch`, `ffmpeg`, `imagemagick`, `openssh-client`.

### Fixed
- **Resume:** X now takes its seat from elogind rather than seatd
  (`LIBSEAT_BACKEND=logind`, DEC-045). Under seatd, X sometimes ignored every
  keyboard after resuming, when a driver forced a VT switch on suspend.
- **ASUS N-KEY keyboards** (`0b05:19b6`) work again after deep sleep: an
  elogind hook re-probes them on resume (DEC-044).
- **TLP's suspend/resume handling** now runs: tlp installs its hook where
  Devuan's elogind doesn't look (DEC-025).
- **Kernel 7.2:** `linux-base` comes from backports too, which kernel 7.2.6
  needs. Without it, builds failed and installed systems stayed on 7.1
  (DEC-036).
- **Installing with kernel 7.2:** its packages hard-link the kernel in
  `/usr/lib/modules` to the copy in `/boot`, a separate partition, so every
  install failed with "Invalid cross-device link". The installer now copies
  `/boot` in a second pass.

### Build and tests
- When a Devuan mirror hasn't synced the backports kernel yet, the build
  fetches it from `pkgmaster.devuan.org`, the archive the mirrors sync from.
  Each file must match the SHA-256 in the signed index (DEC-036).
- New QEMU tests:
  - `tests/smoke/nvidia.py` installs, checks and purges the NVIDIA packages.
  - `install.py`'s LUKS cases check autologin, the lock screen and the
    keyring, and break X on purpose to check tty1 doesn't loop.
  - `upgrade.py` turns autologin on after upgrading, like an existing install.
- `tests/smoke/release.py`, run after publishing a release, checks that a fresh
  install from the released ISO has no `tekne-*` updates waiting.

**Known limitations:**
- Outputs wired to the NVIDIA GPU (HDMI on the development laptop) don't work
  with NVIDIA's driver yet (DEC-041). External monitors on the AMD GPU's ports
  haven't been tested on hardware yet.
- With NVIDIA's driver, the GPU stays powered on AC: TLP keeps it on when
  plugged in.
- Secure Boot must be off (DEC-016), and NVIDIA's DKMS module is unsigned.
- The installer takes a whole disk: no dual-boot or manual partitioning (DEC-005).
- The artwork is a placeholder, and the console login greeting still names
  Devuan (DEC-035).
- Real-hardware testing so far is one laptop.

## 0.2 (2026-10-03)

Tekne 0.2 makes an installed Tekne updatable with apt alone. Tekne's own
packages now come from Tekne's signed APT repository (DEC-040), so
`sudo apt update && sudo apt upgrade` updates them along with Devuan's. The
desktop and installer are the same as 0.1.

- **Tekne's APT repository** is `https://graewolf.github.io/tekne/apt/`,
  set up by `tekne-apt-sources`. Its key is pinned in that package and
  trusted for this repository only, and an APT pin lets it provide nothing
  but `tekne-*` packages, so it can never replace a Devuan package.
- **Signed with a key whose primary half is kept offline:** primary
  `2401BB7742E09C29AA41B29441BEF97FD11D7B37`, signing subkey
  `82C321645DE72C0575A968AC64CE1E0BA73FF9F4`. The subkey expires on
  2027-10-02 and will be replaced before then through an ordinary update.
- **Published only from tested releases:** the repository changes only when
  the maintainer publishes a GitHub release and approves the publish. It's
  built from the exact `.deb`s CI built and tested, each checked against the
  checksum that build recorded, and its signatures are checked against the
  key installed systems trust before anything goes live.
- **Tested on every build:** CI checks that apt accepts the repository only
  with its key and refuses a tampered package. It also installs 0.1 from its
  released ISO, upgrades it through apt, and checks the result, hibernation
  included.

**Upgrading from 0.1:** once, install this release's `tekne-apt-sources`,
then upgrade as usual:

```sh
curl -fLO https://github.com/GraeWolf/tekne/releases/download/v0.2/tekne-apt-sources_0.2_all.deb
sudo apt install ./tekne-apt-sources_0.2_all.deb
sudo apt update && sudo apt upgrade
```

**From 0.2-rc1:** `sudo apt update && sudo apt upgrade`. Systems that follow
`excalibur-rc` also get future release candidates; to follow releases only,
change `Suites: excalibur-rc` back to `Suites: excalibur` in
`/etc/apt/sources.list.d/tekne.sources`.

**Known limitations:**
- Secure Boot must be off (DEC-016).
- The installer takes a whole disk: no dual-boot or manual partitioning (DEC-005).
- Tekne's updates come from GitHub Pages, so they depend on it being up;
  Devuan's packages don't.
- The artwork is a placeholder, and the console login greeting still names
  Devuan (DEC-035).
- Real-hardware testing so far is one laptop: an ASUS ROG Zephyrus G15 with
  AMD and NVIDIA graphics.

### Changes since 0.2-rc1
- None to the system: this is 0.2-rc1 rebuilt from the tag with Devuan's
  current packages.
- CI's upgrade test always starts from the last final release, not a
  release candidate, since that's what users upgrade from.

## 0.2-rc1 (2026-10-02)

First release candidate of Tekne 0.2, which makes an installed Tekne
updatable with apt alone. Tekne's own packages now come from Tekne's signed
APT repository (DEC-040), so `sudo apt update && sudo apt upgrade` updates
them along with Devuan's. The desktop and installer are the same as 0.1.

The repository is signed with a key whose primary half is kept offline:
primary `2401BB7742E09C29AA41B29441BEF97FD11D7B37`, signing subkey
`82C321645DE72C0575A968AC64CE1E0BA73FF9F4`. It's published only from
releases that passed CI and that the maintainer published and approved.

**Testing this candidate on a 0.1 system:**
1. Download this release's `tekne-apt-sources` `.deb` (GitHub may show a `.`
   where the version has a `~`) and install it:
   `sudo apt install ./tekne-apt-sources_*_all.deb`
2. In `/etc/apt/sources.list.d/tekne.sources`, change `Suites: excalibur` to
   `Suites: excalibur-rc`. Release candidates are published only there;
   `excalibur` stays empty until 0.2 is released.
3. `sudo apt update && sudo apt upgrade`. Later candidates arrive the same way.

**Installing from this ISO:** the installed system follows `excalibur`, so
it gets Tekne updates from 0.2 on. Switch it to `excalibur-rc` (step 2 above)
to receive further candidates.

### Added
- Tekne's own APT repository (DEC-040), so installed systems get `tekne-*`
  updates with `apt update && apt upgrade`. `tekne-apt-sources` adds its source
  (`https://graewolf.github.io/tekne/apt/`, suite `excalibur`), its key and a
  pin that allows only `tekne-*` packages from it. It's published from GitHub
  releases once a person publishes one, and signed with a key whose primary
  half is kept offline; fingerprints are in DEC-040.
- `scripts/build-repo.sh` builds and signs the repository;
  `.github/workflows/publish-repo.yml` and `scripts/ci-publish-repo.sh`
  publish it to GitHub Pages after the maintainer approves.
- Every build writes a test repository signed with a throwaway key
  (`out/test-repo/`), and `tests/smoke/repo.py` checks in QEMU that apt takes
  it only with the right key, refuses a tampered package, and never installs
  anything but `tekne-*` from it. CI runs it on every build.
- `build-info.txt` records each `.deb`'s SHA-256, and releases carry the
  `.deb`s, checked against it.
- `tests/smoke/upgrade.py` now installs the previous release from its
  published ISO (pinned in `tests/smoke/previous-release`) and upgrades it to
  the current build with `apt upgrade`, as installed systems will; CI runs it
  on every build. From 0.1 it also runs the one-time step of installing the
  new `tekne-apt-sources`.
- `tests/key-rotation.sh`, run by every build: the signing-subkey rotation
  in docs/building.md, with throwaway keys and Devuan's APT.

### Changed
- The build never contacts Tekne's own repository: `live-build/config/apt/apt.conf`
  blocks it while the image is built, and the build fails if anything came
  from it. Expect "Failed to fetch .../tekne/apt/..." warnings in the build log.
- The build container also installs `gnupg`, to sign repositories.

## 0.1 (2026-10-01)

The first release of **Tekne**: a systemd-free desktop respin of Devuan 6
Excalibur, for technical users on amd64 laptops and desktops.

- **Desktop:** herbstluftwm on XLibre, with polybar, rofi, dunst, picom,
  PipeWire, NetworkManager (`nmtui`), Brave Origin and Firefox ESR, all in Tokyo
  Night colours. Keybindings are listed with `Mod+F1`.
- **Installer:** `sudo tekne-install` installs the live system to a whole disk,
  on BIOS or UEFI, optionally encrypted with LUKS2, with a RAM-sized swapfile
  for hibernation.
- **No systemd:** sysvinit, elogind and eudev; the build fails if any systemd
  package gets in (SPEC §4).
- **Kernel 7.1** from Devuan's `excalibur-backports`.
- **Defaults:** a firewall that drops inbound traffic, no listening services,
  telemetry off in both browsers.
- **Built and tested by CI:** every build boots on BIOS and UEFI, and installs
  on both, with and without LUKS, including hibernate and resume. This release's
  files come from a green build of its tag.

Read [docs/customizing.md](https://github.com/GraeWolf/tekne/blob/v0.1/docs/customizing.md)
to change the defaults and
[docs/building.md](https://github.com/GraeWolf/tekne/blob/v0.1/docs/building.md)
to build your own ISO.

**Known limitations:**
- Secure Boot must be off (DEC-016).
- The installer takes a whole disk: no dual-boot or manual partitioning (DEC-005).
- Tekne's own `tekne-*` packages update by building them from this repository,
  not from an APT repository (DEC-006). Devuan's packages update with `apt` as
  usual.
- The artwork is a placeholder, and the console login greeting still names
  Devuan (DEC-035).
- Real-hardware testing so far is one laptop: an ASUS ROG Zephyrus G15 with
  AMD and NVIDIA graphics.

**Upgrading:** from 0.1-rc2, build this version's packages and install them
(`sudo scripts/build.sh --packages-only`, then
`sudo apt install ./out/packages/tekne-{apt-sources,branding,config,desktop}_*.deb`).
From 0.1-rc1 (satori), follow the steps under 0.1-rc2.

### Changes since 0.1-rc2
- Release documentation only; the system is the same as 0.1-rc2, rebuilt from
  the tag with Devuan's current packages.
- DEC-032 records how `VERSION` advances after a release candidate, so dev
  builds always sort above the last candidate.

## 0.1-rc2 (2026-10-01)

Second release candidate: the distribution is now **Tekne** (formerly
satori), with branding (Phase 4), CI (Phase 5), the 7.1 kernel from
backports, and a styled boot screen. Every build is tested in CI: live boot
on BIOS and UEFI, and installs on BIOS and UEFI, with and without LUKS,
including hibernate and resume.

**Upgrading from 0.1-rc1 (satori):** build this version's packages
(`sudo scripts/build.sh --packages-only`), then run
`sudo apt install --purge ./out/packages/tekne-{apt-sources,branding,config,desktop}_*.deb`
and reboot. It removes the `satori-*` packages cleanly. The LUKS mapping and
hostname keep their names.

### Changed
- **Renamed from satori to Tekne** (DEC-008): packages are now `tekne-*`,
  and so are paths, commands, the firewall table and the ISO name. The
  placeholder art is now a geometric T instead of an ensō.
- Kernel 7.1 from Devuan's `excalibur-backports` instead of stable's 6.12
  (DEC-036). `tekne-apt-sources` adds the suite, pinned to the kernel
  packages only. Fixes ASUS ROG laptop keyboards that `hid-asus` failed to set
  up on 6.12 (dead keyboard, even at the LUKS prompt).
- Firewall (DEC-023): traffic from local container and VM bridges (podman,
  Docker, libvirt) is accepted, as are ports a container engine publishes.
  Before, containers and VMs on a bridge network had no network at all.
- `tekne-config` declares the packages its helper scripts call (herbstluftwm,
  rofi, maim, xclip and others), instead of relying on `tekne-desktop`.
- The no-systemd allowlist (DEC-010) is empty: `libsystemd0` is no longer in
  the image, because Devuan's `libelogind-compat` replaces it.

### Added
- Branding (Phase 4, DEC-034): the `tekne-branding` package. `os-release`
  says Tekne (Devuan's copy is diverted, so `base-files` upgrades can't bring
  it back); a GRUB theme for the live ISO and installed systems, a wallpaper
  and a logo. The artwork is a placeholder, rendered from SVGs in `branding/`
  (CC-BY-SA-4.0).
- Tokyo Night colours for herbstluftwm, polybar, rofi, dunst, alacritty and the
  lock screen; dark Adwaita with Papirus icons for GTK apps.
- A styled boot console (DEC-037): Tokyo Night console colours, firmware
  error spam kept off the screen (`loglevel=3`), and a centred "T E K N E"
  banner above a centred LUKS passphrase prompt. New installs name the
  encrypted disk `tekne`. Still text, no Plymouth (DEC-015).
- `tekne-terminal`: alacritty with Tekne's config unless you have your own.
  It's the `x-terminal-emulator` alternative, which had been xterm's `lxterm`.
- Live ISO boot menu: "Tekne live" and "Tekne live (safe graphics)"
  (`nomodeset`) replace live-build's "Live system" entries and Debian splash.
- CI (Phase 5, DEC-038): GitHub Actions builds the ISO and runs the live-boot
  and install tests on every push to `master` and every pull request, and keeps
  the ISO as a downloadable artifact.
- Releases from CI (DEC-039): pushing a `v*` tag builds and tests it, then
  `scripts/ci-release.sh` checks the build and creates a draft GitHub release
  with the ISO, checksum, manifest and build-info.
- Docs (Phase 6): `docs/customizing.md` (changing an installed system) and
  `docs/building.md` (building, testing, releasing, and where to change
  things); the README links them and says how to try Tekne.
- The build container installs `librsvg2-bin`, to render the artwork.

### Fixed
- Audio sometimes missing after login: WirePlumber exits if PipeWire isn't
  listening yet, and the session started them together. The autostart now
  waits (up to 5 s) for PipeWire's socket first.
- The bar had no battery indicator on laptops whose battery or charger isn't
  named `BAT0`/`ADP1`, polybar's defaults (for example `BAT1` and `ACAD`). The
  herbstluftwm autostart now detects the names from `/sys/class/power_supply`.
- `scripts/build.sh` failed on Tekne itself: the container couldn't resolve
  names, because Tekne's firewall (DEC-023) dropped the forwarded and inbound
  traffic that a container bridge network needs. The build container now uses
  the host's network.
- `service tekne-firewall status` said "NOT loaded" when run without root,
  because nft can't read the ruleset then. It now says it needs root.

## 0.1-rc1 (2026-09-29)

First release candidate: the build system, desktop and installer (Phases 1-3).
Real-hardware checks happen before it's installed on the development laptop
(release candidate gate, SPEC §7).

### Added
- Build system (Phase 1): `scripts/build.sh` builds a hybrid BIOS/UEFI Devuan
  Excalibur live ISO in a pinned build container, using Debian's live-build.
- Package manifest, checksum and `build-info.txt` for every build.
- No-systemd check (SPEC.md §4) that fails the build; `libsystemd0` is the only
  allowlisted package.
- Headless QEMU boot test for BIOS and UEFI (`tests/smoke/live-boot.py`) and an
  interactive launcher (`scripts/test-in-qemu.sh`).
- Desktop (Phase 2): `satori-desktop`, `satori-config` and `satori-apt-sources`
  packages, built from `packages/` into `out/packages/`. The live session logs
  in on tty1 and starts herbstluftwm with polybar, rofi, dunst, picom, CopyQ,
  PipeWire and gnome-keyring.
- Brave Origin (default browser) and XLibre from their own repositories, with
  keys scoped by `Signed-By`, APT pins, and a build-time check that no other
  package came from them. `brave-keyring`'s globally trusted key is diverted.
- Firmware and CPU microcode for common laptop hardware.
- `satori-get-melia`: downloads Melia and installs it only if the signature and
  checksum verify.
- Security and privacy defaults (DEC-023): nftables firewall (`satori-firewall`),
  Firefox ESR and Brave telemetry policies, Wi-Fi scan MAC randomisation.
- Installer (Phase 3): `satori-install`, a gum TUI that installs the live system
  to a whole disk with optional LUKS2, on BIOS or UEFI, with a RAM-sized
  swapfile and resume configured for hibernation. Unattended mode for tests.
- `satori-swap-resize` recreates the swapfile and keeps hibernation working.
- `tests/smoke/install.py`: unattended {BIOS, UEFI} × {plain, LUKS} installs in
  QEMU, each booted and checked. Answers reach the VM through QEMU fw_cfg, so
  automated installs can't run on real hardware.
- Package versions rise with every build (DEC-032), so an installed system
  upgrades with `apt install ./out/packages/...`; `tests/smoke/upgrade.py`
  tests it. `scripts/build.sh --packages-only` builds just the `.deb`s.
- README: one command installs the tools to build satori on satori (DEC-033).

### Fixed
- Installer: the timezone and keyboard steps showed only a few matches,
  because the current value was pre-typed as the search. They now start with
  the full list (418 timezones, including aliases such as Europe/Oslo) and the
  current value first.
- Console logins now unlock the GNOME keyring (no create or unlock prompts).
- Live-session autologin on Excalibur: live-config's sysvinit component never
  ran, so satori ships its own using agetty `--autologin`.
