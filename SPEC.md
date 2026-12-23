# Tekne — Project Specification

> Living document. Decisions and their rationale live in [DECISIONS.md](DECISIONS.md);
> this file describes *what* Tekne is and *how we'll know each phase is done*.
> Detailed designs: [docs/desktop-stack.md](docs/desktop-stack.md), [docs/installer.md](docs/installer.md).

## 1. Overview

**Tekne** is a systemd-free, amd64 desktop Linux distribution built as a respin of
**Devuan Excalibur** (Devuan 6, Debian Trixie-based). It ships a preconfigured
**herbstluftwm** tiling desktop on X11 and a keyboard-driven **TUI installer** built
with `gum`.

### Goals
- A hybrid (BIOS + UEFI) ISO that boots to a working live desktop and installs to disk.
- No systemd as init or as a package, as defined precisely in §4.
- Opinionated, keyboard-first defaults that a technical user can adopt or strip down easily.
- The whole build is scripted from this repository. There are no manual or undocumented steps.
- tekne-specific configuration ships as `.deb` packages, so it survives `apt upgrade` and stays under dpkg's control.

### Non-goals (v1)
- Custom kernel or kernel patches. We use Devuan's stock kernel, from `excalibur-backports` (DEC-036).
- Hosting or mirroring Devuan packages. Tekne packages are built in-repo and baked into the ISO (DEC-006). From 0.2, Tekne's own APT repository carries only those packages (DEC-040). Third-party repositories are allowed only under DEC-026.
- Wayland. herbstluftwm is X11-only.
- Manual partitioning, dual-boot, or filesystems other than ext4 in the installer.
- Secure Boot (DEC-016) and Plymouth (DEC-015).
- Architectures other than amd64.
- Bit-for-bit reproducible ISOs. v1 targets a *repeatable* build (§5.3).

## 2. Audience

Technical Linux users, starting with the maintainer. They are comfortable with a
tiling window manager, a terminal, and editing dotfiles. They want a systemd-free
daily driver without hand-assembling Devuan plus a window manager each time.

In practice this means:
- Documentation can assume Linux literacy. It still has to be complete for anything tekne-specific, such as keybindings, config locations, and how to rebuild.
- Defaults should be discoverable (for example a keybinding cheatsheet), but no GUI settings apps are required.
- A single-user laptop or workstation is the primary target. Server and embedded use are out of scope.

## 3. Architecture

### 3.1 Base system
| Item | Value |
|---|---|
| Base | Devuan Excalibur (`excalibur`, `excalibur-updates`, `excalibur-security`) |
| Mirror | `deb.devuan.org/merged` on installed systems; the build fetches through `pkgmaster.devuan.org/merged` (DEC-003) |
| Archive areas | `main contrib non-free non-free-firmware` (see DEC-013) |
| Init | `sysvinit-core` |
| Session/seat | `elogind` + `libpam-elogind`, `polkitd` |
| Kernel | Devuan/Debian stock `linux-image-amd64`, from `excalibur-backports` (DEC-036) |
| Package manager | APT, unmodified |
| Third-party repos | Brave (`brave-origin`, `brave-keyring`) and XLibre for Devuan (`xlibre*`), each pinned to specific packages (DEC-026). From 0.3, opt-in: NVIDIA's, for the display driver (DEC-041) |
| Tekne repo | From 0.2: `https://graewolf.github.io/tekne/apt/`, pinned to `tekne-*` packages (DEC-040) |

### 3.2 Build tooling
- **Debian's live-build** (`1:20250505+deb13u1`, pinned by checksum), configured for Devuan (DEC-003). Devuan's own `live-build` package is a 2016 fork without UEFI support, so it isn't used.
  - All `lb config` flags live in `live-build/auto/config`. Nobody types flags by hand.
  - Mirrors, distribution, and archive areas must be set explicitly to Devuan values. live-build defaults to Debian.
  - BIOS and UEFI both boot through GRUB (`--bootloaders "grub-pc grub-efi"`), so there's one boot menu config.
  - live-build's package cache lives outside the per-build work directory, so rebuilds don't re-download everything.
  - Third-party repositories (DEC-026) are added to the build chroot from the same pinned keys and `.sources` files that `tekne-apt-sources` ships. The build fails if a key doesn't match its recorded checksum.
- **Build host:** a privileged Devuan Excalibur container (Podman or Docker) defined in `container/`, with the base image pinned by digest (DEC-031). The host OS doesn't matter. It only needs the container engine and root.
- **In-repo packages:** `packages/*` are built with `debhelper` inside the same container, then placed in `live-build/config/packages.chroot/` before `lb build`.

### 3.3 Tekne packages
| Package | Contents |
|---|---|
| `tekne-desktop` | Metapackage that depends on the full desktop stack ([docs/desktop-stack.md](docs/desktop-stack.md)). Installed during the build by a chroot hook, after `tekne-apt-sources` has configured the third-party repositories (DEC-026). |
| `tekne-config` | System-wide defaults in `/usr/share/tekne/` (used only when the user has no config of their own): the `tekne-session` X session, herbstluftwm autostart and keybindings, polybar and picom configs, startx on tty1, the default browser, browser policies, firewall ruleset, NetworkManager MAC randomisation. Helper scripts: `tekne-run-once`, `tekne-keys`, `tekne-powermenu`, `tekne-screenshot`, `tekne-get-melia` (DEC-029), `tekne-swap-resize` (DEC-017), and from 0.3 `tekne-nmtui`. From 0.3 also Nerd Fonts' symbols fonts (DEC-043) and elogind sleep hooks (DEC-025, DEC-044). |
| `tekne-apt-sources` | Third-party `.sources` entries, their pinned signing keys, and `/etc/apt/preferences.d/` pins (DEC-026); also Devuan's `excalibur-backports`, pinned to the kernel packages (DEC-036), and from 0.2 Tekne's own repository, pinned to `tekne-*` (DEC-040). |
| `tekne-branding` | `os-release` via `dpkg-divert` (owned by `base-files`; `/etc/issue` is a conffile and can't be diverted, see DEC-035), wallpaper, GRUB theme, logo, rendered from `branding/` (DEC-034). |
| `tekne-nvidia-repo` | From 0.3, opt-in: NVIDIA's APT repository, its checksum-pinned key and a pin limited to the display driver (DEC-041, DEC-026). In Tekne's repository, not the ISO. |
| `tekne-nvidia` | From 0.3, opt-in: NVIDIA's driver from that repository, plus runtime power management for the GPU's audio function, modprobe options and `tekne-prime-run` (DEC-041). In Tekne's repository, not the ISO. |
| `tekne-neovim` | From 0.4: neovim from upstream's release tarball, pinned by SHA-256, in `/usr/lib/tekne-neovim/`, with its alternatives and diversions of Debian's `neovim` paths (DEC-050). Tekne's only `amd64` package. In the ISO, through `tekne-desktop`, and in Tekne's repository. |
| `tekne-installer` | The gum TUI installer ([docs/installer.md](docs/installer.md)) and the QEMU-only `tekne-autoinstall` init script. Installed in the live image only, purged from the target. |

Rule: **no loose overlay files for anything a user might need updated.** The
`includes.chroot/` overlay is reserved for live-session-only tweaks.

In 0.1 there's no hosted repository (DEC-006), so installed systems get Devuan updates
through APT but get Tekne package updates only by manually installing newer `.deb`s.
From 0.2, Tekne's packages are also published in a signed APT repository (DEC-040,
§8), and `apt upgrade` covers both.

### 3.4 Desktop stack
herbstluftwm on Xorg, started with `startx` from a tty1 login (DEC-014). The full
component list, keybindings, and session startup order are in
[docs/desktop-stack.md](docs/desktop-stack.md).

### 3.5 Installer
A gum-based TUI that copies the live filesystem to disk. It supports guided
whole-disk installs, with optional LUKS2 encryption, on BIOS and UEFI. It creates
a RAM-sized swapfile and configures resume, so hibernation works out of the box
(DEC-017). Design: [docs/installer.md](docs/installer.md).

### 3.6 Security and privacy defaults
Recorded as DEC-022 (accounts) and DEC-023 (everything else).

- Installer offers LUKS2 full-disk encryption (the root filesystem and swapfile are encrypted; `/boot` isn't).
- nftables firewall enabled: inbound traffic denied except established/related and local container/VM bridges, forwarding only for those bridges and deliberately published ports, all outbound allowed (DEC-023).
- `sudo` for the installer-created user; the root account is locked.
- No `popularity-contest`. Firefox ESR policies turn off telemetry, studies, and sponsored content. Brave Origin's remaining telemetry, if any, is switched off with managed policies.
- NetworkManager uses randomised MAC addresses when scanning Wi-Fi.
- No services listen on the network by default. There's no SSH server.

### 3.7 Branding
- Name "Tekne". `/usr/lib/os-release` diverted to a Tekne version that keeps `ID_LIKE=devuan debian`.
- GRUB theme on both the live ISO and installed systems. Default wallpaper. Text boot (no Plymouth in v1), styled: Tokyo Night console colours and a centred banner above the LUKS prompt (DEC-037).
- Tokyo Night colours throughout, with placeholder artwork (a geometric T) until real art exists; GTK uses dark Adwaita with Papirus icons (DEC-034).
- Devuan and Debian logos and trademarks removed from user-visible branding. Attribution to Devuan kept in `os-release`, the docs, and `/usr/share/doc`.

## 4. The "no systemd" rule

An image **passes** only if all of these hold:
1. PID 1 is sysvinit's `init`, and `/run/systemd/system` doesn't exist.
2. None of these packages are installed: `systemd`, `systemd-sysv`, `systemd-timesyncd`, `systemd-resolved`, `systemd-boot`, `libpam-systemd`.
3. Every installed package whose name contains `systemd` is on an explicit allowlist in `tests/systemd-allowlist.txt`. It's empty: Phase 0 allowed `libsystemd0`, which the desktop image no longer has (DEC-010). Each entry needs a comment explaining why. The base package list must include `opensysusers` so that nothing pulls in `systemd-standalone-sysusers`.

Rules 2 and 3 are checked by `scripts/check-no-systemd.sh` against every build's
package manifest. Rule 1 is checked at runtime by the QEMU smoke test. A failure
fails the build.

## 5. Build, test and release

### 5.1 Build
```
sudo scripts/build.sh       # builds container → builds packages/ → lb config/build → no-systemd check
```
The version comes from the `VERSION` file. A clean checkout of tag `v<VERSION>` builds as `<VERSION>`; anything else builds as `<VERSION>-dev<commit count>.<short commit>` (§5.4).
Output goes to `out/` (git-ignored):
- `tekne-<version>-amd64.iso` and `.sha256`
- `tekne-<version>-amd64.packages`: the package manifest
- `build-info.txt`: git SHA, dirty flag, build date, base image digest, build image ID, live-build version, ISO size and checksum, package count, the NVIDIA module check (DEC-041), and each Tekne `.deb`'s SHA-256 (DEC-040)
- `build.log`: the full live-build log
- `packages/`: Tekne's `.deb`s
- `test-repo/`: a test copy of Tekne's APT repository, signed with a throwaway key made for this build, for `tests/smoke/repo.py` (DEC-040)
- `cache/`: live-build's downloaded-package cache, reused between builds (root-owned)

### 5.2 Test
- `scripts/test-in-qemu.sh`: boots the ISO under SeaBIOS or OVMF in a QEMU window, for hands-on testing.
- `tests/smoke/` automated tests, driven over the serial console. The live ISO's GRUB menu has a "serial console" entry (hotkey `s`) that sends kernel output to `ttyS0` and starts a serial login prompt. Tests press `s` at the menu; the default entry is unaffected.
  - `tests/smoke/live-boot.py`: the live image boots on BIOS and UEFI, a login prompt appears, and the no-systemd runtime check passes.
  - `tests/smoke/repo.py`: in the live image, apt accepts the build's test repository only with its key, refuses a tampered `.deb`, and the shipped pin keeps everything but `tekne-*` at -1 (DEC-040).
  - `tests/smoke/upgrade.py`: installs the previous release from its published ISO (pinned in `tests/smoke/previous-release`), upgrades it to the current build with `apt upgrade` from the build's test repository, reboots and re-runs `install.py`'s checks, hibernate/resume included (DEC-040). It can also start from a kept `install.py` case.
  - `tests/smoke/nvidia.py`: installs the ISO (UEFI and LUKS), installs `tekne-nvidia-repo` and `tekne-nvidia` from the build's test repository and NVIDIA's, checks the driver and DKMS module and that no systemd package came with them, reruns `install.py`'s checks, then purges both the documented way and checks again (DEC-041).
  - `tests/smoke/install.py`: install matrix, {BIOS, UEFI} × {plain, LUKS} = 4 unattended installs (answers file via QEMU fw_cfg, [docs/installer.md](docs/installer.md) §6). Each installed system must boot to a login prompt and pass `tests/smoke/installed-checks.sh`. `tests/smoke/qemu_serial.py` holds the shared QEMU and serial-console code.
- `tests/key-rotation.sh`: the signing-subkey rotation in `docs/building.md`, with throwaway keys and APT, in the build container on every build (DEC-040).
- Manual QA checklist in `docs/testing.md`, for things that are hard to automate on real hardware: Wi-Fi, audio, suspend/resume, hibernate/resume, backlight, external monitors.

### 5.3 Reproducibility
v1 promises a **repeatable** build. The same git SHA and the same container digest
produce an ISO with the same package set, apart from newer versions from Devuan
mirrors. The package manifest records exactly what went in. Bit-for-bit
reproducibility is a possible later goal.

### 5.4 Versioning and release
- Versions follow `<major>.<minor>`, with the Devuan base in the release notes, for example "Tekne 0.1 (Excalibur)".
- Git tags `v0.1` etc. Release artifacts are the ISO, its checksum, the manifest, and build-info.
- `VERSION` holds the next release (`0.1`, `0.1-rc1`, ...). A clean checkout of tag `v<VERSION>` builds as that version. Anything else builds as `<VERSION>-dev<commit count>.<short commit>`. Tekne's `.deb`s get the Debian form of the same version, which always increases (DEC-032). After tagging a release, bump `VERSION` to the next one: after a release candidate, the next candidate, because `0.1~dev…` sorts below `0.1~rc2` (DEC-032).
- Releases are published on GitHub Releases (DEC-020). Each asset must be under 2 GiB, so the ISO size is tracked in build-info from Phase 2 on.
- `CHANGELOG.md` is maintained from Phase 1 onward.

### 5.5 Licensing
- Everything in the repo except `branding/`: GPL-3.0-or-later (DEC-019), full text in `LICENSE`.
- Branding assets in `branding/`: CC-BY-SA-4.0 (DEC-019, DEC-034), full text in `branding/LICENSE`.

## 6. Repository layout

```
tekne/
├── README.md
├── AGENTS.md                      # instructions for coding agents
├── CLAUDE.md                      # imports AGENTS.md for Claude Code
├── VERSION                        # base version, e.g. 0.1
├── LICENSE                        # GPL-3.0-or-later
├── SPEC.md
├── DECISIONS.md
├── CHANGELOG.md
├── container/
│   └── Containerfile              # pinned Devuan Excalibur build env
├── live-build/
│   ├── auto/{config,build,clean}
│   └── config/
│       ├── apt/apt.conf           # build only: keeps the build away from Tekne's own repository (DEC-040)
│       ├── package-lists/
│       │   ├── base.list.chroot
│       │   ├── live.list.chroot   # live-only: live-boot, live-config, tekne-installer
│       ├── packages.chroot/       # generated: tekne-*.deb (git-ignored)
│       ├── bootloaders/grub-pc/   # GRUB menu for BIOS and UEFI, incl. the serial test entry
│       ├── includes.chroot/       # live-session-only overlays
│       └── hooks/{normal,live}/
├── packages/
│   ├── tekne-desktop/debian/
│   ├── tekne-config/{debian/,files/}
│   ├── tekne-branding/{debian/,files/}
│   ├── tekne-apt-sources/{debian/,keys/,sources/,preferences/}
│   └── tekne-installer/{debian/,files/}
├── branding/                      # source SVGs (CC-BY-SA-4.0) → rendered into tekne-branding
├── scripts/
│   ├── build.sh                   # host side: container build + run (needs root)
│   ├── build-in-container.sh      # container side: live-build, checks, outputs
│   ├── build-packages.sh
│   ├── build-repo.sh              # Tekne's signed APT repository from .debs (DEC-040)
│   ├── check-no-systemd.sh
│   ├── ci-publish-repo.sh         # CI: publish the repository from published releases (DEC-040)
│   ├── ci-release.sh              # CI: draft GitHub release from a tested tag (DEC-039)
│   └── test-in-qemu.sh
├── tests/
│   ├── key-rotation.sh            # the signing-subkey rotation, with throwaway keys (DEC-040)
│   ├── systemd-allowlist.txt
│   └── smoke/                     # serial-console tests: live-boot.py, repo.py, install.py,
│                                  # upgrade.py, nvidia.py, installed-checks.sh, qemu_serial.py
└── docs/
    ├── building.md
    ├── customizing.md
    ├── desktop-stack.md
    ├── installer.md
    └── testing.md
```

## 7. Phases and acceptance criteria

Each phase is one or more small commits and ends only when every one of its criteria passes.

**Phase 0: Feasibility spike**. ✔ Complete (2026-09-28). See DEC-003, DEC-010 and DEC-021.
- A throwaway live-build config for Excalibur produces a console-only hybrid ISO.
- ✅ The ISO boots to a login prompt in QEMU on SeaBIOS and OVMF.
- ✅ The manifest is inspected, the allowlist in §4 is drafted, and no forbidden packages are present.
- ✅ Findings are recorded in DECISIONS.md: whether live-build is confirmed or replaced (DEC-003), which `gum` path applies (DEC-021), and which `lb config` flags were needed.

**Phase 1: Build system**. ✔ Complete (2026-09-28). A clean clone of `1b35a66` built in about 7 minutes, and both boot tests passed. See DEC-031.
- Scaffold the layout in §6: the container, `build.sh`, `check-no-systemd.sh`, and the manifest and build-info outputs.
- ✅ `scripts/build.sh` on a clean checkout produces an ISO without manual steps.
- ✅ An automated live boot test (BIOS and UEFI) plus the systemd runtime check pass.

**Phase 2: Desktop stack**. ✔ Complete (2026-09-29). Smoke tests pass on BIOS and UEFI, and the maintainer checked the launcher, audio, network and browser by hand in QEMU. The real-laptop checks passed on the development laptop after the `v0.1-rc1` install (2026-09-29), apart from a missing battery indicator, fixed for rc2.
- `tekne-desktop` and `tekne-config` packages. The live session autologs in and starts herbstluftwm.
- ✅ The live session reaches herbstluftwm with the bar, launcher, notifications, the bar's network module (DEC-011), and working audio. `tests/smoke/live-boot.py` checks that every session process is running. Launcher, audio and network are checked by hand in QEMU and on at least one real laptop.
- ✅ Every added package passes the no-systemd check, including those from third-party repositories. Any substitutions are documented in docs/desktop-stack.md.
- ✅ Third-party repositories are restricted by their pins: `apt-cache policy` shows no Devuan package replaced by a Brave or XLibre package.
- ✅ Brave Origin is the default browser.
- ✅ The DEC-023 security defaults are in place: `tests/smoke/live-boot.py` checks that Tekne's firewall is loaded and that nothing listens beyond loopback; the browser and NetworkManager policy files are installed.
- ✅ `tekne-get-melia` installs Melia, and it refuses a download whose signature or checksum is wrong.

**Phase 3: Installer**. ✔ Complete (2026-09-29). All four unattended installs pass with hibernate/resume in QEMU, and the maintainer completed an interactive install and the keyring test in QEMU. On real hardware (2026-09-29): the maintainer installed `v0.1-rc1` interactively with LUKS on the development laptop, and it passed the manual checklist, the Phase 2 laptop checks and hibernate/resume. Hibernate/resume without LUKS is checked in QEMU only: the only laptop is encrypted.
- `tekne-installer` (using Excalibur's `gum` package, DEC-021).
- ✅ All four unattended install-matrix runs pass (§5.2).
- ✅ An interactive install in QEMU (`scripts/test-in-qemu.sh --disk`) completes and the installed system boots to the desktop.
- ✅ An interactive install on real hardware, with LUKS, boots and passes the manual checklist. This includes the Phase 2 desktop checks deferred from QEMU: Wi-Fi, audio, brightness keys, suspend and the lock screen.
- ✅ Hibernate and resume work in QEMU for all four install cases: `tests/smoke/install.py` hibernates each installed system and checks that the same session resumes. On real hardware too, with and without LUKS (DEC-017).
- ✅ On an installed system, Brave Origin saves and recalls a password through gnome-keyring without an extra unlock prompt (DEC-030). Moved from Phase 2: the live session autologins, so PAM has no password to unlock the keyring with.

**Release candidate gate (`v0.1-rc1`): before installing on the development laptop**. ✔ Passed (2026-09-29). `v0.1-rc1` (`c77c411`) built clean; the upgrade test moved an installed system from `0.1~dev20` to `0.1~rc1`; live-boot and all four install cases pass. The maintainer pushed the repository, backed up the laptop, disabled Secure Boot, and passed the live-USB hardware check, including the hybrid NVIDIA GPU with `nouveau` loaded (so Tekne doesn't blacklist it). Tekne `0.1-rc1` is installed on the development laptop, and Phases 4–6 continue there.
- The only laptop is also the development machine, and the installer erases the whole disk. So these must pass before Tekne is installed there. Phases 4–6 then continue on the installed system.
- ✅ Package versions increase with every build (DEC-032), and `tests/smoke/upgrade.py` upgrades an installed system from one build's packages to the next and re-runs the installed-system checks. That's how changes reach the laptop while dogfooding (DEC-006).
- ✅ One documented command installs everything needed to build and test Tekne on Tekne (DEC-033).
- ✅ `v0.1-rc1` is tagged and built from a clean tree, and its ISO passes `live-boot.py` and `install.py`.
- ✅ (maintainer) The repository is pushed and the laptop is backed up.
- ✅ (maintainer) A live-USB hardware check on the laptop passes: Wi-Fi, the AMD GPU on the internal display and an external monitor, audio, brightness keys, suspend/resume, and the hybrid NVIDIA GPU with `nouveau` loaded (boots, suspends, battery drain). If `nouveau` misbehaves, decide whether Tekne blacklists it.
- ✅ (maintainer) Secure Boot is disabled in the laptop's firmware (DEC-016).

**Phase 4: Branding**. ✔ Complete (2026-09-30). `tekne-branding`, the Tokyo Night theme and placeholder art (DEC-034). The build checks that os-release survives reinstalling `base-files`; the live ISO's GRUB menu shows only Tekne's theme and entries; `live-boot.py` and all four `install.py` cases pass on `0.1-rc2-dev34`. The console login greeting keeps Devuan's text (DEC-035).
- `tekne-branding`, the GRUB theme, wallpaper, and os-release diversion.
- ✅ `os-release` still shows Tekne after `apt install --reinstall base-files`.
- ✅ No Devuan or Debian logos appear on the boot menu, GRUB, or desktop.

**Phase 5: CI and QA**. ✔ Complete (2026-10-01). `.github/workflows/build.yml` (DEC-038, Decided): the first run on `master` ([36802153183](https://github.com/GraeWolf/tekne/actions/runs/36802153183), `b6b69e3`) built the ISO, passed `live-boot.py` and all four `install.py` cases, and kept the ISO as the `tekne-iso` artifact, in 38 minutes.
- A CI pipeline builds on push and runs the automated tests. `docs/testing.md` has the manual checklist.
- ✅ A green CI run on `master` (the default branch) produces downloadable ISO artifacts.

**Phase 6: Docs and first release**. ✔ Complete (2026-10-01). `docs/building.md`, `docs/customizing.md`, the README and the CHANGELOG are written. [Tekne 0.1](https://github.com/GraeWolf/tekne/releases/tag/v0.1) is released with its ISO, checksum, manifest and build-info, created by CI from a green build of the `v0.1` tag (`f302523`, DEC-039) after the [`v0.1-rc2` pre-release](https://github.com/GraeWolf/tekne/releases/tag/v0.1-rc2) passed a live-USB check on the development laptop.
- `docs/building.md`, `docs/customizing.md`, README, and CHANGELOG.
- ✅ The `v0.1` tag is released with its ISO, checksum, manifest, and build-info.

## 8. Tekne 0.2

> **Status:** ✔ Complete (2026-10-03). Agreed by the maintainer on 2026-10-01 and recorded as
> DEC-040, which amends DEC-006. [Tekne 0.2](https://github.com/GraeWolf/tekne/releases/tag/v0.2)
> is released, and installed systems update Tekne's packages with apt.

### 8.1 Theme: updates through APT

0.1's largest gap is updates. Devuan's packages update with `apt upgrade`, but
Tekne's own `tekne-*` packages reach an installed system only when someone builds
them from this repository and installs the `.deb`s by hand (DEC-006, §3.3). That
works for the maintainer and nobody else, and a fix to a firewall rule or a kernel
pin waits until each user rebuilds. DEC-006 said to revisit this after v0.1.

0.2 makes an installed Tekne updatable with apt alone: Tekne's packages are
published in a signed APT repository, held to the same rules as any outside
repository (DEC-026), and CI tests the upgrade from the last release on every build.
0.2 does little else, so that the new update path gets the release's full attention.

### 8.2 Goals
1. **A signed Tekne APT repository.** Installed systems get `tekne-*` updates with `apt update && apt upgrade`. The repository is held to DEC-026's rules like any third-party repository: its key is pinned by checksum in `tekne-apt-sources`, its `.sources` entry uses `Signed-By` with that key alone, and an APT pin limits it to `tekne-*` packages.
2. **Publishing behind the existing human gate.** The repository changes only when a person publishes a GitHub release (DEC-039), and it's built from that release's tested `.deb`s. Neither a push nor a tag reaches users' APT on its own.
3. **Tested upgrades.** On every build, CI installs the previous release from its published ISO and upgrades it to the current build through apt. This closes the `upgrade.py` gap in DEC-038's "Not covered".
4. **A defined path from 0.1.** A 0.1 system joins the repository with one documented step. After that, plain apt upgrades are enough.

### 8.3 Not in 0.2
§1's non-goals still apply. In particular:
- **Secure Boot (DEC-016).** Its kernel lockdown blocks hibernation (DEC-017), so it needs a design decision of its own, not packaging work. It's a candidate for a later spike.
- **Installer changes:** no manual partitioning, dual-boot or btrfs (DEC-005, DEC-018).
- **Dev builds in the repository.** Only tested pre-releases and releases are published. Dogfooding between candidates still uses `scripts/build.sh --packages-only`.
- **Devuan packages in the repository.** The repository carries Tekne's own packages only, and `tekne-installer` isn't published, since it belongs only in the live image.

### 8.4 Design
A summary; DEC-040 is the full decision.
- **Hosting:** GitHub Pages for this repository, next to the releases (DEC-020). Tekne's published `.deb`s total about 350 KB per release, well inside Pages' limits. Installed systems contact GitHub on `apt update`, as they already do for XLibre's repository. The URL, `https://graewolf.github.io/tekne/apt/`, is written into every installed system.
- **Suites:** `excalibur` carries releases. `excalibur-rc` carries pre-releases as well as releases, so a system that follows it also receives finals. Both have a `main` component and are generated with `apt-ftparchive` in the build container. `tekne-apt-sources` points at `excalibur`. A tester switches to `excalibur-rc` by editing one line of its `.sources` file.
- **Signing key:** a dedicated repository key, not anyone's personal key. Custody: the primary key stays offline with the maintainer. A signing subkey with a one-year expiry is a GitHub Actions secret in a `repo-publish` environment that needs the maintainer's approval to run, and only the publishing job can read it. That's the same split DEC-039 makes for the write token. Rotation ships the new public key in a `tekne-apt-sources` update before the old subkey expires.
- **Publishing:** the `release` job (DEC-039) also attaches the `tekne-*` `.deb`s, minus `tekne-installer`, to the draft release, so they're tested files too. A new `publish-repo` job runs when a person publishes that release (`release: published`). It checks each `.deb` against checksums recorded in the build's `build-info.txt`, regenerates the suites, signs them and deploys Pages.
- **Build isolation:** hook `0500` runs `apt-get update` with `tekne-apt-sources`'s files in place, so the Tekne source would be active inside the build chroot. The build disables it there, so an ISO only ever contains the packages built from its own commit.

### 8.5 Maintainer's answers (2026-10-01)
- **Q1, key custody:** a signing subkey held by CI behind an approval gate, with the primary key offline. Signing locally with the offline key was the alternative.
- **Q2, URL:** the plain `graewolf.github.io` address, not a domain of the maintainer's own.
- **Q3, pre-release suite:** yes, `excalibur-rc`.
- **Q4, anything else in 0.2:** no. Real artwork, a second-machine hardware check, DEC-035's option 3 and a Secure Boot spike all stay out.

### 8.6 Phases and acceptance criteria
Phase numbers continue from §7.

**Phase 7: Repository decisions**. ✔ Complete (2026-10-02). DEC-040 is Decided. The key exists, with its primary half on an offline USB stick. The `repo-publish` environment holds the signing subkey and its passphrase, and Pages deploys from GitHub Actions.
- DEC-040 for the repository (hosting, suites, key custody, publishing). DEC-006 gets a History line pointing to it, and §1, §3.1 and §3.3 change to match. Done 2026-10-01.
- (maintainer) Generate the key. Then create the `repo-publish` environment with the maintainer as required reviewer, store the signing subkey (`TEKNE_REPO_SIGNING_KEY`) and its passphrase (`TEKNE_REPO_SIGNING_PASSPHRASE`) as its secrets, and set Pages to deploy from GitHub Actions. Done 2026-10-02.
- ✅ The maintainer has marked the repository decision Decided, and Q1 to Q4 are answered. Passed 2026-10-01 (DEC-040, §8.5).
- ✅ The repository key exists. Its public half is in `packages/tekne-apt-sources/keys/` with a line in `SHA256SUMS`, and its fingerprint is in DECISIONS.md. The primary private key isn't on any machine or service CI can reach. Passed 2026-10-02: `tekne.gpg`, primary `2401BB77…D11D7B37` (DEC-040). Only the signing subkey goes to CI.

**Phase 8: Building and publishing the repository**. ✔ Complete (2026-10-03). `repo.py`, `live-boot.py` and all four `install.py` cases pass in CI. `v0.2-rc1` was built and tested by CI ([37076283810](https://github.com/GraeWolf/tekne/actions/runs/37076283810)); publishing it ran `publish-repo` ([37079968254](https://github.com/GraeWolf/tekne/actions/runs/37079968254)) after the maintainer's approval. Both suites verify against `keys/tekne.gpg` (signing subkey `82C3…F9F4`); `excalibur-rc` has the four packages at `0.2~rc1` and `excalibur` is empty. From this laptop (0.1), apt with the shipped source and pin offers `0.2~rc1` at 500, and the `.deb` it downloads matches the release's `build-info.txt`. GitHub renamed the `.deb` assets (`~` became `.`), which `ci-publish-repo.sh` handles by reading each package's contents. Publishing the final `v0.2` ([37126935156](https://github.com/GraeWolf/tekne/actions/runs/37126935156)) updated both suites to `0.2`, so the release path is confirmed too. `repo.py` checks the shipped files in the live image; Phase 9's upgrade test checks them on an installed system.
- A script builds a signed repository from a directory of `.deb`s with a given key. `tekne-apt-sources` ships the source, key and pin. The `release` job attaches the `.deb`s, and the `publish-repo` job publishes them.
- ✅ The same script, run locally with a throwaway test key, produces the same layout as CI, so the repository can be tested without the real key.
- ✅ On an installed system, `apt-cache policy` shows the Tekne repository offering only `tekne-*` packages. Everything else from it is at priority -1 (DEC-026 rule 3). The build's global-key check still passes, because the Tekne key is trusted only through `Signed-By`.
- ✅ The build never fetches from the published repository. Every `tekne-*` package in the manifest is the one built from this commit, and `0510-check-apt-origins` fails the build otherwise.
- ✅ apt refuses the repository when its index is signed by another key, or when a `.deb` doesn't match its `Packages` checksum. This is tested in QEMU against a local copy, not the live site.
- ✅ Publishing a pre-release updates `excalibur-rc` only, and publishing a release updates both suites. A push, a tag or an unpublished draft changes nothing, and `publish-repo` is the only job that can read the signing key.
- ✅ `publish-repo` refuses any `.deb` whose checksum differs from the one in that build's `build-info.txt`.

**Phase 9: Upgrade testing in CI**. ✔ Complete (2026-10-02). `tests/smoke/upgrade.py` installs v0.1 from its released ISO (pinned in `tests/smoke/previous-release`) with UEFI and LUKS, runs the one-time step, upgrades with `apt upgrade` from the build's test repository, reboots, and passes every installed-system check, hibernate/resume included. CI's first run with it ([37067604103](https://github.com/GraeWolf/tekne/actions/runs/37067604103), `acbcf50`) was green in 39 minutes, moving all four packages from `0.1` to `0.2~rc1~dev57`.
- `tests/smoke/upgrade.py` can start from a release ISO and upgrade through apt from a repository served to the VM. That repository is built by Phase 8's script with the test key. Only the URL and the key differ from what installed systems use. The pin and the rest of the `.sources` entry are the shipped ones.
- ✅ The previous release's ISO is a pinned input: its checksum is committed in this repository and updated at each release, and CI checks the download against it.
- ✅ On every CI build, a UEFI+LUKS system installed from the previous release's ISO upgrades to the current build with `apt update && apt upgrade`, then passes `installed-checks.sh` and hibernate/resume. Until 0.2 is out, the previous release is 0.1, so this test also runs Goal 4's one-time step.

**Phase 10: Migration, docs, and the 0.2 release**. ✔ Complete (2026-10-03). The docs are written (README, `docs/customizing.md`, `docs/building.md`'s repository, key and rotation sections, CHANGELOG), and `tests/key-rotation.sh` passes on the host and in CI's build container ([37071566366](https://github.com/GraeWolf/tekne/actions/runs/37071566366)). The development laptop, on 0.1, joined `excalibur-rc` with the one-time step and upgraded to `0.2~rc1`; after dogfooding rc1 (no rc2, maintainer's decision), [Tekne 0.2](https://github.com/GraeWolf/tekne/releases/tag/v0.2) was built and tested by CI from its tag ([37124396622](https://github.com/GraeWolf/tekne/actions/runs/37124396622), all four test suites) and published into `excalibur` and `excalibur-rc`. The laptop then reached 0.2 with a plain `apt update && apt upgrade`. An install from the published 0.2 ISO, in QEMU with UEFI and LUKS, fetched the live repository on its first `apt update` and had nothing upgradable.
- README ("Update an installed Tekne"), `docs/customizing.md`, `docs/building.md` (publishing and key rotation), and CHANGELOG with 0.1's one-time step. DEC-039 is updated for the extra assets and the `publish-repo` job.
- ✅ (maintainer) The development laptop, running 0.1, joins `excalibur-rc` with the documented one-time step and installs `0.2-rc1` from it with `apt upgrade`. The next release then arrives with plain `apt update && apt upgrade`: a candidate or 0.2 itself, since `excalibur-rc` carries both. (Until 2026-10-03 this said "the next candidate"; the maintainer chose to dogfood rc1 and release 0.2 directly, without an rc2.)
- ✅ The key-rotation steps work against test keys: a system that trusts the old subkey accepts a `tekne-apt-sources` update carrying the new one, then verifies a repository signed with it.
- ✅ `v0.2` is released through CI (DEC-039), and publishing it updates `excalibur`. On a system freshly installed from the 0.2 ISO, `apt list --upgradable` shows no `tekne-*` packages.

## 9. Tekne 0.3

> **Status:** Agreed by the maintainer on 2026-10-03 (answers in §9.6). The new
> decisions are DEC-041 (NVIDIA), DEC-042 (autologin) and DEC-043 (the symbols
> font). On 2026-10-05, after the Phase 11 spike, the maintainer redesigned DEC-041 and
> added DEC-044 (hardware quirks) and DEC-045 (X's seat backend); answers in §9.6.
> [Tekne 0.3](https://github.com/GraeWolf/tekne/releases/tag/v0.3) was released on 2026-10-24.
> Phases 11–15 are complete; Phase 11's HDMI check moved to 0.4's Phase 18.

### 9.1 Theme: the hybrid-graphics laptop as a daily driver

0.1 made Tekne installable, and 0.2 made it updatable. The development laptop
runs it every day, and it still has gaps:
- Its NVIDIA GPU runs on `nouveau` (release candidate gate, §7).
- It asks for two passwords on every boot: LUKS, then the console login.
- The bar shows text labels.
- `nmtui` opens as a tiled window.
- `~/Documents` and the other user directories don't exist, because nothing runs `xdg-user-dirs-update`. Tekne has no XDG autostart.
- Some everyday tools are missing.

0.3 is about the machine Tekne already runs on:
1. The proprietary NVIDIA driver, working the systemd-free way, with suspend, hibernate and power-down of the idle GPU.
2. One passphrase from power-on to desktop on encrypted installs.
3. Fixes for the daily annoyances, in the packages that ship the defaults.

The NVIDIA driver is the hard part and gets the most attention. The Phase 11 spike
found that Devuan's driver doesn't build for Tekne's kernel. NVIDIA's own works with
XLibre (DEC-027), but brought two resume problems with it that Tekne fixes for all
installs (DEC-044, DEC-045). The rest is small configuration work that QEMU can test.

### 9.2 Goals
1. **NVIDIA proprietary driver, opt-in.**
   - Two opt-in packages, published in Tekne's repository (DEC-041). `tekne-nvidia-repo` adds NVIDIA's Debian 13 repository under DEC-026's rules. `tekne-nvidia` installs NVIDIA's current driver from it and makes it work without systemd:
     - suspend and hibernate through the driver's kernel notifiers, with no hook
     - runtime power management, so the discrete GPU sleeps when idle on battery
     - a PRIME render-offload launcher
   - Resume works reliably on every install, NVIDIA or not: X takes its seat from elogind (DEC-045), and a device-matched quirk brings back ASUS keyboards that deep sleep resets (DEC-044).
   - The internal display stays on the integrated GPU. If the NVIDIA module fails to build or load, the desktop still works.
   - Removing the package goes back to `nouveau`.
2. **Autologin after LUKS.**
   - On encrypted installs, the LUKS passphrase is the only password needed to reach the desktop. tty1 logs the user in automatically and starts the session. The lock screen, `sudo` and other ttys still ask for the password.
   - Plain (unencrypted) installs keep the password login.
   - New installs choose this in the installer. Existing installs, such as the laptop, turn it on with one command.
3. **Desktop polish** (`tekne-config`, `tekne-desktop`):
   - **Bar:** Nerd Font icons in the right-hand modules, the clock in the centre, and all nine tags on the left, coloured as active, occupied or empty.
   - **Floating windows:** `nmtui` and Blueman open as floating, centred windows when launched from the bar.
   - **Shell:** `bat` instead of `cat`, and `fastfetch` when an interactive terminal opens.
   - **Session:** the ssh-agent keeps a key once its passphrase is entered, and XDG user directories exist.
   - **Packages:** `ffmpeg` and `imagemagick` are installed by default.

### 9.3 Not in 0.3
§1's non-goals still apply. Of the candidates from §8.3, §8.5 and 0.2's known limitations:
- **Secure Boot (DEC-016).** It already conflicts with hibernation (DEC-017), and a DKMS-built NVIDIA module is unsigned, so Secure Boot would also need a machine-owner key and module signing. Design that once, after the NVIDIA work exists. Adding it first would mean designing it twice.
- **Manual partitioning and dual-boot (DEC-005).** They multiply the install matrix, and the only real user runs whole-disk LUKS.
- **Real artwork (DEC-034).** This needs an artist, not engineering. DEC-034 already allows same-named files to replace the placeholders, so the art can arrive in any `tekne-branding` update.
- **A second machine.** There wasn't one when 0.3 was planned. `tekne-nvidia` is the first hardware-specific package, and docs/testing.md gets an NVIDIA section, so other hybrid laptops can report results. During the release candidates (2026-10-18), the maintainer started installing Tekne on a desktop whose NVIDIA GPU drives its monitors, where the live desktop doesn't start. 0.3-rc4 adds a console boot entry to install it from, X's `fbdev` fallback and an installer that keeps `nomodeset`, which give it an unaccelerated desktop. Its GPU is later work: 0.4 starts with `tekne-nvidia` there and DEC-041's root-X test, as the maintainer chose on 2026-10-21, rather than debugging `nouveau`'s boot hang on its RTX 4060 Ti (§10).
- **Devuan testing (Freia), and newer alacritty, neovim and fastfetch.** 0.3 uses Excalibur's versions. A newer neovim waits for 0.4 (Q6). See §9.5.
- **The installer offering the NVIDIA driver.** The driver needs DKMS, a compiler and kernel headers, roughly 90 packages. Shipping them would push the ISO past GitHub's 2 GiB asset limit (DEC-020): the last local build is already 1.85 GiB. Fetching them during install would add a network dependency the installer doesn't have. In 0.3 it's a few apt commands after installing (DEC-041), and the installer prints that hint when it sees an NVIDIA GPU.
- **Outputs wired to the NVIDIA GPU (HDMI on the development laptop).** Rootless X can't get modesetting permission from NVIDIA's DDX (DEC-041). Phase 11 runs a root-X test to find the cause, but HDMI doesn't block 0.3 (§9.6, P8).
- **The GPU powering off on AC.** TLP keeps it powered when plugged in. Documented for 0.3 and revisited later (P7).
- **DEC-035 (the Devuan console greeting).** The maintainer kept option 1 (Q4), even though autologin edits the same tty1 getty line.
- **A Bluetooth bar module.** The tray icon is enough (Q5). Blueman's manager window floats and is centred however it's opened.

### 9.4 Proposed design

**NVIDIA (DEC-041, redesigned 2026-10-05).** The Phase 11 spike found (its findings: `git show 94c319e:spike/phase11/README.md`):
- **Devuan's driver doesn't build.** 550.163.01 is Devuan's only driver. The backports build supports kernels up to 6.17, but Tekne runs 7.1 (DEC-036). Debian's 7.0 fixes are only in sid and forky.
- **NVIDIA's own works.** 615.71.09 from NVIDIA's Debian 13 repository uses open kernel modules (Turing and newer), builds for 7.1, and pulls in no systemd package. Its own modprobe settings make the kernel handle suspend and hibernate (`NVreg_UseKernelSuspendNotifiers=1`).
- **It runs with XLibre.** XLibre loads NVIDIA's DDX despite the ABI mismatch. Offload rendering works, and the idle GPU powers off on battery.

`tekne-nvidia-repo` (Architecture all) ships NVIDIA's repository `.sources` entry, its checksum-pinned key, and a pin that admits only the driver's six source packages. Everything else from NVIDIA, CUDA included, gets -1. It follows DEC-026, whose rule 2 now allows an opt-in package to carry a repository, so systems without NVIDIA never contact it.

`tekne-nvidia` (Architecture all) would:
- Depend on `nvidia-driver` and `nvidia-kernel-open-dkms` from that repository, and on `linux-headers-amd64` from backports through DEC-036's existing kernel pin. It doesn't pull in `nvidia-persistenced` (which keeps the GPU initialised) or `nvidia-settings`.
- Ship modprobe options (`NVreg_DynamicPowerManagement=0x02`, `nvidia-drm` `modeset=1`) and a udev rule enabling runtime power management for the GPU's HDMI audio function, which NVIDIA's rules leave out.
- Ship `tekne-prime-run CMD`, which sets the PRIME offload variables. X stays on `amdgpu`, so a missing or broken module costs offload, not the desktop.
- Have no sleep hook.
- Not be in the ISO and not be installed by default.

Every build compiles NVIDIA's open module against the kernel the ISO ships, so a backports kernel that breaks the driver can't reach a release unnoticed. The 7.1.13 → 7.2.6 backports move, under way on 2026-10-05, is the first real case.

**Resume fixes from the spike (all installs).**
- **X's seat backend (DEC-045).** NVIDIA forces a VT switch on every suspend. Under seatd, X sometimes never got its seat back (2 of 4 hibernates froze its input), while with libseat's logind backend 5 of 5 resumes worked. `tekne-startx.sh` exports `LIBSEAT_BACKEND=logind`.
- **ASUS keyboard after deep sleep (DEC-044).** s0i3 reboots the ITE 8910 keyboard's controller (`0b05:19b6`). An elogind hook in `/usr/libexec/system-sleep/` re-probes that device after resume, and does nothing on other machines.
- **TLP's sleep hook (DEC-025).** `tlp` puts it in `/usr/lib/elogind/system-sleep/`, which Devuan's elogind never reads. `tekne-config` runs it from `/usr/libexec/system-sleep/49-tekne-tlp`, a wrapper that does nothing without tlp.

**Autologin (DEC-042).**
- **Where it's set.** `/etc/inittab` isn't a conffile. `sysvinit-core`'s postinst generates it, and the installer already rewrites it (`tekne-install`). For new installs, the installer asks "Log in automatically after unlocking?" when LUKS is chosen. Both new and existing installs use `tekne-autologin on|off` from `tekne-config`, which runs tty1's getty through `tekne-autologin-getty`: only the first login of each boot is automatic (§9.6, T1). It refuses unless `/` is on dm-crypt. Package scripts never edit inittab.
- **Keyring (DEC-030).** With autologin, PAM never sees a password, so the `login` keyring starts locked. The first app that needs a secret (Brave, Melia) asks for the password once per session (Q2). The secrets stay encrypted with the login password, not only by LUKS. Nothing would create that keyring on a new install, since PAM never sees the password, so the installer creates it from the login password, as PAM does at a first password login. Existing installs already have one.
- **Locking.** `xss-lock` already locks before suspend and hibernate, so resuming still needs the password. Autologin affects only a fresh boot, after the LUKS passphrase.
- **No restart loop.** A broken X (for example a bad NVIDIA setup) would otherwise loop: startx fails, getty respawns, autologin starts X again. `tekne-startx.sh` stops using `exec`. If the session ends within 15 seconds, whatever `startx` returns, it leaves a marker for the rest of the boot and stays on a console shell. tty2–6 keep normal logins.

**Desktop polish.**
- **Nerd Font symbols.**
  - Neither Devuan nor Debian packages Nerd Fonts. The packaged alternatives, `fonts-font-awesome` 4.7 and `fonts-material-design-icons-iconfont`, have the bar's icons but not the wider Nerd Fonts set.
  - Tekne vendors the Nerd Fonts "Symbols Only" release (MIT licence), pinned by SHA-256 like live-build's `.deb`, into `tekne-config`, with a fontconfig fallback (Q3, DEC-043). That way JetBrains Mono shows the symbols in polybar and alacritty alike.
- **polybar:**
  - Icons with no text for volume, Wi-Fi (with the SSID kept), Ethernet, battery (an icon that changes with charge level) and the clock.
  - `modules-center = date`, and the window title shortened to fit.
  - `xworkspaces` shows empty tags in `disabled`, occupied tags in `foreground` and the active tag on `primary`. Urgent tags keep `alert`.
- **Floating windows.**
  - The bar starts `nmtui` with `tekne-terminal --class tekne-float`.
  - herbstluftwm rules float and centre `instance=tekne-float`, `class=Blueman-manager` and `class=Pavucontrol`. The bar's right-click on the volume module opens Pavucontrol, so it's included for consistency.
  - Blueman stays in the tray, with no Bluetooth bar module (Q5). The rule applies however its manager window is opened.
- **Shell.**
  - Debian installs `bat` as `batcat`.
  - `tekne-config` ships `/usr/share/tekne/bash/tekne.bashrc`:
    - aliases `cat='batcat --paging=never'` and `bat=batcat`
    - runs `fastfetch` in interactive shells started by `tekne-terminal` (not on ttys, over SSH, or in nested shells)
    - an opt-out file, like `no-startx`
  - `/etc/skel/.bash_aliases` sources it, and Debian's default `.bashrc` already reads that file. Existing users add one line, given in the CHANGELOG, because Tekne never writes into an existing home.
- **fastfetch logo.** fastfetch would show Devuan's logo, because `ID_LIKE=devuan`, and §3.7 removes Devuan logos from user-visible branding. Tekne ships a fastfetch config with a text-art Tekne logo and Tokyo Night colours.
- **ssh-agent.** It's already running: Devuan's Xsession starts it (`use-ssh-agent` in `/etc/X11/Xsession.options`). What's missing is `AddKeysToAgent yes`, shipped as `/etc/ssh/ssh_config.d/tekne.conf`. A passphrase is then asked once per X session.
- **XDG user directories.** `xdg-user-dirs` is installed, but its autostart entry is for desktop environments, and herbstluftwm doesn't run it. `tekne-session` runs `xdg-user-dirs-update` at every login. It's idempotent, so new and existing users both get the directories on their next login.
- **`ffmpeg`, `imagemagick`, `bat` and `fastfetch`.** These are added to `tekne-desktop`'s Depends. All are in Excalibur `main`. The ISO's size increase is measured against DEC-020's limit.

### 9.5 Devuan testing (Freia)

The maintainer asked whether Tekne should move to testing because stable is outdated.
Recommendation: **not for 0.3, and probably never as the base.** Instead, fix specific
packages, and prepare for Freia while it's still testing.

What testing would bring today (Debian trixie compared with forky, which is what Excalibur and Freia track):
- `neovim` 0.10 → 0.12, `alacritty` 0.15 → 0.17, `fastfetch` 2.40 → 2.67.
- Not the NVIDIA driver (550 in both), `polybar` or `herbstluftwm` (the same versions).
- Not the kernel or Mesa either: backports already has kernel 7.1 (forky has 7.2) and Mesa 26.1.6 (the same as forky).

What it would cost:
- **Security.** Debian's security team doesn't support testing. Fixes reach it through unstable, often days or weeks later, and Devuan adds its own lag. That's a poor fit for a daily driver whose firewall and pins are meant to be dependable (DEC-023, DEC-026).
- **Breakage that lands on Tekne.** Transitions break testing for days at a time. Devuan also has to follow every Debian change towards systemd with a fork, so Freia lags and breaks in ways Excalibur doesn't.
- **Releases.** A Tekne release would be a snapshot of a moving target, and CI's "repeatable build" (§5.3) would drift daily. The Brave and XLibre repositories would need Freia suites too.
- **Timing.** Forky is expected to freeze in 2027, and Devuan Freia becomes stable some months after Debian 14. A move made now would have a short life before Freia is stable anyway.

Alternatives, roughly from least to most work:
1. **Backports, per package**, the way DEC-036 does the kernel: pin named packages from `excalibur-backports` when they're there.
2. **Upstream releases for one or two tools**, verified and installed on demand, like `tekne-get-melia` (DEC-029).
3. **A non-blocking CI job that builds and boots Tekne against Freia.** Breakage then shows up early, and moving to Freia when it becomes stable is planned work rather than a surprise. This could become 0.4's theme.

**The packages that matter (Q6): alacritty, neovim and fastfetch.** None of them is in
`excalibur-backports` (checked 2026-10-03), so option 1 doesn't apply. 0.3 keeps
Excalibur's versions: fastfetch 2.40 already does what Goal 3 needs. A newer neovim waits
for 0.4, and how to provide it is decided when 0.4 is planned. The candidates are a
verified upstream tarball and the Freia CI job. Alacritty has no Linux binaries upstream,
so it most likely waits for Freia to become stable. The options:

| | Excalibur | Freia | Upstream binaries | Rebuilding Freia's source for Excalibur |
|---|---|---|---|---|
| fastfetch | 2.40.4 | 2.67.1 | Yes: a `.deb` per release | Easy: C and CMake |
| neovim | 0.10.4 | 0.12.4 | Yes: a Linux x86_64 tarball per release | Moderate: newer libuv, LuaJIT and tree-sitter |
| alacritty | 0.15.1 | 0.17.0 | No Linux binaries | Hard: Debian builds Rust programs from packaged crates, which Excalibur has in older versions |

Checked again for Phase 23 on 2026-12-05: Freia has neovim 0.12.6 and upstream 0.12.7,
and rebuilding Freia's neovim is hard, not moderate. It needs tree-sitter 0.26, a Rust
package whose build needs about 50 crates that Excalibur has in older versions or not at
all, like alacritty. DEC-050 packages upstream's tarball.

### 9.6 Maintainer's answers (2026-10-03)
- **Q1, NVIDIA source:** Devuan's `excalibur-backports`, with DEC-036's pin extended to the driver packages (DEC-041). NVIDIA's own repository was the alternative.
- **Q2, keyring with autologin:** one password prompt per session, at the first app that needs a secret (DEC-042). An empty-password keyring was the alternative.
- **Q3, symbols font:** vendor Nerd Fonts' "Symbols Only" font, pinned by checksum (DEC-043). The packaged Font Awesome and Material Design fonts were the alternative.
- **Q4, DEC-035:** no. The console greeting keeps Devuan's text.
- **Q5, Bluetooth:** the tray icon is enough.
- **Q6, testing:** the packages that feel too old are alacritty, neovim and fastfetch. None of them is in backports. 0.3 keeps Excalibur's versions, and neovim waits for 0.4 (§9.5).
- **Q7, fastfetch and `cat`:** as proposed. fastfetch runs in every new terminal, and `cat` is aliased to `batcat --paging=never`.

**After the Phase 11 spike (2026-10-05):**
- **P1, driver source:** NVIDIA's Debian 13 repository, under DEC-026 (DEC-041). This replaces Q1's backports, whose 550 driver doesn't build on 7.1.
- **P2, enabling it:** an opt-in `tekne-nvidia-repo` package, not `tekne-apt-sources`, so systems without NVIDIA never contact NVIDIA's server. Shipping it enabled everywhere, or disabled with a helper, were the alternatives.
- **P3, sleep hook:** none. 615's kernel notifiers handle suspend and hibernate.
- **P4, ASUS keyboard:** a device-matched hook in `tekne-config`, recorded as DEC-044 "Hardware quirks", and reported upstream to `hid-asus`.
- **P5, X's seat backend:** `LIBSEAT_BACKEND=logind` is the default for all installs (DEC-045).
- **P6, TLP's sleep hook:** `tekne-config` links it into `/usr/libexec/system-sleep/`.
- **P7, GPU power on AC:** accepted and documented for 0.3; revisit later.
- **P8, HDMI:** run the root-X test to find the cause, but HDMI doesn't block 0.3.

**Phase 15 (2026-10-06):**
- **R1, external monitors:** the check on the AMD GPU's ports (USB-C) doesn't block 0.3-rc1. If no monitor has been available by the final release, 0.3 lists external monitors as untested under its known limitations, and Phase 11 stays open into 0.4.
- **R2, checking a published release:** a permanent `tests/smoke/release.py`, run by hand after each publish (docs/building.md, "Release").
- **R3, dogfooding:** at least two days of daily use of 0.3-rc1 on the laptop before 0.3, including suspend and hibernate cycles with NVIDIA's driver and autologin.

**After 0.3-rc1's dogfooding (2026-10-17):** two hard hangs on 2026-10-10 (no persistent kernel log then, so their cause is unknown), and a suspend loop on 2026-10-15 that ran the battery flat and lost the session. Diagnosed with a kernel log (`rsyslog`, laptop-local) and lid-closed tests: the firmware's "AC changed" notifications woke the laptop every ~30 s (DEC-046).
- **S1, AC adapter wakeup:** turned off for all hardware, by a sleep hook in `tekne-config` (DEC-046). A device-matched quirk under DEC-044 was the alternative.
- **S2, critical battery:** install `upower`, whose default action at 2% is hybrid sleep (DEC-017). The maintainer first asked for hibernation, then agreed to the default, which needs no change to UPower's conffile.
- **S3, the battery's wakeup:** tested by hand and ruled out: turning it off doesn't stop the remaining ~20-minute wake, which becomes a known limitation (DEC-046).
- **S4, the 2026-10-10 hangs:** if none recurs by 2026-10-23, 0.3 is released with them listed as under investigation. The laptop keeps its debugging setup (persistent kernel log, SysRq on Fn+F4) until then.

**After 0.3-rc2's first night (2026-10-18):** XLibre aborted while giving up the seat for a suspend, tty1's autologin started a new, unlocked X in the middle of the suspend, and the second time the kernel's switch to its suspend console waited forever for that X, so the laptop stayed awake until its battery died (DEC-042 History). The maintainer turned autologin off on the laptop until it's fixed.
- **T1, autologin once per boot:** only the first tty1 login of a boot is automatic; later ones ask for the password (DEC-042). Logging out now returns to a login prompt.
- **T2, X's error output:** `tekne-startx.sh` keeps `startx`'s output in `~/.local/state/tekne/startx.log`, so an XLibre abort leaves its reason for an upstream report.

**At the S4 cutoff (2026-10-23):** no hard hang since 2026-10-17; the kernel logs hold no stuck tasks, lockups or crashes (`copyq` crashed twice on its own). But they showed that the critical-battery hybrid sleep failed on 2026-10-20 and the session was lost, and tests by hand found why: with NVIDIA's driver, any return from a hibernation without a fresh boot leaves the driver broken until a power-off (DEC-041). After days of uptime, a hibernation also failed for lack of memory to build the image.
- **V1, no hybrid sleep with NVIDIA's driver:** `tekne-nvidia` ships an elogind drop-in with `AllowHybridSleep=no`, so UPower hibernates at critical battery (DEC-041, DEC-017).
- **V2, upstream:** a report of the driver bug for NVIDIA's `open-gpu-kernel-modules` is drafted; the maintainer will post it later.
- **V3, known limitations:** a hibernation can fail for lack of memory after days of uptime, and with NVIDIA's driver that leaves the laptop unable to suspend until a power-off. Investigated in 0.4.
- **V4:** 0.3-rc5 with V1, then 0.3 after its laptop check, with no new waiting period.

**Before the 0.3 tag (2026-10-24):** CI kept failing in the build, on a mirror in `deb.devuan.org`'s round robin whose Debian part lacked a `tzdata` update.
- **W1, the build's mirror:** the build fetches through `pkgmaster.devuan.org`, and the image keeps `deb.devuan.org` (DEC-003). This reverses DEC-036's choice of 2026-10-05.

### 9.7 Phases and acceptance criteria
Phase numbers continue from §8.

**Phase 11: Decisions and the NVIDIA spike**. ✔ Closed (2026-11-06), its HDMI check moved to 0.4's Phase 18. The spike's kit, results and findings were in `spike/phase11/`, removed in Phase 13 and kept in git history (`git show 94c319e:spike/phase11/README.md`). DEC-041 was redesigned and DEC-044 and DEC-045 added on 2026-10-05.
- DEC-041, DEC-042 and DEC-043, with History lines on the Decided entries they amend (DEC-016, DEC-027, DEC-030, DEC-036, DEC-040). Done 2026-10-03. After the spike: DEC-041 redesigned, DEC-044 and DEC-045 added, and History lines on DEC-025, DEC-026, DEC-027, DEC-036 and DEC-040. Done 2026-10-05.
- (maintainer) On the laptop, after a backup, install the NVIDIA driver by hand. Attempt 1 used `excalibur-backports`, whose module didn't build. Attempt 2 used NVIDIA's repository (`spike/phase11/install-nvidia-repo.sh`). The driver is removable with `spike/phase11/rollback.sh`, and tty2 stays available for recovery.
- ✅ The DKMS module builds against Tekne's current backports kernel. Passed 2026-10-03 on 7.1.13 with NVIDIA 615. Recheck on 7.2.6 once backports finishes moving.
- ✅ With XLibre, the desktop stays on the AMD GPU. An offloaded program runs on the NVIDIA GPU: `glxinfo` with the offload variables reports NVIDIA. Passed 2026-10-03, Vulkan too.
- ✅ Suspend/resume and hibernate/resume work with the module loaded. On battery, the GPU's runtime status is `suspended` when idle. Passed 2026-10-03 with the spike's equivalents of DEC-044 and DEC-045 (5 of 5 resumes). On AC the GPU stays on (P7). Without DEC-045, 2 of 4 hibernates froze X's input.
- ✅ External monitors work on the ports wired to the AMD GPU. For ports wired to the NVIDIA GPU (HDMI), a test with X running as root shows whether "Failed to acquire modesetting permission" is a permissions problem, and the result is recorded in DEC-041. HDMI doesn't block 0.3 (P8). On 2026-10-21 it moved to 0.4's Phase 17, on the desktop, whose monitors are all on its NVIDIA GPU. The root-X test ran there on 2026-10-22: it isn't a permissions problem, and XLibre's `modesetting` DDX drove the desktop's outputs (DEC-041). On 2026-11-06 the desktop was dropped, and the laptop's HDMI port moved to Phase 18 (§10).

**Phase 12: Desktop polish**. ✔ Complete (2026-10-05). Built in `22de822`, `1da1281`, `a641c00` and `026a241`. Along the way, Debian's move to kernel 7.2.6 needed three fixes: `linux-base` in DEC-036's pin (`2f660b7`), the installer copying `/boot` in a second pass because of 7.2's cross-filesystem hard links (`b82ad10`), and a checked `pkgmaster.devuan.org` fallback for a lagging mirror (`eab2683`). CI on `master` passed every test at `eab2683` (run 37305665749), including the upgrade from v0.2 and the new per-user checks. On the laptop (packages `0.3~rc1~dev77`, kernel 7.2.6, NVIDIA 615 rebuilt by DKMS), the maintainer confirmed the bar, the terminal, the floating pop-ups, the ssh-agent, and suspend and hibernate with the packaged hooks and no `~/.xserverrc`. With the keyboard hook disabled, 7.2.6 still loses the keyboard, and the `hid-asus` report was sent on 2026-10-05.
- `tekne-config` and `tekne-desktop` changes from §9.2 Goal 3, and the resume fixes from §9.4: DEC-045's `LIBSEAT_BACKEND=logind`, DEC-044's keyboard hook, and the TLP hook link. docs/desktop-stack.md §2 is updated for the seat backend.
- ✅ Every added package exists in Excalibur and passes the no-systemd check, the vendored font is checksum-pinned (DEC-043), and the ISO stays under 2 GiB.
- ✅ In the live session, `live-boot.py` checks that:
  - polybar runs with Tekne's config
  - `fc-match` finds the symbols font
  - `/etc/ssh/ssh_config.d/tekne.conf` sets `AddKeysToAgent`
  - the herbstluftwm rules float and centre `tekne-float`, Blueman's manager and Pavucontrol
  - X logged "Seat opened with backend 'logind'" (DEC-045). Installed systems run no X during the tests, so this is checked in the live session
- ✅ On each installed system, `install.py` checks that:
  - the user's XDG directories exist after the first login
  - an interactive `tekne-terminal` shell has the `cat` alias
  - fastfetch shows the Tekne logo, not Devuan's
  - tty1's `startx` gets `LIBSEAT_BACKEND=logind` (DEC-045), and the existing hibernate/resume checks still pass
  - `/usr/libexec/system-sleep/` has TLP's hook wrapper and the ASUS keyboard hook, which does nothing in QEMU (no such device)
- ✅ (maintainer) In QEMU and on the laptop: the bar shows the icons, the centred clock and all nine tags in three states. `nmtui` and Blueman open floating and centred from the bar, and an SSH key's passphrase is asked once per session.
- ✅ (maintainer) On the laptop, with the spike's `~/.xserverrc` and hooks removed and the packaged ones installed, suspend and hibernate resume with a working internal keyboard. The `hid-asus` report has been filed.

**Phase 13: `tekne-nvidia`**. ✔ Complete (2026-10-05). Built in `bb27cd0`, `f600b9a`, `c70b612`, `2053817` and `94c319e`. `tests/smoke/nvidia.py` found that `apt purge --autoremove` can't remove the driver on Tekne, because GTK 4's Vulkan loader makes APT keep NVIDIA's Vulkan driver, so `tekne-nvidia` ships `tekne-nvidia-remove`. CI on `phase13` passed every test at `94c319e` (run 37381130064), the NVIDIA test included. On the laptop, after `spike/phase11/rollback.sh`, the documented steps (from `out/packages/`, as 0.3 isn't published yet) gave Phase 11's results: the module on 7.2.6, offload on the RTX 3060, the idle GPU powered off on battery, and suspend and hibernate with working keyboards. `spike/phase11/` is removed.
- `tekne-nvidia-repo` and `tekne-nvidia` from §9.4 (DEC-041), published in Tekne's repository with the other four, and documented in `docs/customizing.md` and docs/testing.md. The spike's files are replaced by the packages, and `spike/phase11/` is removed, kept in git history like Phase 0's.
- ✅ `tekne-nvidia-repo`'s key matches its recorded checksum, and the build's global-key check still passes. On an installed system, `apt-cache policy` shows NVIDIA's repository offering only the driver's six source packages; everything else from it, `cuda-*` and `nvidia-driver-pinning-*` included, is at -1.
- ✅ Every build compiles NVIDIA's open DKMS module against the kernel the ISO ships, from a source verified by the repository's signature, and fails if it doesn't build.
- ✅ In QEMU (no NVIDIA GPU), installing both packages on an installed UEFI+LUKS system leaves it booting to the desktop and passing `installed-checks.sh`, hibernate/resume included. Purging them passes the same checks. Installing pulls in no systemd package.
- ✅ (maintainer) On the laptop, with the spike rolled back, the documented install steps give Phase 11's results without any manual step. Purging brings back `nouveau`.

**Phase 14: Autologin after LUKS**. ✔ Complete (2026-10-06). Built in `e48b60a`, `0109f89`, `3609543` and `04dacc1`. CI on `phase14` passed every test at `04dacc1` (run 37464736825), including the autologin checks in the LUKS cases, the broken-X check on uefi-luks, and the upgrade from v0.2 with `tekne-autologin on`. The installer now creates the `login` keyring when autologin is chosen (DEC-030), and a session under 15 seconds counts as a failed X, because `xinit` reports success when the session client fails (DEC-042). On the laptop (packages `0.3~rc1~dev89`, kernel 7.2.6), the maintainer ran `tekne-autologin on` and went from the LUKS passphrase straight to the desktop. That check found `tekne-autologin` in `/usr/sbin`, out of normal users' `PATH`, so it moved to `/usr/bin`.
- The installer question, `tekne-autologin` and the change to `tekne-startx.sh` (DEC-042). docs/installer.md and docs/desktop-stack.md §2 are updated.
- ✅ `install.py`'s LUKS cases enable autologin. After the passphrase, the session starts on tty1 with no login, and the lock screen still asks for the password. The plain cases still need a password login and still unlock the keyring through PAM (DEC-030).
- ✅ `tekne-autologin on` refuses on a system without an encrypted root.
- ✅ With a deliberately broken X configuration, tty1 starts X at most twice and then stays on a console shell. tty2 still offers a normal login.
- ✅ (maintainer) On the laptop (0.2, upgraded through apt), `tekne-autologin on` gives one passphrase from power-on to desktop. Passed 2026-10-06.

**Phase 15: Docs and the 0.3 release**. ✔ Complete (2026-10-24; answers R1–R3, S1–S4, T1–T2, V1–V4 and W1 in §9.6). `v0.3-rc1` was released on 2026-10-06 from `1017870`: CI run 37529245021 passed every test on the tag and made the draft, and the maintainer published it and approved the repository publish (run 37536020498). `excalibur-rc` serves all six packages at `0.3~rc1`, signed by subkey `82C3…`, and `excalibur` still serves 0.2. `tests/smoke/release.py v0.3-rc1` passed: a fresh install from the published ISO has no `tekne-*` updates waiting, and the repository offers all six `.deb`s at `0.3~rc1`. The release notes' one relative link was replaced by a full URL in the draft before publishing, and in the CHANGELOG. `VERSION` is now `0.3-rc2`. Dogfooding found a suspend loop and two hangs (answers S1–S4 in §9.6), so 0.3-rc2 comes first.
- README, `docs/customizing.md` (the shell snippet line for existing users, NVIDIA and autologin), docs/testing.md, and the CHANGELOG.
- ✅ `v0.3-rc1` is released through CI (DEC-039) and published to `excalibur-rc`. The laptop upgrades to it with `apt upgrade` and is dogfooded. Done 2026-10-06.
- For 0.3-rc2: `tekne-config`'s `tekne-no-ac-wake` sleep hook (DEC-046) and `upower` in `tekne-desktop` (DEC-017), with docs/desktop-stack.md, docs/testing.md and the CHANGELOG.
- ✅ On each installed system, `install.py` checks that the hook is installed and does nothing in QEMU (no AC adapter), and that `upower --dump` reports `critical-action: HybridSleep`, which also shows UPower starts through D-Bus without systemd.
- ✅ `v0.3-rc2` is released and published to `excalibur-rc`, and `release.py` passes on it. Released on 2026-10-18 from `20a7cae` (CI run 39080082823; publish run 39084278333); `excalibur-rc` serves all six packages at `0.3~rc2`. On the way, master's CI found a flaky test, fixed in `20a7cae`: init's "INIT: " console message after `tekne-autologin`'s `telinit q` could prefix a result line on the serial console.
- ✅ (maintainer) On the laptop with 0.3-rc2, a night with the lid closed on battery has no 30-second wakes, and the kernel log shows the hook turning off the AC adapter's wakeup. Passed on 0.3-rc3 (same hook), 2026-10-18: 3.6 h with the lid closed on battery gave 7 suspends, all completed, with 215 of 219 minutes in deep sleep and the battery from 99% to 92%. The AC adapter's wakeup, `enabled` after the boot, read `disabled`.
- ✅ No hard hang recurs on the laptop by 2026-10-23 (S4), or one that does is explained by its kernel log.
- For 0.3-rc3: `tekne-autologin-getty` and the matching `tekne-autologin` (T1), and `startx.log` (T2), with DEC-042 and the docs. `v0.3-rc3` was released on 2026-10-18 from `dd9a91a` (CI run 39146876481; publish run 39155572718), and `excalibur-rc` serves all six packages at `0.3~rc3`. `release.py v0.3-rc3` passed. `VERSION` is now `0.3-rc4`.
- ✅ `install.py`'s LUKS cases check that the boot's automatic login was used once and that `startx.log` exists. Its broken-X step checks that logging tty1 out brings a password prompt, not another automatic login.
- For 0.3-rc5: `tekne-nvidia`'s `/etc/elogind/sleep.conf.d/tekne-nvidia.conf` (V1), with DEC-041, DEC-017 and the docs. `v0.3-rc5` was released on 2026-10-24 from `9c02fcd` (CI run 40097588876; publish run 40107000561), and `excalibur-rc` serves all six packages at `0.3~rc5`. `release.py v0.3-rc5` passed. `VERSION` is now `0.3-rc6`. Two earlier CI runs on the branch failed on a Devuan mirror that was mid-sync (a `tzdata` 404, then security indexes of the wrong size), and a third passed the next day.
- ✅ `nvidia.py` checks that with the packages installed, elogind reports no hybrid sleep and UPower's critical action is `Hibernate`, and that purging restores hybrid sleep and `HybridSleep`. Every other installed system reports hybrid sleep available.
- ✅ (maintainer) On the laptop with 0.3-rc5, `loginctl hybrid-sleep` is refused, `upower --dump` shows `critical-action: Hibernate`, and a hibernation from a fresh boot resumes, with suspend working afterwards. Passed 2026-10-24, after `apt upgrade` to 0.3-rc5, which took over the drop-in installed by hand.
- For 0.3 (W1): the build fetches through `pkgmaster.devuan.org` (`live-build/auto/config`), with DEC-003, DEC-036 and docs/building.md.
- ✅ `install.py` checks that every installed and upgraded system's `/etc/apt/sources.list` names `deb.devuan.org` for all three suites, and nothing under `/etc/apt` names `pkgmaster`.
- ✅ (maintainer) On the laptop with 0.3-rc3 and `tekne-autologin on`, logging out of the desktop returns to a password prompt, and a night with the lid closed on battery ends with the session intact. Passed 2026-10-18: the boot's automatic login, then a password prompt after logout; and the same X session survived the 7 suspends of the lid test, with no abort in `startx.log`.
- For 0.3-rc4: the "Tekne live (console, no desktop)" GRUB entry (`nomodeset tekne.console`) and its live-config component `0162-tekne-console`, which keeps tty1 on a console and points to `sudo tekne-install`. live-config's `0140-xinit` is turned off (`nocomponents=xinit`): its endless `startx` loop on tty1 ran after `tekne-startx.sh`, so neither `tekne.console` nor DEC-042's guard could stop a broken X restarting in the live session. The 0.3-rc3 live desktop didn't start on the maintainer's NVIDIA-only desktop, and the other entries gave no way to the installer without it. The installer removes the component; docs/installer.md, docs/desktop-stack.md, docs/testing.md and docs/building.md are updated.
- ✅ `live-boot.py` boots the console entry on BIOS and UEFI, reached and edited through GRUB's menu keys to add the serial console, and checks that `nomodeset` and `tekne.console` are on the command line, live-config's xinit snippet is absent, tty1's autologin shell runs with no X, the login message names `sudo tekne-install`, and the installer is there. `install.py` checks that the component is gone from installed systems.
- ✅ (maintainer) On the desktop, the console entry reaches a tty1 shell, and `sudo tekne-install` installs Tekne to its dedicated disk. Passed 2026-10-21 with the CI ISO from run 39518443186. Its first boot then hung at "Waiting for /dev to be fully populated" in `nouveau` (RTX 4060 Ti, AD106); with `modprobe.blacklist=nouveau` it booted, but X found no screen: Debian's kernel has no `simpledrm`, and Tekne had no `fbdev` driver, so "safe graphics" couldn't reach a desktop on any machine either.
- For 0.3-rc4, answers of 2026-10-21: `xserver-xlibre-video-fbdev` in `tekne-desktop` (DEC-025), and the installer keeps the live session's `nomodeset` in `/etc/default/grub.d/tekne-nomodeset.cfg`, shown in its summary and final message, with docs/installer.md, docs/testing.md and docs/desktop-stack.md. Then (Q4 a): `tekne-config` sets `needs_root_rights=no` in `Xwrapper.config`, because CI found X running as root on `fbdev` (DEC-045). `v0.3-rc4` was released on 2026-10-22 from `4fe201c` (CI run 39704262608; publish run 39710966856), and `excalibur-rc` serves all six packages at `0.3~rc4`. `release.py v0.3-rc4` passed: a fresh install from the published ISO has no `tekne-*` updates waiting. `VERSION` is now `0.3-rc5` (DEC-032).
- ✅ `live-boot.py` boots "safe graphics" on UEFI and passes the desktop checks there, with X on `fbdev`, rootless like every other live boot. `install.py`'s uefi-plain case asks for `NOMODESET=yes`, and the installed system boots with it from `tekne-nomodeset.cfg`; the other cases have neither. Every installed and upgraded system has `needs_root_rights=no`.
- ✅ (maintainer) On the desktop with the rc4 packages, the desktop starts on `fbdev`. Passed 2026-10-21 with the equivalent by hand: `modprobe.blacklist=nouveau` in a file in `/etc/default/grub.d/` and `xserver-xlibre-video-fbdev` installed with apt. Rechecked on 2026-10-22 after the upgrade to rc4 (kernel 7.2.9), which added `needs_root_rights=no`: the desktop still starts on `fbdev`, and X runs as the user, not root.
- ✅ `v0.3` is released and published to `excalibur`. CI's upgrade test from v0.2 passes, and a fresh 0.3 install has no `tekne-*` packages to upgrade. Released on 2026-10-24 from `ef85ec5` (CI run 40131607944, every test passed on the tag; publish run 40138514994). `excalibur` serves all six packages at `0.3`, signed by subkey `82C3…`. `release.py v0.3` passed. `tests/smoke/previous-release` now points at v0.3, so CI's upgrade test starts from it, and `VERSION` is `0.4-rc1` (DEC-032). Before the tag, CI on `master` failed twice on a lagging Devuan mirror: W1 moved the build to `pkgmaster.devuan.org`, and `upgrade.py` upgrades through it too (`ef85ec5`).

## 10. Tekne 0.4

> **Status:** Drafted by Claude Code on 2026-10-21 and agreed by the maintainer the
> same day (answers in §10.5). Replanned on 2026-11-06, when the maintainer dropped
> the desktop and chose a laptop-only 0.4 (answers in §10.6). DEC-047 (hardware
> adaptation) stays Decided.

### 10.1 Theme: the laptop, finished

0.3 made the hybrid-graphics laptop a daily driver, with known limitations: HDMI
doesn't work, the NVIDIA GPU stays on when plugged in, the laptop wakes every 20
minutes or so with the lid closed, and a hibernation can fail after days of uptime.
0.4 works through them, plus a bar on every monitor, a decision on keeping a kernel
log, and a newer neovim.

From 2026-10-17 a second machine was planned in: a desktop whose NVIDIA RTX 4060 Ti
drives its monitors, developed with Cursor (Grok 4.7). It gave 0.3-rc4 its console
boot entry and the `fbdev` fallback, which stay, and on 2026-10-22 it found that X as
root doesn't help NVIDIA's X driver while XLibre's `modesetting` driver does (DEC-041).
On 2026-11-06 the maintainer dropped it: 0.4 is developed and checked on the laptop
alone (AGENTS.md).

### 10.2 Goals
1. **A bar that fits the hardware, on every monitor (DEC-047, U2).** The herbstluftwm
   autostart chooses polybar's modules from what exists: `battery` only with a
   battery, and a backlight module only with a backlight. polybar starts once per
   monitor, so a docked laptop gets a bar on each screen. The laptop's own bar
   gains a brightness module and is otherwise unchanged; CI's QEMU machine shows
   neither module.
2. **The HDMI port (DEC-041).** It's wired to the NVIDIA GPU. `tekne-nvidia` drives
   `nvidia-drm` with XLibre's `modesetting` DDX instead of NVIDIA's, as the desktop's
   trial did. On the laptop X then keeps the GPU open for the whole session, so the
   idle GPU must still power off on battery and offload must still work, or HDMI
   waits and DEC-041 records why. It waits: Phase 18 didn't land (2026-11-14). On
   2026-11-26 a trial found that HDMI works through the laptop's GPU MUX, with the
   NVIDIA GPU driving every screen; Phase 24 built that as an opt-in mode (DEC-048).
3. **The NVIDIA GPU powers off on AC (P7, DEC-041).** TLP keeps it on when plugged in.
   A fix matches the GPU and its audio function by device (DEC-047), without changing
   the AMD audio that shares `snd_hda_intel`. Done in Phase 20 (2026-11-26).
4. **Fewer wakes with the lid closed (DEC-046).** Find what wakes the laptop about
   every 20 minutes ("Wakeup after ACPI Notify sync", no counted wakeup source) and
   stop it, or record why it can't be stopped. Found in Phase 21 (2026-11-27): the
   firmware raises the i8042 keyboard port's interrupt with each 1% battery drop.
5. **Hibernation after days of uptime (V3, DEC-017).** "Error -12 creating image"
   means the kernel couldn't free enough memory for the image. Find why, and make it
   work; with NVIDIA's driver a failed hibernation also stops suspend working until a
   power-off. Not reproduced in Phase 21 (2026-11-30).
6. **A kernel log by default?** Tekne keeps no log on disk, so the 0.3-rc1 hangs
   (§9.6, S1–S4) went unexplained until `rsyslog` was installed by hand. Decide, as a
   new DEC, whether Tekne ships one and which. Decided on 2026-11-27: `rsyslog` keeps
   the kernel's log on installed systems (DEC-049, Phase 22).
7. **A newer neovim (§9.5, Q6).** Excalibur has 0.10.4. Decide, as a new DEC, how to
   provide a newer one: §9.5's candidates are a verified upstream tarball and a
   rebuild of Freia's source; the Freia CI job is out (U4). Decided on 2026-12-05:
   upstream's release tarball, pinned and packaged as `tekne-neovim` (DEC-050,
   Phase 23).
8. **VS Code-family editors and the keyring (DEC-030).** Done on 2026-10-22: Cursor,
   VS Code and VSCodium need `"password-store": "gnome-libsecret"` in their runtime
   arguments, written up in docs/customizing.md and docs/desktop-stack.md.

### 10.3 Not in 0.4
§1's non-goals still apply, Secure Boot (DEC-016) and manual partitioning (DEC-005)
among them. Also:
- **The desktop and its GPU.** `nouveau`'s boot hang on the RTX 4060 Ti isn't
  debugged or reported (U5 is dropped), and NVIDIA-only machines aren't checked on
  hardware. 0.3's console entry, `fbdev` fallback and `nomodeset` handling stay, and
  CI keeps testing them.
- **Separate laptop and desktop images or a machine-type setting** (DEC-047).
- **A CI job against Devuan testing (U4, §9.5),** and a newer alacritty, which waits
  for Freia to become stable.

### 10.4 One development machine
- Branches, numbering and hardware checks follow AGENTS.md. Phase numbers stay as
  reserved on 2026-10-21: 17 was the desktop's and isn't reused, 18 was reserved for
  the laptop, and 19 stays the release phase, listed last. New phases take 20 and up.
- Every maintainer check runs on the laptop, and so do release candidates' checks.

### 10.5 Maintainer's answers (2026-10-21)
- **U1, NVIDIA outputs:** decide after the root-X test, and look for a rootless fix
  first. Running X as root on machines whose outputs are on an NVIDIA GPU, an
  exception to DEC-045, is considered only if no rootless fix is found.
- **U2, monitors:** yes, a bar on every monitor.
- **U3, laptop track:** none in 0.4 (d). Replaced on 2026-11-06 (X6).
- **U4, Freia:** no CI job against Devuan testing in 0.4.
- **U5, `nouveau`:** yes, report the boot hang upstream with a boot log from the
  desktop. Dropped on 2026-11-06 with the desktop.
- **DEC-047:** confirmed as written.

### 10.6 Maintainer's answers (2026-11-06)
- **X1, the desktop's branch:** not merged. Its findings (root X fails the same way;
  `modesetting` drives NVIDIA outputs) are in DEC-041's History. The branch stays on
  GitHub until Phase 18 has taken its package change, then it's deleted. Phase 18
  didn't land, so on 2026-11-14 the maintainer chose to delete it now, with the
  local `laptop/phase17-merge`.
- **X2, HDMI:** yes, as a laptop phase in 0.4 (Phase 18), with `nvidia.py` checking
  that an upgrade of `xserver-xlibre-common` leaves the diverted snippets alone.
- **X3, NVIDIA-only machines:** 0.3's support stays, and the docs stop describing a
  development desktop.
- **X4, DEC-047:** kept, with a History line for the dropped desktop.
- **X5, AGENTS.md:** one machine, topic branches without a machine prefix; `DEC-nnn`
  IDs and phase numbers are still reserved on `master` first.
- **X6, goals:** all seven candidates (§10.2, goals 1–7).

### 10.7 Phases and acceptance criteria
Phase numbers continue from §9.7.

**Phase 16: the bar fits the hardware.** ✔ Complete (2026-12-23). Maintainer's answers
(2026-11-06): the bar gets a brightness module where there's a backlight; the tray
goes on the primary monitor only (polybar allows one); herbstluftwm's
`auto_detect_monitors` is on, so monitors follow `xrandr`; and there's no external
monitor for the laptop, so its multi-monitor check waits for Phase 18's HDMI port.
Phase 18 didn't land, so on 2026-11-14 the maintainer moved that check to the USB-C
port, with a borrowed monitor. On 2026-12-23 they moved it to the HDMI port in Phase
24's NVIDIA mode.
- `tekne-bar` and `tekne-bar-watch` in `tekne-config` (DEC-047): one polybar per
  monitor, with the battery, backlight, Wi-Fi and wired modules only where the
  hardware has them, the tray on the primary monitor, and the bars restarted when
  herbstluftwm's monitor count changes (U2). The autostart turns on
  `auto_detect_monitors`. `bar.log` in `~/.local/state/tekne/` records each bar's
  modules and polybar's messages. docs/desktop-stack.md, docs/customizing.md and
  docs/testing.md.
- ✅ In QEMU (no battery, no backlight, no Wi-Fi), `live-boot.py` checks that one bar
  runs for the one monitor with `pulseaudio eth tray` on the right, that polybar
  logs no errors (its tray's messages about other programs' icons aside), and that
  `tekne-bar-watch` runs. QEMU's display has one usable output, so a RandR monitor
  (`xrandr --setmonitor`) stands in for a second one: it gets its own bar, without
  the tray, and removing it leaves one bar. Not on "safe graphics", whose `fbdev`
  can't resize the screen. `install.py`'s LUKS cases, where
  autologin starts X, check the same on installed systems, and so does `upgrade.py`.
- ✅ (maintainer) The laptop's bar is unchanged apart from the brightness module,
  which follows the brightness keys. `Mod+Shift+r` leaves one bar. Passed
  2026-11-06 with `tekne-config` `0.4~rc1~dev131.gfb0805b`: `bar.log` showed one bar
  on `eDP-1` with `pulseaudio backlight wlan eth battery tray` and no polybar errors;
  the keys and scrolling changed the brightness, and a reload left one bar.
- ✅ (maintainer) With an external monitor, each screen has a bar and the tray stays
  on the laptop's panel; turning it off leaves one. Passed on 2026-12-23 on the HDMI
  port in the NVIDIA mode (DEC-048), with `tekne-config` from `814db84`: two bars at
  login; one on the panel, with the tray, after `xrandr --output HDMI-1 --off`; and
  two again, with a picture on the monitor, after turning it back on. It was planned
  for the USB-C port (DisplayPort, wired to the AMD GPU), but the borrowed monitor's
  USB-C-to-HDMI adapter wasn't detected on either port (2026-11-14: no Type-C
  partner, no connected output). So a monitor on USB-C is still untested.
- Fixed in Phase 24 (found 2026-11-26, in its trial with an HDMI
  monitor): when a monitor was turned on, the panel's bar from login survived
  `tekne-bar`'s `pkill`, leaving two bars on the panel, the old one holding the
  tray. polybar's own `screenchange-reload = true` restarts it on the same RandR
  change, so the two race. A second `tekne-bar` cleared it. Since Phase 24,
  `tekne-bar` kills a bar that outlives its `SIGTERM` by two seconds (§10.11, H2);
  it did so in the check above, leaving one bar.

**Phase 17 (desktop): NVIDIA outputs.** Dropped on 2026-11-06 with the desktop
(§10.6, X1). The root-X test and the `modesetting` trial were done on 2026-10-22 and
are recorded in DEC-041. The number isn't reused.

**Phase 18: the HDMI port.** Didn't land (2026-11-14), decided by the maintainer.
The plan was to ship the desktop branch's `modesetting` snippet and diversions in
`tekne-nvidia`, if the idle GPU still powered off on battery and offload still worked.
Six trials by hand on the laptop (2026-11-10 to 2026-11-14, DEC-041's History) found:
- X still loads NVIDIA's DDX, through its snippets or, with them diverted, through
  autoconfiguration, and X then fails to start. Only with NVIDIA's DDX itself
  diverted does `modesetting` drive the NVIDIA GPU.
- When it does, the idle GPU stays `active` on battery, with or without glamor on
  the NVIDIA GPU, and offload still works.
- HDMI shows no picture in either case: setting a mode fails ("failed to set mode:
  No such file or directory").

`tekne-nvidia` stays as in 0.3, and HDMI stays a known limitation (DEC-041). Nothing
was packaged, and the laptop goes back to 0.3's setup.

On 2026-11-26 the maintainer asked for one more look, prompted by asus-linux.org,
which has no HDMI recipe but documents ASUS's GPU MUX. The laptop has one
(`gpu_mux_mode`, DEC-041's History). With the MUX switched to the NVIDIA GPU, which
then drives the panel too, HDMI works in a trial by hand, with a workaround. That's
Phase 24.

**Phase 20: the NVIDIA GPU powers off on AC.** ✔ Complete (2026-11-26). CI on
`phase20` passed every test at `836dc9b` (run 45826839236). Maintainer's answers
(2026-11-14): `tekne-nvidia`'s postinst generates TLP's configuration, as below; no
new DEC. A by-hand trial passed on 2026-11-14 (DEC-041's History). Lockups when the
laptop was plugged in after a while on battery interrupted the phase until
2026-11-26: they were the system SSD's M.2 slot, not this change, and moving the SSD
to the other slot ended them.
- A fix for P7 (DEC-041), matched by device (DEC-047), in `tekne-nvidia`: its
  postinst runs `tekne-nvidia-tlp`, which lists every PCI function with NVIDIA's
  vendor ID in TLP's `RUNTIME_PM_ENABLE` (`/etc/tlp.d/50-tekne-nvidia.conf`), and its
  postrm removes the file. DEC-041, docs/testing.md and docs/customizing.md.
- ✅ `nvidia.py` still passes, and no installed system without NVIDIA's driver
  changes. It also checks that the VM, with no NVIDIA device, gets no file; that a
  fake sysfs with NVIDIA functions gets them listed and TLP reads them; and that
  `tekne-nvidia-remove` removes the file. Passed 2026-11-26 (run 45826839236).
- ✅ (maintainer) On AC, the idle GPU and its audio function are `suspended`, offload
  wakes the GPU, and the laptop's speakers and headphones still work. Passed
  2026-11-26 with `tekne-nvidia` `0.4~rc1~dev136.g64246c6`: its postinst wrote
  `RUNTIME_PM_ENABLE+="01:00.0 01:00.1"`; on AC both functions were `auto` and
  `suspended` ("Video Memory: Off"), `tekne-prime-run` ran OpenGL and Vulkan on the
  RTX 3060 and the GPU was off again 22 s later, an unplug and replug left it off,
  the AMD audio stayed as TLP sets it, and the speakers and headphones worked.

**Phase 21: sleep on the laptop.** ✔ Complete (2026-11-30).
- The lid-closed wake about every 20 minutes (DEC-046) and the hibernation that fails
  after days of uptime (V3): find the causes and fix them, with DEC-046, DEC-017 and
  docs/testing.md.
- The wakes, found on 2026-11-27: each 1% the battery drops, the firmware raises the
  i8042 keyboard port's interrupt, and that port may wake the system, although the
  laptop's keyboard is USB. Fixed by a DEC-044 quirk, decided by the maintainer:
  `tekne-config`'s `tekne-asus-i8042-wake` sleep hook turns off that port's wakeup
  where the ASUS N-KEY USB keyboard (`0b05:19b6`) is. `installed-checks.sh` checks
  that it does nothing in QEMU and acts on a fake sysfs with that keyboard.
  DEC-044, DEC-046, docs/desktop-stack.md and docs/testing.md.
- The hibernation: not reproduced. None of the six in the kernel log since
  2026-10-25 failed with "Error -12", and after three days of uptime the seventh
  succeeded with about 2 GB to spare (DEC-017's History). The 0.3-rc5 failure was on
  kernel 7.2.9 and NVIDIA 615.71.10; the laptop now runs 7.2.11 and 620.70.06. The one
  on 2026-11-19 left no image, cause unknown, during the weeks the system SSD's old
  M.2 slot was failing (DEC-041's History). Nothing is changed.
- Not in this phase, noted on the way: the laptop's battery drains about 1.7% an hour
  in s2idle with the lid closed, and its Wi-Fi card (`mt7921e`) times out restoring
  after every hibernation (error -110) and comes back by reloading its firmware.
- ✅ The QEMU install cases still hibernate and resume. Passed in CI run 46006936146.
- ✅ (maintainer) A night with the lid closed on battery has no periodic wakes, or
  DEC-046 records why they can't be stopped. Passed 2026-11-27 with `tekne-config`
  `0.4~rc1~dev142.g5f27d3d` (CI run 46006936146 passed at `5f27d3d`): after a reboot,
  the hook turned the i8042 port's wakeup off at the first suspend, a key press on
  the USB keyboard still woke the laptop, and a day with the lid closed on battery
  (08:59 to 20:35, 76% to 56%) had no wake until the lid was opened.
- ✅ (maintainer) After at least three days of uptime, a hibernation succeeds and
  resumes, and suspend works afterwards. Passed 2026-11-30: 3 days and 6 minutes
  after boot, with the usual programs open, the laptop hibernated, resumed into the
  same boot with the session intact, and then suspended and woke from a key press.

**Phase 22: a kernel log.** ✔ Complete (2026-12-05). Maintainer's answers (2026-11-27, §10.9):
rsyslog keeps the kernel's log on installed systems (DEC-049).
- A new DEC (DEC-049): whether Tekne keeps a kernel log on disk, and with what. If it
  does, it's in a `tekne-*` package, rotated, and needs no systemd.
- `tekne-config` depends on `rsyslog` and replaces its configuration and rotation
  through diversions: the kernel's log buffer only, in `/var/log/kern.log`
  (`root:adm` 0640), weekly or past 50 MB, keeping eight. It also depends on
  `anacron`, so the rotation runs on a laptop that sleeps through cron's 06:25
  (L1). The live-only `0163-tekne-live-services` keeps both off in the live session.
  DEC-049, docs/desktop-stack.md, docs/customizing.md, docs/installer.md and
  docs/testing.md.
- ✅ If Tekne ships one, `install.py` checks that installed systems write the kernel
  log to disk; the live session stays as it is. Passed 2026-11-28 (CI run
  46153994234 at `3d329eb`): all four install cases, the upgrade from 0.3 and
  `nvidia.py` passed the kernel-log checks, hibernation included, and
  `live-boot.py` found no rsyslog or kern.log in the live session. The run before
  (46150651630) found kern.log created `root:root` 0644, fixed in `3d329eb`. Passed
  again with `anacron` (L1) on 2026-12-05 (run 47518148135 at `0bb9b47`), the live
  session running neither rsyslog nor anacron.
- ✅ (maintainer) The laptop's hand-installed `rsyslog` is replaced by, or matches,
  what Tekne ships. Passed 2026-12-05 with `tekne-config` 0.4~rc1~dev151: both of
  rsyslog's files diverted to Tekne's, no `/dev/log`, kern.log still `root:adm`
  0640, and lines written to `/dev/kmsg` reached it before and after its rotation.
  anacron's first run (12:53, on AC) rotated kern.log by Tekne's rule, and the old
  `syslog` files stayed as they were.

**Phase 23: a newer neovim.** ✔ Complete (2026-12-06). Maintainer's answers (2026-12-05, §10.10):
upstream's release tarball, packaged as `tekne-neovim` (DEC-050).
- A new DEC (DEC-050): how a newer neovim is provided (§9.5), pinned by checksum like
  every external input.
- `packages/tekne-neovim`: neovim 0.12.7 from `vendor/neovim.pin`, checked by
  `scripts/build-packages.sh`, in `/usr/lib/tekne-neovim/`, with diversions for the four
  paths it shares with Debian's package and its own alternatives. `tekne-desktop`
  depends on it instead of `neovim`. It's Tekne's first `amd64` package, so the release,
  publishing and test scripts stop assuming `_all.deb`, and it's published with the
  others, as optional for releases before 0.4. `.github/workflows/upstream-check.yml`
  checks the pins weekly. DEC-050, docs/desktop-stack.md, docs/customizing.md,
  docs/building.md and docs/installer.md.
- ✅ An installed system's `nvim --version` reports the new version, and
  `upgrade.py` moves an installed 0.3 to it. `installed-checks.sh` also checks the
  diversion, the parsers, the Python provider, `:help`, the man page and the
  alternatives, and that Debian's `neovim` isn't installed; `upgrade.py` checks that
  `tekne-desktop` isn't held back and removes Debian's `neovim` before those checks.
  Passed in CI on 2026-12-06 (run 47684371173 at `79f494a`): all four install cases,
  the upgrade from 0.3 (`tekne-neovim` installed alongside 0.3's `tekne-desktop`
  update, then Debian's `neovim` removed with nothing else) and `nvidia.py`. The ISO
  is 1,983,078,400 bytes, about 150 KB smaller than Phase 22's with Debian's neovim.
- ✅ (maintainer) neovim on the laptop is the new version, with its configuration
  working: a file edited, tree-sitter highlighting in Lua and Markdown,
  `:checkhealth` without errors, and `"+y` reaching the X clipboard, plus a
  configuration of the maintainer's own if one is set up (N11). Passed 2026-12-06
  with `tekne-neovim` and `tekne-desktop` 0.4~rc1~dev155: `apt install` added the one
  and upgraded the other from 0.3 alongside Debian's neovim, which the maintainer
  then removed with `neovim-runtime`. `nvim --version` reports v0.12.7, `/usr/bin/nvim`
  is diverted by `tekne-neovim`, `vi`, `vim`, `view`, `ex` and `vimdiff` resolve to
  it, `editor` stays nano, and the maintainer found the defaults working. No
  configuration of their own is set up yet; one is theirs to write, not a criterion.

**Phase 24: HDMI through the GPU MUX.** ✔ Complete (2026-12-23). CI run 51171848374
passed at `5baf581`, and the laptop check passed on 2026-12-23. Planned on
2026-11-26, and the maintainer accepted every recommendation (§10.8, M1–M6); it
comes after Phases 21–23 (M4). Maintainer's answers for its first trial
(2026-12-06): §10.11, H1–H4. The trial's first step failed on 2026-12-12: on the
7.3 kernels the idle GPU never powers off, an NVIDIA bug fixed in a driver not yet
in its Debian repository (DEC-041). The trial goes on on 7.2.11 (§10.11, G1–G3). The trial
passed on 2026-12-13, and found two bugs that an HDMI monitor causes in hybrid mode
too, which went to Phase 27 first (§10.11, H5–H9), complete on 2026-12-20.
Maintainer's answers for the package (2026-12-21, Q4–Q6): `tekne-gpu-mode hybrid`
needs no NVIDIA driver, removing `tekne-nvidia` sets the MUX back to hybrid, and the
transform ships in `tekne-nvidia` for `tekne-bar-watch` to run (DEC-048).
An opt-in mode in which the NVIDIA GPU drives the panel and the HDMI port
(DEC-048). The trial by hand (DEC-041's History, 2026-11-26) leaves one open question,
which comes first:
- A by-hand trial of how X picks its setup from the MUX at login: `modesetting` on
  the NVIDIA GPU, without NVIDIA's DDX, in the NVIDIA mode, and 0.3's setup unchanged
  in hybrid mode. The 2026-11-26 trial diverted NVIDIA's DDX, which also changes
  hybrid mode, where the idle GPU then never powers off (Phase 18's trial 4).
  Candidates: X's own options (an explicit `Device` for the NVIDIA GPU, or
  `AutoAddGPU`) in a configuration `startx` passes only in the NVIDIA mode.
- `tekne-gpu-mode` and the X setup in `tekne-nvidia`, and the transform workaround
  in `tekne-bar-watch` (DEC-048). DEC-041, docs/customizing.md and docs/testing.md.
  Built on 2026-12-21:
  - `/usr/bin/tekne-gpu-mode [status|nvidia|hybrid]` reads the MUX from
    `asus-armoury` or `asus-nb-wmi`, the mode in use from the GPU the firmware
    booted on, and the mode after a reboot from what it last wrote (in `/run`) or
    the MUX itself. `nvidia` refuses without a MUX, without NVIDIA's driver on the
    GPU, or when an installed kernel lacks NVIDIA's module; `hybrid` refuses only
    without a MUX, so it stays the way back from tty2. Removing `tekne-nvidia`
    while the MUX is set to the NVIDIA mode sets it back to hybrid (its `prerm`).
    It was in `/usr/sbin` until the laptop check on 2026-12-22 found it out of
    normal users' `PATH`, as Phase 14 found `tekne-autologin`.
  - `tekne-nvidia` diverts xinit's `/etc/X11/xinit/xserverrc` to
    `/usr/share/tekne/diverted/` and links its own,
    `/usr/share/tekne/nvidia/xserverrc`, in its place: the trial's `~/.xserverrc`,
    passing `-config tekne-nvidia-mode.conf` only when the NVIDIA GPU is the boot
    GPU with NVIDIA's driver bound. `/etc/X11/tekne-nvidia-mode.conf` is the trial's
    file.
  - `/usr/libexec/tekne/tekne-nvidia-transform` (in `tekne-nvidia`) gives every
    enabled output away from the desktop's top-left corner without a transform yet
    the tenth-of-a-pixel transform, in the NVIDIA mode only. `tekne-bar-watch`
    (`tekne-config`) runs it, when it's installed, at login and before each restart
    of the bars.
  - `tekne-bar` kills with `SIGKILL` any bar that outlives its `SIGTERM` by two
    seconds, and says so in `bar.log` (H2).
- A bug report upstream for the blank output (NVIDIA's `open-gpu-kernel-modules` or
  XLibre, whichever the trial points at), drafted by the agent and posted by the
  maintainer. Drafted on 2026-12-23 for NVIDIA, not posted yet.
- ✅ `nvidia.py` still passes: without a MUX (CI's VM) `tekne-gpu-mode` says so and
  changes nothing, and X's setup is 0.3's. A fake MUX booted in the NVIDIA mode
  checks `status`, switching to hybrid, and refusing the NVIDIA mode without
  NVIDIA's driver; Tekne's `xserverrc` replaces xinit's and, with no NVIDIA boot
  GPU, starts X with the same command; after `tekne-nvidia-remove`, xinit's own is
  back.
- ✅ (maintainer) In the NVIDIA mode: the desktop on the panel, an HDMI monitor
  right of it with its own bar and a picture, `tekne-prime-run` still working, and
  suspend and hibernate resuming with both screens. Passed on 2026-12-23 with
  `tekne-nvidia` from `5baf581` and `tekne-config` from `814db84`, no trial files:
  X ran on `modesetting` alone with `-config tekne-nvidia-mode.conf`, HDMI had the
  transform, and two suspends slept until a key woke them.
- ✅ (maintainer) Back in hybrid mode: everything as in Phase 20, so the idle GPU
  is `suspended` on battery and on AC, and offload works. Passed on 2026-12-23, with
  one known limitation: after the second and third switches back, the GPU, its audio
  and its root port were `suspended` on battery, and offload worked after the second.
  On AC, in an earlier hybrid boot, the GPU woke for 22 seconds when the charger was
  plugged in and was `suspended` again. After the first switch back, and the reboot
  that followed, the GPU stayed on. Four later boots with HDMI plugged in, two of
  them after a switch back, didn't repeat it (DEC-041's known limitations).

**Phase 25: a kernel log that survives a power-off.** ✔ Complete (2026-12-12). Maintainer's
answers (2026-12-12, §10.12): rsyslog syncs kern.log to disk after each batch
(DEC-049).
Found in passing in Phase 24: a search of the laptop's kern.log for the boots'
first lines found none, though rsyslog had written each boot's whole backlog. The
boot of 2026-12-05 ended without a shutdown after its last line of 2026-12-08
23:49, and the lines still in the page cache then were lost, leaving 125 NUL bytes
in kern.log. From those on, GNU `grep` treats the file as binary and prints no
matching line, only "binary file matches" on stderr.
- `tekne-config`'s rsyslog configuration writes kern.log with `sync="on"`, so each
  batch of lines is on the disk before the next. DEC-049, docs/desktop-stack.md,
  and `grep -a` in docs/customizing.md and docs/testing.md.
- ✅ `install.py` (bios-plain): a line written to `/dev/kmsg` is in kern.log after
  the VM is killed a second later and booted again, and kern.log holds no NUL
  bytes. The other install cases, the upgrade from 0.3, `nvidia.py` and
  `live-boot.py` still pass. Passed 2026-12-12 (CI run 48988745423 at `52c8a4b`),
  and again locally with that run's ISO. A control on the disk the local run kept,
  with `sync="on"` taken out and rsyslog restarted, failed the same check: the line
  was lost and kern.log held NUL bytes, as on the laptop.
- ✅ (maintainer) The laptop runs the new `tekne-config`: rsyslog's running
  configuration has the sync, and a line written to `/dev/kmsg` reaches kern.log.
  Passed 2026-12-12 with CI's `tekne-config` 0.4~rc1~dev158: rsyslog restarted
  on the upgrade with `sync="on"`, `rsyslogd -N1` accepted the configuration, a
  line written to `/dev/kmsg` reached kern.log, and kern.log stayed `root:adm`
  0640. Its NUL block of 2026-12-08 stays until the rotation moves it out.

**Phase 26: the built-in keyboard after a VT switch.** ✔ Complete (2026-12-12). Maintainer's
answers (2026-12-12, §10.13): a udev rule and a libinput quirk for the laptop's
keyboard (DEC-044).
Found in Phase 24's trial: after `Ctrl+Alt+F2` and `Ctrl+Alt+F1`, the laptop's
built-in keyboard (ASUS N-KEY, USB `0b05:19b6`) stopped typing in X, in hybrid and
in NVIDIA mode, while it still typed on the console and a USB keyboard kept
working. Its one event node is tagged as a keyboard and a mouse, so X's libinput
driver splits it, and XLibre's libseat backend never re-enables the keyboard half
after a VT switch (DEC-044).
- `tekne-config` ships `/usr/lib/udev/rules.d/61-tekne-asus-nkey.rules`, which sets
  `ID_INPUT_MOUSE=0` on that keyboard's input device and its nodes (libinput
  combines the tags of the event node and its parent), matched by its input IDs,
  and its postinst applies it to a keyboard that's already plugged in. It also
  ships `/usr/share/libinput/50-tekne-asus-nkey.quirks`, which hides the node's
  `EV_REL` axes from libinput, since libinput makes any keyboard with a scroll wheel
  a pointer too (Z2). libinput reads it when X starts. DEC-044,
  docs/desktop-stack.md, docs/testing.md.
- The XLibre bug is reported upstream (Y3):
  [xserver#4582](https://github.com/X11Libre/xserver/issues/4582), 2026-12-12.
  Phase 19's CHANGELOG lists it as a known limitation for other keyboards that X's
  libinput driver splits (Y4).
- ✅ (maintainer) A trial by hand on the laptop (Y1): a "change" on the keyboard's
  node brings back a keyboard that stopped typing; its pointer half sends no
  events; and with the rule in `/run/udev/rules.d`, X doesn't split it and it keeps
  typing after `Ctrl+Alt+F2` and back. On 2026-12-12, the packaged rule (both
  versions, below) left it split: libinput still saw the wheels. With a trial
  quirk in `/etc/libinput/local-overrides.quirks` (Z1) and a reboot, X added it as
  one keyboard, logged no libseat error at the VT switch, and it kept typing. A
  "change" made X re-add the keyboard (16:17:50). Counting the node's events for
  60 s while pressing keys, Fn combinations and the ROG key found no pointer events,
  so hiding its `EV_REL` axes loses nothing.
- ✅ `install.py`: a uinput device with keys, pointer axes and the keyboard's input
  IDs is tagged as a keyboard only, and one with another product ID keeps its mouse
  tag. The other install cases, the upgrade from 0.3, `nvidia.py` and
  `live-boot.py` still pass. CI run 49013062890 at `61c8303` passed (after a rerun:
  the first attempt failed on a race in `live-boot.py`'s process check, fixed
  apart from this phase), but its check read the event node's tags only. On the
  laptop, the rule then tagged the node as a keyboard only, and libinput still
  split it: libinput also reads the parent input device's tags, which still said
  mouse. The rule now applies to the input device too, and the check reads both.
  CI run 49029590054 at `ffe919e` passed with that. The uinput devices now have
  wheels too, and with X running (the autologin cases) the check reads X's log:
  the keyboard with the N-KEY's IDs is added whole, and the other one is split. CI
  run 49040364506 at `d6ade25` passed with the quirk.
- ✅ (maintainer) The laptop runs the new `tekne-config`, without the trial quirk,
  and has rebooted: the keyboard is tagged as a keyboard only, X's log has no
  virtual subdevice for it, and it keeps typing in X after `Ctrl+Alt+F2` and back,
  Fn keys included. Passed on 2026-12-12 with `0.4~rc1~dev166.gd6ade25`, after a
  reboot: the node and its input device say `ID_INPUT_MOUSE=0`, X added the keyboard
  as one KEYBOARD device, logged no libseat error at the VT switch, and the
  maintainer found it working as expected afterwards.

**Phase 27: an HDMI monitor in hybrid mode.** ✔ Complete (2026-12-20).
Maintainer's answers (2026-12-13, H7–H9, with Phase 24's trial): a GRUB quirk for
the laptop's suspend wake (DEC-044) and `nvidia-drm` without its framebuffer console
on hybrid laptops (DEC-041), as a phase of their own before Phase 24. Maintainer's
answers (2026-12-20, Q1–Q3): TLP's file for the GPU lists the bridges above it too,
in this phase.
Found in Phase 24's trial (kernel 7.2.11), and so in 0.3's hybrid mode too:
- With an HDMI monitor plugged in, every suspend woke the laptop at once, whether or
  not the NVIDIA GPU was driving HDMI; without it the laptop stayed asleep. The wake
  is GPIO 16 of the AMD GPIO controller (`AMDI0030:00`): the firmware's handler for
  it sends an event to the NVIDIA GPU's ACPI device, and it fires when HDMI's
  hot-plug state changes. With `gpiolib_acpi.ignore_wake=AMDI0030:00@16` on the
  kernel command line, the laptop stayed asleep, a key, the power button and the lid
  still woke it, and HDMI's hot-plug still worked while awake. Hibernation isn't
  affected.
- With an HDMI monitor plugged in at boot, the idle GPU stayed `active`, even after
  the cable was pulled: `nvidia-drm`'s framebuffer console (on by default since
  driver 570) lit the output and held the GPU. Booted without it, or plugged in
  later, the GPU powered off. A trial by hand on 2026-12-19, a modprobe `install`
  rule loading `nvidia-drm` with `fbdev=0` when the NVIDIA GPU isn't the boot GPU,
  booted with HDMI plugged in: no NVIDIA framebuffer, the GPU `suspended`, offload
  working, and the consoles on tty2 working.
- The first laptop check of the packages (2026-12-20) found the GPU still held
  `active` when the laptop booted on AC with HDMI plugged in, even after the
  charger was pulled. Booted on battery with HDMI, or on AC without it, it powered
  off. On AC, TLP holds every PCI device on, and Phase 20 exempted only the GPU's
  own functions, so the GPU's root port stayed on. With the root port added to
  `RUNTIME_PM_ENABLE` by hand, the laptop booted on AC with HDMI: the GPU and the
  root port `suspended`, and offload working. (Phase 24's laptop check on 2026-12-23
  saw the GPU held on again after two of six boots on battery with HDMI, with the
  root port on `auto`, so the root port may not have been the cause: DEC-041's known
  limitations.)
- `tekne-branding` ships `/etc/default/grub.d/tekne-asus-gpio-wake.cfg`, which adds
  the parameter only when the DMI board is ASUS's `GA503RM`, since GPIO 16 may be a
  real wake source on other AMD machines (DEC-047); its postinst already runs
  `update-grub`. A patch adding the board to the kernel's `gpiolib-acpi-quirks.c`
  is drafted for linux-gpio, and the maintainer sends it (DEC-044's rule).
- `tekne-nvidia`'s modprobe file loads `nvidia-drm` with the `fbdev` value
  `/usr/libexec/tekne/tekne-nvidia-fbdev` prints: 0 when an NVIDIA GPU isn't the
  boot GPU, 1 otherwise, where its framebuffer carries the consoles (the NVIDIA mode
  of Phase 24, or an NVIDIA-only machine).
- `tekne-nvidia-tlp` lists the PCI bridges above the NVIDIA GPU's functions as well
  (the root port, and any switch ports in between), read from sysfs. A bridge only
  suspends once everything behind it has, so this changes nothing while the GPU is
  in use, and nothing on a machine without an NVIDIA GPU. DEC-041, DEC-044,
  docs/desktop-stack.md, docs/customizing.md, docs/testing.md.
- ✅ `install.py`: the GRUB file leaves the VM's command line unchanged and adds the
  parameter for a fake `GA503RM` DMI directory, and the VM's kernel booted without
  it. The other install cases and the upgrade from 0.3 still pass. CI run
  50541827410 at `43991fe` passed, and run 50665248438 at `4aa3814`.
- ✅ `nvidia.py`: the modprobe rule is read, and `tekne-nvidia-fbdev` prints 0 for a
  fake hybrid sysfs, 1 for a fake one with the NVIDIA GPU as the boot GPU, and 1 in
  the VM. TLP's file for a fake sysfs with two NVIDIA functions behind a root port
  lists both functions and the root port, and TLP reads all three. CI run
  50665248438 at `4aa3814` passed.
- ✅ (maintainer) The laptop runs the new packages: in hybrid mode, with an HDMI
  monitor plugged in at boot, on battery and on AC, the idle GPU and its root port
  are `suspended` and `nvidia-drm` has `fbdev=N`; a suspend with HDMI plugged in stays asleep until a key wakes it; the
  lid and the power button wake it; and `/proc/cmdline` has the parameter. Passed on 2026-12-20
  with `tekne-branding` and `tekne-nvidia` from `4aa3814`, no trial files: booted on
  AC with HDMI, the GPU, its audio and its root port `suspended` (Video Memory Off),
  and offload woke the GPU and let it power off again; booted on battery with HDMI
  (`43991fe`'s packages; the root port only matters on AC), the GPU `suspended`.
  Three suspends with HDMI plugged in slept until a key, the power button and the
  lid woke them; GPIO 16 woke none of them.

**Phase 19: docs and the 0.4 release.** In progress (started 2026-12-23): the docs and
the CHANGELOG are drafted under "Unreleased". The release waits for an NVIDIA driver
that powers the idle GPU off on the 7.3 kernels (620.85.02 or later in NVIDIA's
Debian repository), installed on the laptop with Phase 20's check passing again on
7.3 (DEC-041, §10.11, G2).
- README, docs/customizing.md, docs/testing.md and the CHANGELOG.
- ✅ `v0.4` is released through CI (DEC-039) and published, after release candidates
  checked on the laptop.

### 10.8 Maintainer's answers for Phase 24 (2026-11-26)
The agent's questions, each with its recommendation. The maintainer accepted every
recommendation the same day.
- **M1, switching:** `sudo tekne-gpu-mode nvidia|hybrid|status`, followed by a
  reboot the user starts, since the MUX changes only at boot. It refuses without a
  MUX or without NVIDIA's driver. Recommended. (Alternative: a bar menu entry.)
- **M2, the workaround:** `tekne-bar-watch`, which already runs on every monitor
  change, gives each output on the NVIDIA GPU that doesn't start at the desktop's
  top-left corner a tenth-of-a-pixel `xrandr` transform with nearest filtering. It
  runs only in the NVIDIA mode, and goes once upstream fixes the blank output.
  Recommended. Side effect: `xrandr` reports that output one pixel wider.
- **M3, new monitors:** as in hybrid mode, X turns on the monitors connected at
  login, and one plugged in later is turned on with `xrandr` or arandr. No
  automatic placement. Recommended.
- **M4, schedule:** Phase 24 in 0.4, after Phases 21–23 and before the release
  (Phase 19). Recommended. (Alternative: 0.5.)
- **M5, the laptop meanwhile:** back to hybrid mode and 0.3's X setup now, with the
  trial's files removed, until Phase 24 starts. Recommended.
- **M6, the decision:** a new DEC-048 for the mode, rather than changing DEC-041
  (Decided), which gets a History line and points to it. Recommended.

### 10.9 Maintainer's answers for Phase 22 (2026-11-27)
The agent's questions, each with its recommendation, after a look at the
development laptop's hand-installed rsyslog. The maintainer accepted every
recommendation the same day.
- **K1, the logger:** `rsyslog`, a dependency of `tekne-config`. Recommended.
  (Alternative: `busybox-syslogd`.) `inetutils-syslogd` and `syslog-ng-core` fail
  SPEC §4, through `libsystemd0`.
- **K2, what's logged:** the kernel's messages only, in `/var/log/kern.log`, with no
  `/dev/log` socket. Recommended. (Alternative: the whole syslog, Debian's layout.)
- **K3, rotation:** weekly, keeping eight, compressed, and sooner past 50 MB.
  Recommended. (Alternative: rsyslog's weekly, keeping four.)
- **K4, readers:** `root:adm` 0640; the installer doesn't add the user to `adm`.
  Recommended. (Alternative: the installer adds the user to `adm`.)
- **K5, the live session:** rsyslog is in the image but turned off in the live
  session; installed systems get it on. Recommended. (Alternative: on in the live
  session too, logging to RAM.)
- **K6, upgrades from 0.3:** `apt upgrade` installs it, `upgrade.py` checks it, and
  Tekne deletes no logs. Recommended. Corrected the same day: a hand-installed
  rsyslog's other logs don't age out, because logrotate rotates only a log that
  still exists, so they stay until deleted by hand (DEC-049).
- **K7, the checks:** `installed-checks.sh` checks a line written to `/dev/kmsg`,
  the file's mode, the configuration's rotation and the absent `/dev/log`;
  `install.py` checks the log across a hibernation; `live-boot.py` checks the live
  session keeps none. Recommended.
- **K8, hard hangs:** no pstore in 0.4; DEC-049 records that a log on disk can miss
  a hang's last seconds. Recommended.
- **L1, anacron (2026-12-05):** before the laptop check, the agent found that the
  laptop's `cron.daily` hadn't run for eight days: it's asleep or off at 06:25, and
  cron doesn't catch up. `tekne-config` depends on `anacron` too, which runs missed
  daily and weekly jobs at boot and hourly, on AC (Debian's default), and the live
  session keeps it off. Recommended, and accepted the same day.

### 10.10 Maintainer's answers for Phase 23 (2026-12-05)
The agent's questions, each with its recommendation, after checking the versions
(Excalibur 0.10.4-8+deb13u1, nothing in backports, Freia 0.12.6-2, upstream 0.12.7),
upstream's tarball and a rebuild of Freia's source (§9.5). The maintainer accepted
every recommendation the same day.
- **N1, source:** upstream's Linux x86_64 release tarball. Recommended.
  (Alternatives: building upstream's source with its bundled, checksum-pinned
  dependencies; rebuilding Freia's source, which needs about 50 newer Rust crates.)
- **N2, version:** 0.12.7, then upstream's 0.12.x patch releases. 0.13 and later are
  planned bumps checked on the laptop. Recommended.
- **N3, package:** a new `tekne-neovim`, pinned in `vendor/neovim.pin` and checked by
  `build-packages.sh` like DEC-043's font; installed in `/usr/lib/tekne-neovim/` with
  debug symbols stripped; depending on what `dh_shlibdeps` finds, recommending what
  Debian's does, and providing `neovim (= VERSION)`. Recommended.
- **N4, Excalibur's neovim:** no Conflicts, since `apt upgrade` never removes a
  package. `tekne-neovim` diverts `/usr/bin/nvim`, `nvim.1.gz`, `nvim.desktop` and the
  icon to `/usr/share/tekne/diverted/`, as DEC-049 does, and `tekne-desktop` depends on
  it instead of `neovim`. Debian's package stays on upgraded systems until the admin
  removes it. Recommended. (Alternative: Conflicts and `apt full-upgrade`.)
- **N5, alternatives:** `vi`, `vim`, `view`, `ex`, `vimdiff` and `editor` under
  `tekne-neovim`'s own paths, at Debian's priority, 30, so `editor` stays nano.
  Recommended. (Alternative: priority 50, making neovim the default `editor`.)
- **N6, updates:** the agent bumps the pin in one commit through CI; the build never
  looks for new releases; a weekly CI workflow opens an issue when a pinned GitHub
  release (neovim, Nerd Fonts) is behind upstream. Recommended.
- **N7, security fixes:** an upstream release fixing a security issue gets a Tekne
  point release with only that change; others wait for the next release.
  Recommended.
- **N8, the live ISO:** ships `tekne-neovim`, in the live session too. The size change
  is a few MB, against about 164 MB to spare under DEC-020's limit. Recommended.
- **N9, `upgrade.py`:** `tekne-desktop` isn't held back, `tekne-neovim` is installed
  and diverts `/usr/bin/nvim`, and after Debian's `neovim` and `neovim-runtime` are
  removed the installed-system checks pass. Recommended.
- **N10, `installed-checks.sh` and `install.py`:** the version, the parsers, the Python
  provider, `:help`, the man page, the alternatives and no Debian `neovim`, checked on
  every installed and upgraded system; `install.py` adds nothing else. Recommended.
- **N11, "with its configuration working":** the laptop has no `~/.config/nvim`. The
  check is neovim's defaults (a file edited, tree-sitter highlighting in Lua and
  Markdown, `:checkhealth` without errors, `"+y` reaching the X clipboard), plus a
  configuration of the maintainer's own if one is set up. Recommended.

### 10.11 Maintainer's answers for Phase 24 (2026-12-06)
The agent's questions, each with its recommendation, after checking the laptop
(hybrid mode, the idle GPU `suspended` on AC, no trial files or local diversions
left; kernel 7.3.4 installed but not yet booted) and X's log: in hybrid mode X loads
NVIDIA's DDX, which fails and is unloaded, so nothing holds `nvidia-drm` open and
the GPU powers off. The proposed answer to Phase 24's open question: in the NVIDIA
mode only, X gets an extra configuration file (`-config`) holding one `Device` with
`Driver "modesetting"` and no `BusID`. A `Device` that names its driver stops X's
driver autoconfiguration, which is how NVIDIA's DDX got in (the `OutputClass`
snippets and the PCI vendor match), and without a `BusID` it takes the boot GPU.
X still reads `xorg.conf.d`, so nothing is diverted, and hybrid mode never sees the
file. `AutoAddGPU` only concerns secondary GPUs, and a `Device`, `ServerLayout` or
`PrimaryGPU` snippet kept in `xorg.conf.d` would change hybrid mode too. The
maintainer accepted every recommendation the same day.
- **H1, the trial:** by hand, from scripts in the maintainer's `~/mux-trial`, through
  a `~/.xserverrc` that passes the file only when the NVIDIA GPU is the boot GPU with
  NVIDIA's driver bound. (1) Reboot into 7.3.4 and check Phase 20's baseline. (2) The
  trial's files in hybrid mode: nothing changes. (3) The NVIDIA mode, with an HDMI
  monitor: `modesetting` on the NVIDIA GPU without NVIDIA's DDX, HDMI blank right of
  the panel and shown with the transform, offload, suspend and hibernate. (4) Back to
  hybrid with the files kept: the idle GPU `suspended`, offload working. (5) A
  rollback, also runnable from tty2 if X fails, that removes every trial file and
  switches the MUX back. Recommended.
- **H2, Phase 16's bar race:** fixed in Phase 24, whose HDMI check hits it:
  `tekne-bar` kills with `SIGKILL` the bars that outlive its `SIGTERM` and two-second
  wait, and logs it in `bar.log`. Phase 16's USB-C check still waits. Recommended.
  (Alternative: `screenchange-reload` off, with `tekne-bar-watch` also following
  monitor geometry.)
- **H3, the upstream report:** NVIDIA's `open-gpu-kernel-modules`. X's `modesetting`
  asks the kernel to scan out from an offset into one framebuffer, the standard KMS
  call, and the kernel reports success while the output stays blank; an output with
  its own buffer, or at the buffer's corner, shows its picture. Confirmed first in
  step 3 by a test without X, run as root from tty2, which sets a mode on HDMI from
  an offset with the kernel's DRM debug log on, and the same on the AMD panel in
  hybrid mode as a control. If HDMI shows the picture without X, the report goes to
  XLibre instead. Recommended.
- **H4, the package:** `tekne-nvidia` diverts xinit's `/etc/X11/xinit/xserverrc` and
  ships one that adds `-config tekne-nvidia-mode.conf` when the NVIDIA GPU is the
  boot GPU, with `/etc/X11/tekne-nvidia-mode.conf`. Every `startx` gets it, and a
  user's own `~/.xserverrc` still overrides it; without NVIDIA's GPU it starts X as
  the original does. Recommended. (Alternative: a hook in `tekne-config`'s
  `tekne-startx.sh`, covering only tty1's automatic start.)

The trial's step 1 failed on 2026-12-12. On kernel 7.3.4, which the build and
installed systems get from excalibur-backports, the idle GPU stayed `active` on AC
and the driver reported "Runtime D3 status: Not supported"; on 7.2.11 the same day
it was `suspended`, and offload worked. The cause is NVIDIA's: since 7.3, kernel
threads start with an empty root, so the driver's probe thread can't open the GPU's
PCI `config` file in sysfs and silently turns runtime D3 off (NVIDIA's
`open-gpu-kernel-modules` #1507, its bug 7039712; #1535, the laptop's case, was
closed as its duplicate). 620.85.02 (2026-12-02) and later no longer open the
file; NVIDIA's Debian 13 repository stops at 620.70.10. The kernel log of both
boots is otherwise the same, and both modules import the same kernel functions
apart from one renamed allocator. The agent's questions, each with its
recommendation; the maintainer accepted every recommendation the same day.
- **G1, the laptop until the fix:** 7.2.11 becomes GRUB's default boot entry
  (`GRUB_DEFAULT` in `/etc/default/grub`, then `update-grub`), undone once a fixed
  driver is installed. Recommended. (Alternatives: choosing 7.2.11 by hand at each
  boot; #1507's workaround of probing the GPU again after the module loads, which
  needs a lock against parallel runs.)
- **G2, Tekne:** wait for NVIDIA's Debian repository to publish 620.85.02 or later,
  then upgrade the laptop and check Phase 20 again on 7.3. Meanwhile DEC-041 lists
  it as a known limitation, and 0.4 isn't released until then (Phase 19). A comment
  of 2026-12-10 on #1535 reports the GPU never suspending on 7.3.7 and 7.3.8 even
  with 620.85.02, so that check matters. Recommended. (Alternatives: a stopgap
  probe hook in `tekne-nvidia`; holding the build at 7.2, which won't last once
  backports drops it.)
- **G3, Phase 24 meanwhile:** steps 2–5 of the trial run on 7.2.11. Phase 24's
  hybrid-mode check runs on 7.3 as well, once the fixed driver is in. Recommended.

The trial's steps 2–5 ran on 7.2.11 on 2026-12-12 and 2026-12-13, with an HDMI
monitor at 2560×1440, and the laptop ended in hybrid mode with every trial file
removed.
- **Hybrid mode with the trial's files:** X ignored the file and started as in 0.3;
  the idle GPU was `suspended`, and offload worked.
- **The NVIDIA mode:** X used the file: `modesetting` on the NVIDIA GPU with glamor,
  the AMD GPU as a secondary GPU, no NVIDIA DDX, the backlight `nvidia_0`. HDMI was
  placed right of the panel with its own bar, blank until the transform workaround,
  then showing the desktop; the tray stayed on the panel. Offload and hibernation
  worked, and both screens came back.
- **Without X (H3):** a mode set from an offset into a framebuffer twice the mode's
  width showed nothing on the NVIDIA GPU's HDMI and panel, though the kernel's atomic
  check and commit succeeded and its DRM log shows no error; from the buffer's
  corner, or from a buffer of its own, it showed the picture. On the AMD GPU's panel
  all three showed the picture. So the report goes to NVIDIA's
  `open-gpu-kernel-modules`.
- **Suspend with HDMI plugged in** woke the laptop at once, in the NVIDIA mode and in
  hybrid mode, whether or not the NVIDIA GPU was driving HDMI; without HDMI it stayed
  asleep. The wake is GPIO 16 of the AMD GPIO controller: the firmware's handler
  (`\_SB.GPIO._EVT` in an AMD SSDT) sends event 0x81 to the NVIDIA GPU, and the
  count rose when HDMI was plugged in. Hibernation isn't affected.
- **Hybrid mode, HDMI plugged in at boot:** the idle GPU stayed `active` with only X
  holding it, as always, and stayed so after the cable was pulled. `nvidia-drm`'s
  framebuffer console was registered; booted without HDMI it wasn't, and the GPU was
  `suspended`. Plugged in later, the GPU woke for the hot-plug and was `suspended`
  again about 15 seconds later.
- A VT switch stopped the built-in keyboard in X; that's Phase 26's, fixed since.
  Closing the lid with HDMI plugged in doesn't suspend: elogind counts the laptop as
  docked, its default, which Tekne keeps.

The agent's further questions, each with its recommendation. The maintainer accepted
H5 and H6 on 2026-12-12 and H7–H9 on 2026-12-13.
- **H5, a trial of a fix for the wake:** `gpiolib_acpi.ignore_wake=AMDI0030:00@16` on
  the kernel command line through a GRUB file the rollback removes. Passed in the
  NVIDIA mode: suspend with HDMI plugged in stayed asleep, a key, the power button
  and opening the lid woke it, both screens came back, and HDMI's hot-plug still
  worked while awake. Recommended.
- **H6, the firmware's tables:** copied by a root script to the maintainer's
  `~/mux-trial` and read without `iasl`, to find GPIO 16's handler. Never committed.
  Recommended.
- **H7, the wake's fix:** the kernel parameter as a DEC-044 quirk in
  `tekne-branding`, beside its `tekne-console.cfg`, in both modes, added only when
  the DMI board name is `GA503RM`, since GPIO 16 may be a real wake source on other
  AMD machines (DEC-047). A patch adding the machine to the kernel's
  `gpiolib-acpi-quirks.c` is drafted for linux-gpio, and the maintainer sends it.
  Recommended. (Alternative: a known limitation, unplugging HDMI before a suspend.)
- **H8, the GPU kept on:** `tekne-nvidia` loads `nvidia-drm` with `fbdev=0` when the
  NVIDIA GPU isn't the boot GPU, through a modprobe `install` rule reading `boot_vga`;
  in the NVIDIA mode the framebuffer console stays, as it carries the consoles there.
  A trial by hand first. Recommended. (Alternative: a known limitation, unplugging
  HDMI at boot.)
- **H9, where:** H7 and H8 are 0.3's bugs in hybrid mode and need no MUX, so they're
  Phase 27, reserved on `master` and landing before Phase 24. Phase 24 goes on with
  `tekne-gpu-mode`, the X setup, the workaround in `tekne-bar-watch`, Phase 16's bar
  race (which the trial didn't hit) and the report to NVIDIA. Recommended.
  (Alternative: all of it in Phase 24.)

### 10.12 Maintainer's answers for Phase 25 (2026-12-12)
The agent's questions, each with its recommendation, after a root check of the
laptop's kern.log (§10.7, Phase 25). §10.11 is Phase 24's. The maintainer accepted
every recommendation the same day.
- **J1, the reader:** rsyslog's `imklog` stays. It reads every line `/proc/kmsg`
  holds when it starts, which is the whole boot (1,238 and 1,246 lines at the two
  boots of 2026-12-12), and nothing else on the laptop reads `/proc/kmsg`.
  Recommended. (Alternative: `imkmsg`, which reads `/dev/kmsg` and wouldn't help.)
- **J2, sync:** `sync="on"` on kern.log's action, so rsyslog syncs the file and its
  directory after each batch. A week of the laptop's kernel log is about 1.4 MB,
  so that's a few syncs a minute at most. `install.py` checks it with a power cut.
  Recommended.
- **J3, the phase:** a short Phase 25 of its own, apart from Phase 24's branch,
  with CI on a `phase25` branch before `master`. Recommended.
- **J4, reading it:** docs/customizing.md and docs/testing.md search kern.log with
  `grep -a`, since logs written before Phase 25 may already hold NUL bytes.
  Recommended.

### 10.13 Maintainer's answers for Phase 26 (2026-12-12)
The agent's questions, each with its recommendation, after reading XLibre's source
and X's logs of the two times the laptop's keyboard stopped typing (§10.7, Phase
26). The maintainer accepted every recommendation the same day.
- **Y1, a trial:** by hand on the laptop, outside Phase 24's trial: bring the
  keyboard back with a udev "change", count its pointer events, then the rule from
  `/run/udev/rules.d` and the VT switch again. Recommended.
- **Y2, the fix:** a udev rule in `tekne-config` that tags the keyboard as a keyboard
  only, as a DEC-044 quirk, in a Phase 26 of its own with CI on a `phase26` branch.
  Recommended. (Alternatives: patching XLibre, which Tekne takes from XLibre's
  repository; or XLibre's logind backend instead of libseat, against DEC-045.)
- **Y3, upstream:** an issue in XLibre's tracker, with a suggested change to
  `enable_seat()` marked untested, posted by the maintainer. Recommended.
- **Y4, other keyboards:** the CHANGELOG's known limitations: a keyboard that udev
  tags as a mouse too stops typing in X after a VT switch until it's plugged in
  again. Recommended.

Later the same day, the packaged rule tagged the keyboard as a keyboard only, but X
still split it: libinput makes any keyboard with a scroll wheel a pointer too, and
the N-KEY's node advertises wheels. Two more questions, both accepted:
- **Z1, a second trial:** a libinput quirk that hides the node's `EV_REL` axes, in
  `/etc/libinput/local-overrides.quirks`, then a reboot and the VT switch.
  Recommended. It worked.
- **Z2, the quirk in the package:** `tekne-config` ships it as
  `/usr/share/libinput/50-tekne-asus-nkey.quirks`, with the udev rule, as part of
  the same DEC-044 quirk. It takes effect when X starts. Recommended.

## 11. Notes for coding-agent sessions
The full working rules are in [AGENTS.md](AGENTS.md). In short:
- Keep SPEC.md and DECISIONS.md current. When a decision's status or content changes, update DECISIONS.md (with a dated History line) and every doc that references its `DEC-nnn` ID in the same commit.
- Before adding any package, check that it exists in Excalibur and run the no-systemd check. Package names and systemd-free substitutes change between releases.
- Never download build inputs without pinning them (a checksum or container digest).
