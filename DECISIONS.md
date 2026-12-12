# Decision Log

Each decision has a permanent ID (`DEC-nnn`) that never changes. Its current state
is in the **Status** line:

- **Decided**: confirmed by the maintainer.
- **Proposed**: a default that needs confirmation. It's safe to build on until changed.
- **Open**: needs an answer before the phase listed.
- **Superseded**: replaced by another decision (named in the entry).

When a decision changes, edit the entry in place and add a dated line to its
**History**. Don't delete entries or reuse IDs.

---

### DEC-001 Base: Devuan Excalibur
- **Status:** Decided
- **Why:** Excalibur is the current Devuan stable release. Daedalus is oldstable, and starting a new distro on it would shorten the support window for no benefit.
- **History:** 2026-09-28 decided.

### DEC-002 Init: sysvinit
- **Status:** Decided
- **Why:** It's Devuan's default and the best-tested path. runit and OpenRC are out of scope for v1.
- **History:** 2026-09-28 decided.

### DEC-003 Build tool: Debian's live-build, pinned
- **Status:** Decided, confirmed by Phase 0
- **What:** Debian trixie's `live-build` `1:20250505+deb13u1`, pinned by SHA-256, pointed at Devuan's mirrors and keyring. **Not** Devuan's own `live-build` package.
- **Why:** It's scriptable, well documented, and supports hybrid ISOs, package lists, hooks, and local `.deb` injection. Devuan's package (`4.0.3-1+devuan2`) is a 2016 fork of jessie-era live-build that was never updated. It has no `grub-efi` stage, so it can't build a UEFI-bootable ISO.
- **Phase 0 result:** The spike (`spike/phase0/`, removed in Phase 1 but kept in git history at `f96d08e`) built a 317 MB console-only hybrid ISO. It booted to a login prompt in about 16 s on both SeaBIOS and OVMF, with sysvinit as PID 1.
- **Required `lb config` settings** (full list in `live-build/auto/config`):
  - `--mode debian --distribution excalibur --parent-distribution excalibur`
  - Every `--mirror-*` and `--parent-mirror-*` option set to Devuan's merged archive. Security then resolves to `excalibur-security` correctly. The binary mirrors, which the image and installed systems keep, are `http://deb.devuan.org/merged/`, Devuan's round robin. The build-time ones (bootstrap, chroot, and their security and parent variants) are `http://pkgmaster.devuan.org/merged/`, the master archive the mirrors sync from, which redirects Debian's packages to `deb.debian.org`. `tests/smoke/install.py` checks that installed systems name only `deb.devuan.org`.
  - `--keyring-packages devuan-keyring`
  - `--initsystem sysvinit`. live-build then adds `live-config-sysvinit` and `sysvinit-core`.
  - `--bootloaders "grub-pc grub-efi"`: GRUB for both firmware types, so one menu config and later one GRUB theme. The default BIOS loader (isolinux) has no menu timeout.
  - `--uefi-secure-boot disable` (DEC-016)
- **Carry into Phase 1:**
  - The build container needs Devuan's `debootstrap` (it has the `excalibur` script).
  - Install Debian's live-build `.deb` in the container, checksum-verified. The spike runs it from source, which needs a `dpkg-parsechangelog` shim.
  - Keep live-build's package cache outside the per-build work directory. The spike deletes it on every run, so rebuilds re-download everything.
  - The spike turned live-build's firmware autodetection off (`--firmware-chroot false`). Phase 2 must list DEC-013's firmware packages explicitly or prove that autodetection works against Devuan's mirrors.
- **Fallback (not needed):** Devuan live-sdk or refracta tooling.
- **History:** 2026-09-28 decided, pending Phase 0. Same day, Phase 0 confirmed it, and the choice was narrowed to Debian's current live-build after Devuan's fork was found to lack UEFI support. 2026-10-24 (0.3): the build fetches through `pkgmaster.devuan.org`, decided by the maintainer (SPEC §9.6, W1). For two days, the round robin sent GitHub's runners to a mirror whose Debian part lacked a `tzdata` update (404) and whose security index was mid-sync, and every CI build failed.

### DEC-004 Desktop: herbstluftwm on X11
- **Status:** Decided
- **Why:** Keyboard-driven manual tiling, fully scriptable at runtime through `herbstclient`, with a small footprint and no desktop-environment dependencies to untangle from systemd. It suits the technical audience (DEC-007).
- **Consequence:** Every component a desktop environment would normally provide has to be chosen explicitly (DEC-025). Wayland is out of scope, because herbstluftwm is X11-only.
- **History:** 2026-09-28 decided.

### DEC-005 Installer: gum TUI, guided whole-disk, optional LUKS
- **Status:** Decided
- **Scope (v1):** One target disk, fully wiped. Filesystem per DEC-018. Optional LUKS2. BIOS and UEFI. No manual partitioning or dual-boot.
- **Why:** This is the smallest installer that covers a daily-driver laptop. Every extra layout multiplies the test matrix.
- **History:** 2026-09-28 decided.

### DEC-006 In-repo `.deb` packages, no hosted repository
- **Status:** Decided. Its "no hosted repository" part is superseded from 0.2 by DEC-040.
- **Why:** Packaged config survives upgrades, can use `dpkg-divert` for files owned by other packages, and can be cleanly removed. Hosting a repo is deferred to keep v1 small.
- **Consequence:** In 0.1, installed systems don't receive Tekne package updates automatically. From 0.2 they do, through Tekne's own APT repository (DEC-040). Tekne's packages are still built in this repository and baked into the ISO, so installs need no network.
- **History:** 2026-09-28 decided. 2026-10-01: revisited after v0.1, as planned; the maintainer chose a signed Tekne APT repository for 0.2 (DEC-040).

### DEC-007 Audience: technical users
- **Status:** Decided
- **Consequence:** No GUI settings apps. The docs may assume Linux literacy. Discoverability is handled with a keybinding cheatsheet.
- **History:** 2026-09-28 decided.

### DEC-008 Name: Tekne
- **Status:** Decided
- **Form:** "Tekne" in prose and user-facing text (`os-release` `NAME`, GRUB, the installer); `tekne` for identifiers: `ID=tekne`, package names (`tekne-*`), paths (`/usr/share/tekne`, `/etc/tekne`), commands (`tekne-install`, `tekne-session`, ...), the `inet tekne` firewall table and the ISO file name. It's Greek (τέχνη) for craft.
- **Migration:** the project was called satori until 0.1-rc2 development. Each `tekne-*` package `Conflicts:` and `Replaces:` its `satori-*` predecessor, so one `apt install --purge ./out/packages/tekne-{apt-sources,branding,config,desktop}_*.deb` removes the satori packages (with their diversions, alternatives and firewall table) and installs Tekne's; `tests/smoke/upgrade.py` checked this on a satori UEFI+LUKS install. Things an install already has keep their old names: the LUKS mapping (`satori_root`), the hostname, and the UEFI boot entry until GRUB is reinstalled.
- **History:** 2026-09-28 decided as "satori". 2026-09-30: the maintainer renamed the distribution to Tekne; the placeholder art changed from an ensō (satori's Zen meaning) to a geometric T (DEC-034).

### DEC-009 Architecture: amd64 only
- **Status:** Decided
- **History:** 2026-09-28 decided.

### DEC-010 Definition of "systemd-free"
- **Status:** Decided
- See [SPEC.md §4](SPEC.md#4-the-no-systemd-rule). A package whose name contains `systemd` is allowed only through a commented entry in `tests/systemd-allowlist.txt`.
- **Allowlist:** empty. Phase 0 allowlisted `libsystemd0`, a shared library with no daemon that `libpam-modules` depends on. The desktop image doesn't have it: Devuan's `libelogind-compat` replaces it (docs/desktop-stack.md), and the `0.1-rc1` manifest has no package whose name contains `systemd`.
- **Required substitutions:**
  - `opensysusers` (Devuan's systemd-free implementation) for the virtual package `systemd-sysusers`. Without it, apt satisfies dependencies like `cron-daemon-common`'s `systemd | systemd-standalone-sysusers | systemd-sysusers` with Debian's `systemd-standalone-sysusers`, which is built from systemd's source. `opensysusers` must be in the base package list.
  - Devuan provides `eudev` (and `libudev1` from it) in place of systemd's udev. This needs no action.
- **History:** 2026-09-28 decided. Same day, Phase 0 finalised the allowlist and recorded the `opensysusers` substitution. 2026-09-29: the maintainer emptied the allowlist, since `libsystemd0` no longer appears in the image.

### DEC-011 Networking: NetworkManager (nmcli/nmtui)
- **Status:** Decided
- **Why:** Best Wi-Fi/VPN coverage and works under Devuan with elogind. `nmcli`/`nmtui` suit the audience. connman and ifupdown are weaker on laptops.
- **UI:** No tray applet. Wi-Fi is managed with `nmtui`/`nmcli`, and clicking polybar's network module opens `nmtui`.
- **History:** 2026-09-28 proposed and confirmed. Same day, the maintainer dropped `nm-applet` in favour of `nmtui` only.

### DEC-012 Audio: PipeWire (pipewire-pulse, WirePlumber)
- **Status:** Decided, verified on real hardware
- **Why:** It's the Trixie-era default. Without systemd user units, the X session starts it from autostart ([docs/desktop-stack.md](docs/desktop-stack.md) §2).
- **Risk:** This is the component most likely to misbehave without systemd. Phase 2 has to confirm it works on real hardware.
- **History:** 2026-09-28 proposed and confirmed. 2026-09-29: verified in QEMU (Phase 2) and on the development laptop (speakers, headphones, microphone, volume keys).

### DEC-013 Include non-free firmware
- **Status:** Decided
- **Why:** A laptop daily driver without Wi-Fi or GPU firmware isn't usable. This means enabling the `non-free-firmware` area plus `firmware-linux`, `firmware-iwlwifi`, `firmware-realtek`, `firmware-amd-graphics`, and so on.
- **History:** 2026-09-28 proposed and confirmed.

### DEC-014 Login: console login on tty1 + `startx`, no display manager
- **Status:** Decided
- **Why:** It's the simplest setup and has the fewest moving parts. elogind still registers the session through PAM. The live session autologins on tty1.
- **Alternative:** LightDM, if a graphical greeter is wanted later.
- **Live session:** autologin on tty1–6 comes from Tekne's own live-config component (`live-build/config/includes.chroot/usr/lib/live/config/0161-tekne-autologin`), using agetty's `--autologin`. live-config's `0160-sysvinit` is broken on Excalibur (see docs/desktop-stack.md §2). With `tekne.console` on the kernel command line (GRUB's "Tekne live (console, no desktop)" entry), `0162-tekne-console` keeps tty1 on a console instead of starting X, for installing where X doesn't start. live-config's `0140-xinit` is turned off (`nocomponents=xinit` in the live boot options): its `/etc/profile.d` snippet ran `startx` on tty1 in an endless loop after `tekne-startx.sh`, so a broken X restarted forever in the live session.
- **History:** 2026-09-28 proposed and confirmed. Same day (Phase 2), added the live-session autologin component. 2026-10-06 (Phase 14): encrypted installs can log in on tty1 automatically after the LUKS passphrase (DEC-042); the login model is otherwise unchanged. 2026-10-18 (0.3-rc4): the live session's console entry, after the live desktop didn't start on the maintainer's NVIDIA-only desktop; the login model is unchanged. 2026-10-19: live-config's `0140-xinit` turned off, found when CI saw X on tty1 despite `tekne.console`.

### DEC-015 No Plymouth in v1
- **Status:** Decided
- **Why:** It's cosmetic, and it complicates the LUKS prompt and debugging. We'll have a GRUB theme and a text boot instead. The text boot is styled instead (DEC-037).
- **History:** 2026-09-28 proposed and confirmed. 2026-09-30: reconfirmed; the maintainer chose a styled text LUKS screen over Plymouth (DEC-037).

### DEC-016 Secure Boot not supported in v1
- **Status:** Decided
- **Why:** It needs Devuan's shim and signed GRUB chain checked for the ISO and for installed systems. Documented as "disable Secure Boot" for v1. Revisit once Phase 3 is stable.
- **Note:** Secure Boot's kernel lockdown also blocks hibernation (DEC-017), so adding Secure Boot later means solving that too. From 0.3, the NVIDIA module that DKMS builds (DEC-041) is unsigned, so Secure Boot would also need a machine-owner key and module signing.
- **History:** 2026-09-28 proposed and confirmed. 2026-10-03: left out of 0.3 again (SPEC §9.3); added the note about DKMS modules.

### DEC-017 Swap: swapfile sized for hibernation, hibernation supported
- **Status:** Decided
- **Design:**
  - A swapfile at `/swapfile` on the root filesystem, so it sits inside LUKS when encryption is chosen. That avoids a second encrypted partition or LVM.
  - Size: equal to installed RAM, rounded up to the next GiB, so a hibernation image always fits. The installer's minimum disk size grows accordingly ([docs/installer.md](docs/installer.md) §2).
  - Resume: the installer puts `resume=UUID=<root fs UUID> resume_offset=<swapfile physical offset>` (offset from `filefrag -v`) on the kernel command line via `GRUB_CMDLINE_LINUX`. initramfs-tools reads `resume_offset` only from the kernel command line. `/etc/initramfs-tools/conf.d/resume` gets `RESUME=UUID=…` so the resume hook is included. The initramfs unlocks LUKS before it tries to resume, so one passphrase prompt covers both.
  - Trigger: `loginctl hibernate` (elogind), bound in the rofi power menu. The lid close action stays suspend.
  - Critical battery: `upower` (in `tekne-desktop`) runs its default action, `HybridSleep`, when the battery reaches 2% (it warns at 5%). With NVIDIA's driver, `tekne-nvidia` turns hybrid sleep off (DEC-041), and UPower falls back to a plain hibernation, as its configuration file documents. Hybrid sleep writes the hibernation image and then suspends, so plugging in resumes from memory at once, and a battery that runs flat resumes from disk with the session intact. elogind provides it (`CanHybridSleep` is `yes` on the development laptop). Tekne doesn't change UPower's configuration: `/etc/UPower/UPower.conf` is that package's conffile (see DEC-035), and 1.90.9 reads no drop-in directory.
- **Constraints:** The swapfile must not be recreated or moved without updating `resume_offset`. `tekne-config` ships `tekne-swap-resize SIZE_GIB`, which recreates the swapfile, updates `/etc/default/grub` and runs `update-grub`, and writes `/sys/power/resume_offset` so hibernation works before the next reboot. Hibernation is incompatible with Secure Boot lockdown (DEC-016).
- **Acceptance:** `tests/smoke/install.py` hibernates and resumes all four install cases in QEMU. On real hardware it passed with LUKS on the development laptop (2026-09-29); without LUKS it's untested on real hardware.
- **History:** 2026-09-28 proposed as "swapfile, no hibernation". Changed the same day by the maintainer to support hibernation. 2026-09-29 (Phase 3): corrected the resume mechanism. `RESUME_OFFSET` in `conf.d` is not read by initramfs-tools; the offset goes on the kernel command line. Same day, hibernate/resume passed on real hardware with LUKS. 2026-10-17 (0.3-rc2): the maintainer added a critical-battery action after 0.3-rc1's laptop lost a session to a flat battery while suspended (DEC-046). They asked for hibernation, then agreed to UPower's default, hybrid sleep, which writes the same image without editing UPower's conffile. 2026-10-23 (0.3-rc5): with NVIDIA's driver, a plain hibernation instead (DEC-041). On 2026-10-20 the hybrid sleep at 2% failed and the session was lost; on 2026-10-23, after days of uptime, a hibernation also failed for lack of memory to build the image ("Error -12 creating image"), which is a known limitation to investigate in 0.4. 2026-11-30 (Phase 21): not reproduced on the development laptop (kernel 7.2.11, NVIDIA 620.70.06). The kernel log since 2026-10-25 holds six hibernations, all successful, the tightest needing 1,828,131 pages with 2,167,313 available. After three days of uptime, with 9.2 GB of 15 available beforehand (3.8 GB of program memory, 187 MB of unreclaimable kernel memory), a seventh needed 1,740,743 pages with 2,254,695 available, about 2 GB to spare, resumed with the session intact, and suspend worked afterwards. Nothing is changed. If it recurs, the kernel's "Normal pages needed … available pages" line and `/proc/meminfo` just before the hibernation are what to compare.

### DEC-018 Filesystem: ext4
- **Status:** Decided
- **Why:** Simple and robust, and it supports swapfile hibernation with a fixed offset (DEC-017). btrfs snapshots are a possible v2 feature.
- **History:** 2026-09-28 proposed and confirmed.

### DEC-019 Repository license: GPL-3.0-or-later
- **Status:** Decided
- **Why:** The repo is mostly scripts and configuration in a GPL-heavy ecosystem. Copyleft keeps derivative respins open.
- **Scope:** Everything in the repo except `branding/`, which carries its own license in `branding/LICENSE`: CC-BY-SA-4.0 (DEC-034).
- **History:** 2026-09-28 decided. 2026-09-29 (Phase 4): the maintainer chose CC-BY-SA-4.0 for `branding/`.

### DEC-020 Release hosting: GitHub Releases
- **Status:** Decided, "for now"
- **Why:** Free, integrates with CI (Phase 5), and supports checksums and release notes.
- **Constraint:** Each release asset must be under 2 GiB. The ISO size should be tracked from Phase 2 on.
- **History:** 2026-09-28 decided.

### DEC-021 Source of the `gum` binary
- **Status:** Decided
- **Policy:** Use the Excalibur package if one exists. Otherwise vendor a pinned upstream release, verify its checksum, and repackage it as an in-repo `gum` `.deb`.
- **Outcome (Phase 0):** Excalibur `main` packages `gum` `0.14.4-1+b6`, so we use the distro package and there's no vendored `gum` package.
- **History:** 2026-09-28 decided. Same day, Phase 0 found gum packaged in Excalibur.

### DEC-022 Accounts: sudo user, root locked
- **Status:** Decided
- **Why:** This is the norm for single-user workstations. The installer creates one sudo-capable user and locks the root password.
- **History:** 2026-09-28 recorded (previously only in SPEC.md §3.6 and installer.md).

### DEC-023 Security and privacy defaults
- **Status:** Decided
- **Defaults** (all shipped by `tekne-config`):
  - **Firewall:** `/etc/tekne/nftables.conf`, loaded at boot by the `tekne-firewall` init script. Inbound traffic is dropped except loopback, established/related replies, the ICMPv6 and DHCPv6 traffic IPv6 needs, and traffic from local container and VM bridges. Forwarding is allowed only from those bridges, for replies, and for ports a container engine publishes (DNAT); everything else forwarded is dropped. All outbound traffic is allowed.
    - Devuan's `nftables` package ships only a systemd unit, so nothing else would load a ruleset at boot.
    - The ruleset replaces only its own `inet tekne` table and never runs `flush ruleset`, so rules from other software (libvirt, Docker) survive.
    - Other software's accept rules can't override Tekne's drops (a drop in any nftables table is final), so the bridges are accepted in Tekne's own table: `podman*`, `cni-podman*`, `docker0`, `br-*` (Docker's user networks) and `virbr*` (libvirt). Without this, containers and VMs on a bridge network get no DNS and no network at all, which broke building Tekne on Tekne (DEC-033). Traffic from outside reaches a bridge only through a port someone publishes deliberately (`podman run -p`).
    - `tekne-firewall` starts after `nftables`, in case `orphan-sysvinit-scripts` is installed later: that script's default config flushes everything.
  - **Nothing listens on the network.** The only listener is `chronyd` on loopback, and there's no SSH server. The smoke test fails if anything else listens beyond loopback.
  - **No `popularity-contest`.**
  - **Firefox ESR:** `/usr/share/firefox-esr/distribution/policies.json` turns off telemetry, studies, Pocket, and sponsored tiles and suggestions.
  - **Brave Origin:** Origin already removes most telemetry. The binary still honours `BraveP3AEnabled`, `BraveStatsPingEnabled`, `BraveWebDiscoveryEnabled` and `MetricsReportingEnabled`, so `/etc/brave/policies/managed/tekne.json` sets all four to false as a backstop.
  - **NetworkManager:** `/etc/NetworkManager/conf.d/tekne-privacy.conf` sets `wifi.scan-rand-mac-address=yes` explicitly. It's NetworkManager's default, pinned so a default change can't undo it.
- **History:** 2026-09-28 recorded (previously only in SPEC.md §3.6). Same day, added the Brave Origin policy check (DEC-028). 2026-09-29 (Phase 2): implemented, with the firewall and listener checks added to the smoke test. 2026-09-29: the maintainer approved accepting local container and VM bridges and published ports, after the firewall stopped `scripts/build.sh` resolving names on satori.

### DEC-024 Time sync: chrony
- **Status:** Decided
- **Why:** It works without systemd and handles laptops that suspend and roam well. It replaces `systemd-timesyncd`, which the no-systemd rule forbids.
- **History:** 2026-09-28 recorded (previously only in docs/desktop-stack.md).

### DEC-025 Desktop component selection
- **Status:** Decided. Phase 2 verified every package: each exists in Excalibur (or a DEC-026 repository) and passes the no-systemd rule.
- The component table and keybindings in [docs/desktop-stack.md](docs/desktop-stack.md) are the source of truth. This entry covers the choices not recorded elsewhere, such as the bar, launcher, notifications, compositor, lock screen, terminal, file manager, editor, and keybindings.
- **History:** 2026-09-28 recorded as Proposed. Same day, the maintainer revised it (XLibre, nautilus, neovim, no nm-applet, new keybindings) and it was marked Decided. Same day, the file manager was reverted from nautilus to thunar, to avoid nautilus's large GNOME dependency tree and its file indexer. Same day (Phase 2), the maintainer chose CopyQ to replace `clipmenu`, which isn't packaged in Excalibur. 2026-09-29: the Phase 2 package check is complete (see docs/desktop-stack.md). 2026-10-05: `tlp` installs its sleep hook in `/usr/lib/elogind/system-sleep/`, but Devuan's elogind 255 runs hooks only from `/usr/libexec/system-sleep/` and `/etc/elogind/system-sleep/`, so TLP's suspend/resume handling never ran on Tekne (found in the Phase 11 spike). The maintainer chose to have `tekne-config` add a link in `/usr/libexec/system-sleep/` (SPEC §9 Phase 12), and to report it to Devuan. It's built as a two-line wrapper, `49-tekne-tlp`, rather than a symlink, so it does nothing if tlp is removed (`tekne-config` doesn't depend on tlp) or once tlp ships its hook there itself. 2026-10-21 (0.3-rc4): the maintainer added `xserver-xlibre-video-fbdev` (from XLibre's repository, already admitted by its pin): with `nomodeset` there was no X driver at all, so the live ISO's "safe graphics" entry never reached a desktop, and neither did the maintainer's desktop with `nouveau` blacklisted.

### DEC-026 Third-party APT repositories
- **Status:** Decided
- **Policy:** An outside repository (anything other than Devuan's) is allowed only if all of these hold:
  1. Its signing key is stored in this repo, and the build checks it against a recorded SHA-256 checksum.
  2. Its `.sources` entry uses `Signed-By:` for that key alone and ships in the `tekne-apt-sources` package, not as a loose file. A repository needed only by an opt-in feature may ship instead in that feature's own opt-in Tekne package, so systems without the feature never contact it (from 0.3: `tekne-nvidia-repo`, DEC-041). Either way it stays enabled on installed systems that have it, so they receive updates.
  3. An `/etc/apt/preferences.d/` pin restricts it to the packages we want from it. Everything else from it gets priority -1, so it can't replace Devuan packages.
  4. Its packages pass the no-systemd rule (SPEC §4), like any other package.
  5. No package from that repository may leave its key somewhere APT trusts for every repository (such as `/etc/apt/trusted.gpg.d/`). Keeping each key scoped is the whole point of rule 2. Brave's `brave-keyring` links its key there from its postinst, unless it finds Brave's own sources file (`brave-browser-release.sources` with `Signed-By: /usr/share/keyrings/brave-browser-archive-keyring.gpg`). So `tekne-apt-sources` ships exactly that file, puts Tekne's checksum-pinned key at that path, and diverts `brave-keyring`'s copy of the key aside. The build fails if any globally trusted key isn't owned by `devuan-keyring` or `debian-archive-keyring`.
- **In the build:** live-build's own mechanism for extra repositories (`config/archives/*.key.chroot`) trusts keys globally, so it isn't used. The package lists install `tekne-apt-sources`, then the chroot hook `0500-tekne-desktop` runs `apt-get update` and installs `tekne-desktop`. The build therefore uses exactly the keys, sources and pins that installed systems use. The hook `0510-check-apt-origins` then fails the build if any installed package came from a third-party repository outside its pin.
- **Current repositories:**
  - Brave (for `brave-origin*`, DEC-028)
  - XLibre for Devuan (for `xlibre*`/`xserver-xlibre*`, DEC-027)
  - From 0.3, opt-in: NVIDIA's Debian 13 repository, for the display driver's six source packages only, through `tekne-nvidia-repo` (DEC-041)
  - Devuan `excalibur-backports` was expected to be needed for XLibre, but isn't: every Phase 2 build resolved XLibre 25.2 from Excalibur stable alone. It's enabled for the kernel only (DEC-036). It's Devuan's own archive rather than a third party, but it's scoped the same way: a `.sources` entry in `tekne-apt-sources` with `Signed-By` Devuan's key, and a pin limited to the kernel packages.
- **Why:** Some chosen components aren't in Devuan stable. This doesn't conflict with DEC-006, which is about Tekne hosting its *own* repository. Tekne's own repository (DEC-040, from 0.2) follows these same rules.
- **History:** 2026-09-28 decided. Same day (Phase 2), added rule 5 after finding that `brave-keyring` installs a globally trusted key, and recorded how the build applies the policy. 2026-09-30: `excalibur-backports` enabled for the kernel (DEC-036). 2026-10-05: rule 2 now allows an opt-in feature package to carry its repository, for NVIDIA's (DEC-041).

### DEC-027 X server: XLibre
- **Status:** Decided, verified on real hardware
- **Why:** This is the maintainer's choice. XLibre is an actively developed fork of the Xorg server. It has dropped its libsystemd dependency, and the Devuan project publicly supports it.
- **Source:** The XLibre Devuan repository (`xlibre-debian.github.io/devuan`). XLibre's docs say Excalibur needs backports, but Phase 2 builds resolve without them. Its packages are signed by an individual volunteer's key (DEC-026 applies). Devuan maintainers are working on first-party packages. Switch to those when they reach Devuan stable.
- **Risks:**
  - It depends on a volunteer-run repository.
  - The proprietary NVIDIA driver works for PRIME offload: XLibre 25.2 "implicitly ignor[es the] abi mismatch" for maintained NVIDIA branches and loads NVIDIA 615's DDX (Phase 11 spike, DEC-041). The DDX can't get modesetting permission, rootless or as root, so it can't drive outputs wired to the NVIDIA GPU. XLibre's own `modesetting` DDX over `nvidia-drm` can where the NVIDIA GPU is the only one, but not for the laptop's HDMI port, where it shows no picture and keeps the idle GPU on (DEC-041).
  - The fallback is Devuan's `xserver-xorg`, a package-list change only.
- **History:** 2026-09-28 decided (maintainer edit to desktop-stack.md). 2026-09-29: verified on the development laptop (AMD GPU on the internal and an external display, with the NVIDIA GPU on `nouveau`). 2026-10-03: NVIDIA compatibility is to be tested in 0.3's Phase 11 (DEC-041). If it fails, the fallback above comes back to the maintainer. 2026-10-05: the spike found offload working with NVIDIA 615, so no fallback is needed. X's libseat backend is now logind (DEC-045). 2026-11-06: the NVIDIA risk updated with the root-X and `modesetting` results from 2026-10-22 (DEC-041). 2026-11-14: and with Phase 18's results on the laptop (DEC-041).

### DEC-028 Browsers: Brave Origin (default) + Firefox ESR (fallback)
- **Status:** Decided
- **Why:**
  - Brave Origin is Brave without AI, crypto, VPN, Rewards, Tor and most telemetry, and it's free on Linux.
  - Firefox ESR comes from Devuan's own repositories. It stays as a fallback that doesn't depend on an outside repository.
- **Source:** `brave-origin` from Brave's official APT repository (DEC-026). Brave's stable channel only, never beta or nightly.
- **Default:** `/etc/xdg/mimeapps.list` (shipped by tekne-config) makes `brave-origin.desktop` the XDG default for web pages and links; a user's `~/.config/mimeapps.list` still wins. `tekne-desktop`'s postinst points the `x-www-browser` alternative at `/usr/bin/brave-origin-stable`, on first install only, so a later choice survives upgrades.
- **History:** 2026-09-28 decided.

### DEC-029 Melia: install on demand, not bundled
- **Status:** Decided
- **Why:**
  - Melia is proprietary, closed-source, maintained by one person, and paid beyond one account.
  - Its redistribution terms don't clearly allow bundling it in an ISO.
  - It updates itself from inside the app, bypassing dpkg.
- **Design:**
  - `tekne-config` ships `tekne-get-melia`. It downloads the current `.deb` and signed `SHA256SUMS` from the project's GitHub releases.
  - It checks the signature against a key fingerprint stored in the package, then checks the checksum, then installs the `.deb` with `apt`.
  - A first-run notice or the keybinding cheatsheet mentions it.
- **Revisit if:** the author grants redistribution permission in writing, or publishes an APT repository.
- **History:** 2026-09-28 decided.

### DEC-030 Secret Service: gnome-keyring
- **Status:** Decided
- **Why:** Brave, Melia, Firefox and NetworkManager all store credentials through the Secret Service API. herbstluftwm provides none.
- **Design:**
  - At a console login (PAM service `login`), `pam_gnome_keyring` receives the login password, starts the daemon, and creates or unlocks the `login` keyring with it.
  - `tekne-session` then runs `gnome-keyring-daemon --start --components=secrets`, which attaches the running daemon to the X session's D-Bus.
  - Excalibur's `libpam-gnome-keyring` profile only handles password changes; Debian relies on display managers adding `pam_gnome_keyring` to their own PAM files, and Tekne has none (DEC-014). So `tekne-config` ships the `pam-auth-update` profile `tekne-gnome-keyring`: auth and session lines with `only_if=login`, so `sudo` and `su` never start keyring daemons for root.
  - It has priority -1, so it comes after `pam_elogind` (priority 0), which sets up the `XDG_RUNTIME_DIR` the daemon needs. `pam-auth-update` breaks priority ties by reverse name, which would otherwise put it first.
  - `tests/smoke/install.py` checks, on each installed system after a password login, that the daemon runs, the `login` keyring exists, and the PAM order is right.
  - **With autologin** (DEC-042, encrypted installs only), PAM gets no password, so the `login` keyring starts locked. The first app that needs a secret asks for the password once per session. The keyring stays encrypted with the login password. PAM would never create it under autologin, so `tekne-install` does, from the login password (`gnome-keyring-daemon --unlock`, run as the user in the target). Without it, the first app would ask for a new keyring password instead.
  - Cursor, VS Code and VSCodium use the keyring when their runtime arguments set `"password-store": "gnome-libsecret"`. The session leaves `XDG_CURRENT_DESKTOP` unset, so Electron would otherwise store secrets as `basic_text` (docs/customizing.md).
- **History:** 2026-09-28 decided. 2026-09-29 (Phase 3): the maintainer's QEMU test found the keyring asking to be created at first login and to be unlocked at the next; added the `satori-gnome-keyring` PAM profile. 2026-10-03: the maintainer chose one unlock prompt per session under autologin (DEC-042) over an empty-password keyring. 2026-10-05 (Phase 14): with autologin, the installer creates the `login` keyring from the login password, approved by the maintainer. 2026-10-22: VS Code-family editors need the `gnome-libsecret` password-store argument, because the session leaves `XDG_CURRENT_DESKTOP` unset, approved by the maintainer.

### DEC-031 Build container: pinned Devuan image, rootful Podman or Docker
- **Status:** Decided
- **What:**
  - `container/Containerfile` starts from `docker.io/devuan/devuan:excalibur`, pinned by digest.
  - It installs Devuan's `debootstrap` and Debian's live-build `.deb`, verified by SHA-256. The fallback download is snapshot.debian.org's permanent address for that file.
  - `sudo scripts/build.sh` builds the image and runs it `--privileged`. It uses Podman if installed, else Docker.
- **Why:**
  - It works the same on any host.
  - live-build needs chroots, mounts and device nodes, which require a rootful, privileged container. Rootless Podman can't create device nodes, so debootstrap fails there.
  - live-build runs in the container's own filesystem, so there are no bind-mount `nodev` problems. Only the `.deb` package cache is kept on the host (`out/cache/`).
- **Updating the pins:** Change the digest or the live-build version and checksums in the Containerfile in one commit, and note it in CHANGELOG.md.
- **History:** 2026-09-28 decided (Phase 1). 2026-09-29: the image build and the build run use the host's network (`--network=host`). On satori the firewall (DEC-023, before its amendment) blocked a bridge network's DNS, and the build needs no network isolation.

### DEC-032 Package versions increase with every build
- **Status:** Decided
- **Why:** Installed systems get Tekne updates by installing newer `.deb`s from `out/packages/` (DEC-006). APT only upgrades to a higher version, and every build used to produce version `0.1`.
- **Scheme:** `scripts/build.sh` derives the package version from `VERSION` and git; `scripts/build-packages.sh` stamps it into each package's changelog at build time.
  - A clean checkout of tag `v<VERSION>` gets `VERSION` itself, with `-` turned into `~` (`0.1-rc1` becomes `0.1~rc1`, which Debian sorts before `0.1`).
  - Any other build gets `<that>~dev<commit count>.g<short commit>`, e.g. `0.1~rc1~dev131.gb996478`. The commit count rises on every commit, so later builds sort higher, and every dev build sorts before the release it leads to.
  - After tagging a release, bump `VERSION` to the next one (e.g. `0.1-rc2`), so later dev builds sort above the tag.
  - After a release candidate, the next one is the next *candidate* (`0.1-rc2` → `0.1-rc3`), never the final version: Debian compares the parts after `~` alphabetically, so `0.1~dev60` sorts *below* `0.1~rc2`, and a system installed from rc2 couldn't upgrade to it. The final version (`0.1`) goes into `VERSION` only in the release commit itself, which is tagged at once. After a final release, the next one is the next series' first candidate (`0.2-rc1`).
  - Dirty-tree builds get the same version as their commit; `build-info.txt` records `git_dirty`.
- **History:** 2026-09-29 proposed (release candidate gate). Same day, confirmed by the maintainer after it carried the first update of the installed laptop from `0.1~rc1` to `0.1~rc2~dev22`. 2026-10-01: added the rule for the version after a release candidate, after `VERSION=0.1` following `v0.1-rc2` turned out to sort dev builds below rc2 (caught before it was pushed).

### DEC-033 Developer tools: documented install, not in the ISO
- **Status:** Decided
- **Why:** Building and testing Tekne needs `git`, `podman`, QEMU and OVMF. Putting them in the ISO would push it towards GitHub's 2 GiB asset limit (DEC-020) and burden users who never build Tekne. This replaces SPEC's original optional `developer.list.chroot`, which was never built.
- **Design:** The README gives one `apt install` command, using Devuan packages only. On an installed Tekne it's all that's needed to run `scripts/build.sh` and the smoke tests.
- **History:** 2026-09-29 proposed (release candidate gate). Same day, confirmed by the maintainer after building satori on the installed laptop with the README command.

### DEC-034 Branding: Tokyo Night, placeholder art, CC-BY-SA-4.0
- **Status:** Decided
- **Theme:** Tokyo Night (night) everywhere Tekne styles something: the GRUB theme, wallpaper, herbstluftwm, polybar, rofi, dunst, alacritty and i3lock. Background `#1a1b26`, foreground `#c0caf5`, accent blue `#7aa2f7`, magenta `#bb9af7`, red `#f7768e`, dim `#565f89`.
- **Artwork:** placeholders until real art exists: a geometric T in a ring, in a blue-to-magenta gradient, with no text so rendering needs no fonts (until the rename to Tekne, an ensō). Sources are SVGs in `branding/`, rendered to PNG when `tekne-branding` is built (the build container has `librsvg2-bin`). Replacing a file with real art of the same name and size needs no code change.
- **License:** `branding/` is CC-BY-SA-4.0 (DEC-019); the rest of the repository stays GPL-3.0-or-later.
- **`tekne-branding`** (identity): `/usr/lib/os-release` (and so `/etc/os-release`) says `ID=tekne`, `ID_LIKE="devuan debian"`, `VERSION_CODENAME=excalibur`, with this build's version, and credits Devuan. Devuan's copy is diverted to `/usr/lib/os-release.devuan`, so reinstalling or upgrading `base-files` can't restore it. live-build's bootstrap stage turns `/etc/os-release` into a frozen copy of Devuan's file (with `IMAGE_ID=live`), which would also reach installed systems, so the build hook `0530-os-release` restores base-files' symlink to `/usr/lib/os-release`, then checks that os-release survives reinstalling `base-files`. Also the GRUB theme, the wallpaper (`/usr/share/backgrounds/tekne/tekne.png`) and the logo.
- **GRUB theme:** one `theme.txt` for the live ISO and installed systems, using GRUB's own `unicode.pf2` font. On installed systems `tekne-branding` copies it to `/boot/grub/themes/tekne`, because with LUKS GRUB can't read `/usr`, and `/etc/default/grub.d/tekne-theme.cfg` sets `GRUB_THEME`. The live ISO shows it on screen and a plain text menu on the serial port, which the automated tests use. Its background also replaces live-build's default splash, which is Debian's artwork, and its entries are Tekne's own ("Tekne live", "Tekne live (safe graphics)") instead of live-build's "Live system".
- **Consequence:** GRUB's distributor name comes from `os-release`, so menu entries read "Tekne GNU/Linux". On UEFI, the next `grub-install` (for example when the GRUB package is upgraded) also creates an `EFI/tekne` boot entry. Systems installed before tekne-branding keep their old `devuan` entry alongside it.
- **Configuration** (`tekne-config`, each used only when the user has no config of their own): `/etc/rofi.rasi` selects the rofi theme and is read before `~/.config/rofi/config.rasi`; `/etc/xdg/dunst/dunstrc.d/50-tekne.conf` is a drop-in on dunst's own dunstrc; `tekne-terminal` runs alacritty with `/usr/share/tekne/alacritty.toml` (alacritty 0.15 has no system-wide config) and is now the `x-terminal-emulator` alternative, which had been xterm's `lxterm`.
- **GTK and icons:** Devuan packages no Tokyo Night GTK theme, so GTK apps get dark Adwaita (built into GTK) and Papirus-Dark icons (`papirus-icon-theme`, about 23 MB on the ISO), set in `/etc/xdg/gtk-3.0` and `gtk-4.0` `settings.ini` and a GSettings override. A packaged Tokyo Night GTK theme would need a third-party source (DEC-026).
- **Not changed:** `/etc/issue` and `/etc/issue.net` still name Devuan (DEC-035). `/etc/motd`'s Devuan notice is kept as attribution.
- **History:** 2026-09-29 decided (Phase 4): the maintainer chose placeholders, CC-BY-SA-4.0 and Tokyo Night. 2026-09-30: the first ISO build failed the os-release check because of live-build's copy; the hook now restores the symlink.

### DEC-035 Console login greeting (`/etc/issue`)
- **Status:** Decided: option 1, keep Devuan's text
- **Problem:** the console login prompt, the first thing an installed Tekne shows after the LUKS prompt, reads "Devuan GNU/Linux excalibur". `/etc/issue` and `/etc/issue.net` are `base-files` conffiles, and dpkg can't divert a conffile, so SPEC §3.3's "`issue` via `dpkg-divert`" isn't possible.
- **Options:**
  1. Keep Devuan's text. The Phase 4 check is about logos, and this is text. Simplest.
  2. `tekne-branding` rewrites `/etc/issue` on first install, only if it's still Devuan's unmodified text. dpkg then treats it as a local change: a later `base-files` update to that file asks which version to keep (rare, but it happens at Devuan releases). This breaks Debian policy, which says packages don't edit other packages' conffiles.
  3. The installer points the `getty` lines in `/etc/inittab` at a Tekne issue file (`agetty --issue-file`). That covers installed systems only, and lives in the installer rather than a package.
- **Decision:** option 1 for v0.1. The Phase 4 check is about logos, and the greeting is text that also serves as attribution. Revisit if a Tekne `base-files` becomes worthwhile.
- **History:** 2026-09-29 opened (Phase 4). 2026-09-30: the maintainer chose option 1.

### DEC-036 Kernel from `excalibur-backports`
- **Status:** Decided
- **What:** Tekne's kernel is Devuan's `linux-image-amd64` from `excalibur-backports` (Debian's trixie-backports build; 7.1.13 when decided), not the stable 6.12 kernel. It's still the stock Devuan/Debian kernel, unpatched.
- **Why:** Tekne targets laptops, and the stable kernel wasn't enough for the development laptop (ASUS ROG Zephyrus G15, GA503RM). On 6.12, `hid-asus` failed to set up its internal keyboard (`Asus failed to request functions: -75`), after which the keyboard sent nothing, including at the LUKS prompt. 7.0 and 7.1 reworked that handshake; on 7.1.13 the keyboard, its Fn keys and its backlight all work.
- **How:**
  - `tekne-apt-sources` ships `/etc/apt/sources.list.d/tekne-backports.sources` (`Signed-By` Devuan's archive key) and `/etc/apt/preferences.d/tekne-backports.pref`, which pins only the kernel packages (`linux-image-*`, `linux-headers-*`, `linux-base-*`, `linux-binary-*`, `linux-modules-*`, `linux-kbuild-*`, `linux-compiler-*`, and the kernel's install helper `linux-base`) at 500. Backports is `NotAutomatic`, so nothing else comes from it unless asked for by name.
  - In the build, live-build installs the stable kernel before that source exists; the hook `0505-backports-kernel` then upgrades to the backports kernel and purges the stable one, so the image and installed systems carry exactly one kernel. It fails the build if that isn't the result.
  - If the hook can't download the kernel, it fetches the same files from `pkgmaster.devuan.org`, the master archive every mirror syncs from. A new kernel is what a lagging mirror is most likely to miss: `deb.devuan.org` is a round robin, and a mirror that hasn't synced answers 404. APT doesn't retry a 404, even with `Acquire::Retries`, and the resolver's cached answer sends a retry to the same mirror. Each fallback file must match the SHA256 for its pool path in the signed index, because APT doesn't hash-check a `.deb` it finds in its cache, and `--print-uris` gives only MD5.
  - `tests/smoke/install.py` checks installed systems run the backports kernel.
- **Trade-offs:** Debian's security team doesn't formally cover backports; the kernel team updates backports kernels, usually shortly after stable. A new kernel series arrives every few months, so there's more change than on stable; the QEMU install tests (including hibernate/resume) are the guard. Firmware stays at stable's versions.
- **Fallback:** removing the pin and reinstalling `linux-image-amd64` from stable is a package change only.
- **Archive transitions:** when Debian moves `trixie-backports` to a new kernel series, the archive can be inconsistent for a while. On 2026-10-03 to 05, `linux-image-amd64` 7.1.13 still depended on `linux-base-` and `linux-modules-7.1.13…`, which had already gone with the move to 7.2.6. `0505-backports-kernel` then fails, and so does every build, locally and in CI, until Debian finishes. CI run 37155495922 failed this way. Re-run once the archive is consistent. A new kernel series can also bring dependencies the pin doesn't cover: 7.2.6 pre-depends on `linux-base` 4.17, which only backports has, and stable's 4.12.1 blocked the upgrade until `linux-base` joined the pin. The build fails when that happens, and installed systems keep their old kernel, so after a series change check that `apt-get -s install linux-image-amd64` resolves.
- **NVIDIA:** `tekne-nvidia` gets its driver from NVIDIA's repository, not backports (DEC-041), so this pin covers only the kernel. Each new backports kernel must still build NVIDIA's DKMS module, which the build checks.
- **History:** 2026-09-30 decided by the maintainer, after the backports kernel fixed the development laptop's keyboard. 2026-10-03: the maintainer agreed to extend the pin to the NVIDIA driver packages for `tekne-nvidia` (DEC-041). It takes effect when that package is built (SPEC §9 Phase 13). 2026-10-05: that extension is withdrawn: backports' 550 driver doesn't build on 7.1, and DEC-041 now uses NVIDIA's repository. Recorded the 7.1.13 → 7.2.6 archive transition that broke builds. Same day: the maintainer added `linux-base` to the pin, after 7.2.6's pre-dependency on `linux-base` 4.17 failed every build (CI run 37155495922, second attempt). Same day: a mirror in the `deb.devuan.org` round robin (131.188.12.211) answered 404 for the new 7.2.6 packages, which the 19 others served, and failed CI run 37299153730. The maintainer chose the `pkgmaster.devuan.org` fallback in `0505-backports-kernel` over pointing the whole build at pkgmaster, which would change DEC-003 and load Devuan's master server. 2026-10-24 (0.3): that choice is reversed for the build's own mirrors (DEC-003, SPEC §9.6, W1). A lagging mirror's Debian part (a `tzdata` update, 404) and mid-sync security index broke every CI build for two days, which the kernel-only fallback couldn't cover. The kernel's backports source is `tekne-apt-sources`' own and still uses `deb.devuan.org`, so this hook and its fallback stay.

### DEC-037 Styled text boot and LUKS prompt
- **Status:** Decided
- **What:** the text console from GRUB to the login prompt, above all the LUKS passphrase screen, matches the desktop, without Plymouth (DEC-015):
  - **Palette:** `vt.default_red`/`grn`/`blu` on the kernel command line set the 16 console colours to Tokyo Night, with `#1a1b26` as the background. Installed systems get them from `tekne-branding`'s `/etc/default/grub.d/tekne-console.cfg`; the live ISO from `--bootappend-live` in `live-build/auto/config`. They also apply to console logins.
  - **Quiet:** `loglevel=3` keeps kernel errors that aren't ours to fix (ACPI BIOS table bugs, the absent PS/2 keyboard) off the screen; they stay in `dmesg`.
  - **Banner:** `tekne-branding` ships the initramfs script `init-premount/tekne-banner`. On `quiet` boots it clears the console, shows "T E K N E" centred, and leaves the cursor so that cryptroot's "Please unlock disk NAME:" prompt comes out centred below it. It sits before cryptroot rather than in the unlock path (no `keyscript`), so a failure can't stop the disk being unlocked. Without `quiet`, it does nothing, for debugging.
  - **Disk name:** new installs name the LUKS mapping `tekne`, so the prompt reads "Please unlock disk tekne:". Existing installs keep theirs.
- **Tested:** in QEMU, a satori UEFI+LUKS install migrated to Tekne shows the banner and centred prompt, and unlocks over the serial console with the banner in its initramfs.
- **History:** 2026-09-30 decided: the maintainer chose styled text over Plymouth.

### DEC-038 CI: GitHub Actions on a hosted runner
- **Status:** Decided
- **What:** `.github/workflows/build.yml` runs on pushes to `master`, version tags, pull requests and manual dispatch. Commits that only change Markdown or the license texts are skipped (`paths-ignore`); GitHub never applies path filters to tag pushes, so release tags always build. One job on GitHub's `ubuntu-24.04` runner (4 CPUs, 16 GB, KVM):
  1. Frees disk space (the build peaks around 15 GB) and enables KVM with GitHub's documented udev rule.
  2. Builds with `sudo CONTAINER_ENGINE=docker scripts/build.sh`, the same command as a local build, so CI uses the pinned build container and its checks (no-systemd, APT origins, kernel, os-release).
  3. Runs `tests/smoke/live-boot.py`, `tests/smoke/repo.py` (DEC-040), `tests/smoke/install.py` (all four cases, with hibernate/resume) `tests/smoke/upgrade.py` (the previous release upgraded to this build through apt, SPEC §8) and `tests/smoke/nvidia.py` (the opt-in NVIDIA packages installed and purged, DEC-041).
  4. Uploads the ISO, its checksum, the package manifest, `build-info.txt` and Tekne's `.deb`s as the `tekne-iso` artifact for 30 days; on failure, the build and serial logs instead.
- **Why:** GitHub already hosts the repository and the releases (DEC-020); the repository is public, so hosted runners and artifact storage cost nothing. Running the same scripts as a local build keeps one way to build and test.
- **Pinning:** actions are pinned by commit (`actions/checkout` v7.0.1, `actions/upload-artifact` v7.0.1), per the rule that every external build input is pinned. The runner image itself isn't pinnable; the build happens inside the digest-pinned container, so it only supplies Docker, QEMU and OVMF.
- **Not covered:** real hardware (docs/testing.md). Until 2026-10-02 `tests/smoke/upgrade.py` wasn't either, because it needed an install kept from an earlier build; it now starts from the previous release's ISO.
- **History:** 2026-09-30 proposed (Phase 5). 2026-10-01: the first run on `master` was green (run 36802153183); the maintainer confirmed the design and asked for docs-only commits to skip the build. 2026-10-02: added `repo.py`, and the `.deb`s to the artifact, for DEC-040. Same day (SPEC §8 Phase 9): added `upgrade.py`, from the previous release. 2026-10-05 (SPEC §9 Phase 13): added `nvidia.py`.

### DEC-039 Releases created by CI from a tested tag
- **Status:** Decided
- **What:** pushing a `v*` tag makes CI create the release, so the files on GitHub Releases are exactly the ones its tests passed on. The steps are in [docs/building.md](docs/building.md), "Release"; the checks are in `scripts/ci-release.sh`, which can be dry-run locally (`DRY_RUN=1`).
- **Design:** a second job, `release`, in `.github/workflows/build.yml`:
  - It runs only for `v*` tags, and only after `build-and-test` passes.
  - Only this job gets `permissions: contents: write`. The build job stays read-only, so the 30-minute build with root never holds a token that can write to the repository.
  - It downloads the `tekne-iso` artifact with `actions/download-artifact`, pinned by commit (v8.0.1, `3e5f45b2cfb9172054b4087a40e8e0b5a5461e7c`), and creates the release with the runner's `gh`, using the job's own token.
  - **Checks before uploading:** `build-info.txt` must show the tag's version (e.g. `0.1` for `v0.1`) and `git_dirty: no`, which proves it was a clean build of the tag; the ISO's `.sha256` must verify; every file must be under GitHub's 2 GiB limit (DEC-020); and CHANGELOG.md must have a section for the version, which becomes the release notes. Any failure stops the release.
  - **Files:** the ISO, its `.sha256`, the package manifest, `build-info.txt`, and Tekne's `.deb`s apart from `tekne-installer` (DEC-040), each checked against the SHA-256 that `build-info.txt` records for it.
  - **Draft first:** the release is created as a draft, so a person reads it and presses "Publish". Tags with a `-` (e.g. `v0.1-rc2`) are marked as pre-releases.
- **Why:** removes the download-and-reupload of a 2 GB file by hand; ties every release to a green test run; keeps a human decision before anything is public.
- **Alternatives:** keep the manual steps; or publish without a draft, which is fully automatic but leaves no review before a release is public.
- **History:** 2026-10-01 proposed (Phase 6), at the maintainer's request. Same day, decided by the maintainer and implemented as the `release` job and `scripts/ci-release.sh`. 2026-10-02: releases also carry the `.deb`s that Tekne's APT repository is built from (DEC-040).

### DEC-040 Tekne APT repository on GitHub Pages
- **Status:** Decided. Built in Phase 8 (SPEC §8); first published with 0.2-rc1, and in use since Tekne 0.2 (2026-10-03).
- **What:** from 0.2, installed systems get Tekne's own packages with `apt update && apt upgrade`, from a signed APT repository at `https://graewolf.github.io/tekne/apt/`. It amends DEC-006, which deferred a hosted repository until after v0.1. Tekne's packages are still built in this repository and baked into the ISO.
- **Why:** in 0.1, `tekne-*` updates reach an installed system only if its user builds them from this repository (DEC-006). That works for the maintainer only, so fixes to the firewall, pins or session wait until each user rebuilds.
- **Rules:** the repository is held to DEC-026 as if it were a third party:
  - `tekne-apt-sources` ships its public key, checked against `keys/SHA256SUMS`.
  - Its `.sources` entry uses `Signed-By` with that key alone.
  - An `/etc/apt/preferences.d/` pin, `tekne.pref`, limits it to `tekne-*` packages. Everything else from it gets priority -1. The pin matches the repository's signed `Origin: Tekne` (`o=Tekne`) rather than its host name, so the tests can serve the repository from anywhere and still exercise the shipped pin.
  - It carries `tekne-apt-sources`, `tekne-branding`, `tekne-config` and `tekne-desktop`. `tekne-installer` belongs only in the live image, and Devuan packages are never mirrored. From 0.3 it also carries `tekne-nvidia-repo` and `tekne-nvidia` (DEC-041), which are published but not in the ISO, and from 0.4 `tekne-neovim` (DEC-050), which is in both.
- **Hosting:** GitHub Pages for this repository, next to the releases (DEC-020). The four packages total about 350 KB per release. Installed systems contact GitHub on `apt update`, as they already do for XLibre's repository. The URL is written into every installed system, so moving it later needs a `tekne-apt-sources` update that runs while the old URL still answers.
- **Suites** (one `main` component each):
  - `excalibur`: releases. `tekne-apt-sources` points here.
  - `excalibur-rc`: pre-releases and releases, so a system that follows it also gets finals. A tester switches to it by editing the suite in `/etc/apt/sources.list.d/tekne.sources`.
  - Dev builds are never published. Dogfooding between candidates still uses `scripts/build.sh --packages-only` (DEC-032).
- **Signing key:** a dedicated Ed25519 repository key, not anyone's personal key.
  - The primary key is certify-only. It's kept offline by the maintainer and never on a machine or service that CI can reach.
  - A signing subkey with a one-year expiry is the only key CI holds. It's a secret of a GitHub Actions environment, `repo-publish`, that needs the maintainer's approval to run. Only the `sign` job of `.github/workflows/publish-repo.yml` uses that environment. This is the same split as DEC-039's write token.
  - **The key** (created 2026-10-02): `packages/tekne-apt-sources/keys/tekne.gpg`, with its checksum in `keys/SHA256SUMS`.
    - Primary: `2401BB7742E09C29AA41B29441BEF97FD11D7B37` (Ed25519, certify only, no expiry).
    - Signing subkey: `82C321645DE72C0575A968AC64CE1E0BA73FF9F4` (Ed25519, expires 2027-10-02, so it must be rotated before then).
    - Revoked: `0565CDB56C65979D951C3E5608DEE513068CADDB`, the first signing subkey. It was exposed before it signed anything (History, 2026-10-02).
    - The primary key's passphrase-protected backup and its revocation certificate are on a USB stick the maintainer keeps offline. No copy is on the development laptop.
  - **Rotation** (steps in docs/building.md, checked by `tests/key-rotation.sh` on every build): before the subkey expires, the maintainer adds a new one with the offline primary. A `tekne-apt-sources` update carrying the new public key is published while the old subkey still signs, and the CI secret is swapped after that. The steps go in `docs/building.md`.
- **Publishing:**
  - DEC-039's `release` job also attaches the four `.deb`s to the draft release, so they're files that passed CI's tests, and `build-info.txt` records their checksums.
  - `.github/workflows/publish-repo.yml` runs when a person publishes a release (`release: published`), or by hand (for example after a key rotation). Pushes, tags and drafts never change the repository.
  - Its `sign` job (`scripts/ci-publish-repo.sh`) rebuilds both suites from the published releases' `.deb`s: the newest release for `excalibur`, and the newest release or pre-release for `excalibur-rc`, both by Debian version order. Releases without `.deb`s (from before 0.2) are skipped, and a suite with no release is published empty. It refuses any `.deb` whose checksum or version differs from that release's `build-info.txt`, or a build-info from a dirty tree. It finds each `.deb` by its contents rather than its file name, because GitHub may rename release assets with special characters (versions like `0.2~rc1` contain a `~`).
  - It builds and signs the repository in the build container with `scripts/build-repo.sh` (`apt-ftparchive`, `gpg`), the same script and tools that make every build's test repository. The signatures must verify against `keys/tekne.gpg`, or nothing is published, so a wrong CI secret can't reach users.
  - A separate `deploy` job deploys GitHub Pages: `actions/deploy-pages` needs GitHub's own `github-pages` environment, and a job has only one environment. That job never sees the key. GitHub's default `github-pages` environment allows only `master`, but a release's run is on its tag, so the environment also allows tags `v*` (added 2026-10-02, before the first publish).
  - The site is derived entirely from published releases and keeps no state of its own. Older versions stay downloadable as release assets.
- **Build isolation:** the build hook `0500-tekne-desktop` runs `apt-get update` with `tekne-apt-sources`'s files in place, and live-build runs it again after all hooks (`chroot_archives remove`), so a hook can't simply disable the source. Without isolation, a build would also fail outright while the repository doesn't exist yet (a 404 is an apt error).
  - `live-build/config/apt/apt.conf` sends the repository's host through a proxy that isn't there. live-build installs that file for every chroot stage and removes it before the image is made. apt-get update then warns "Failed to fetch" and carries on, since a network failure is only a warning.
  - `0510-check-apt-origins` fails the build if any index came from the Tekne repository, or if the `tekne-*` packages don't all have one version. `scripts/build-in-container.sh` checks the image's indexes after `lb build` too.
- **Tests:** every full build also writes `out/test-repo/`: the same layout made by `build-repo.sh`, signed with a throwaway key made for that build, plus a decoy `base-files 99:0` and a second throwaway key. `tests/smoke/repo.py` serves it to the live ISO in QEMU, with the shipped `.sources` (only URL and key swapped) and pin. apt must accept it only with the right key, refuse a `.deb` with one byte changed, and keep the decoy at -1.
- **From 0.1:** a 0.1 system has no Tekne source, so it joins once by installing 0.2's `tekne-apt-sources` `.deb` from the release page. After that, `apt upgrade` brings the rest. CI's upgrade test (SPEC §8, Phase 9) runs this path from the 0.1 ISO until 0.2 is out.
- **Alternatives:**
  - Sign `InRelease` locally with the offline key, with CI only uploading. That keeps the key off GitHub entirely, but every release needs a manual signing step.
  - A domain of the maintainer's own pointed at Pages, so the hosting could move without touching installed systems. Not wanted for now.
- **History:** 2026-10-01 proposed (SPEC §8) and decided by the maintainer: a CI-held signing subkey behind an approval gate, the `github.io` address, and a pre-release suite. 2026-10-02: the maintainer created the key, moved the primary key offline, and set up the `repo-publish` environment, its secrets and Pages; the fingerprints are recorded above. Same day, the first signing subkey (`0565…`) was exposed: a terminal read in a Claude Code session returned its passphrase-protected private block into the session transcript. It had signed nothing, and nothing trusted it yet. The maintainer revoked it (reason: compromised), added `82C3…` from the offline primary, changed the passphrase on all keys, and replaced both CI secrets. This was a first run of the rotation steps. Same day (Phase 8): implemented, with the pin on `o=Tekne`, the build isolation through `config/apt/apt.conf`, and publishing split into `sign` and `deploy` jobs. 2026-10-03: 0.2-rc1 and then 0.2 published; GitHub renamed the rc's `.deb` assets (`~` to `.`), as anticipated. The development laptop moved from 0.1 through both with apt. Same day: the maintainer agreed SPEC §9 (0.3), which adds `tekne-nvidia` to the repository (DEC-041). 2026-10-05: and `tekne-nvidia-repo` (DEC-041's redesign). 2026-12-05: and `tekne-neovim` (DEC-050), published only from the releases that have it, like the NVIDIA packages, so 0.3 still counts for the `excalibur` suite.

### DEC-041 NVIDIA proprietary driver: opt-in, from NVIDIA's repository
- **Status:** Decided. Redesigned on 2026-10-05 after the Phase 11 spike (SPEC §9; its findings: `git show 94c319e:spike/phase11/README.md`). Built in SPEC §9 Phase 13.
- **What:** two opt-in packages, published in Tekne's repository (DEC-040), neither in the ISO nor installed by default:
  - `tekne-nvidia-repo` adds NVIDIA's Debian 13 repository: its source, its key and an APT pin, held to DEC-026's rules.
  - `tekne-nvidia` then installs NVIDIA's driver from that repository and adds what Tekne needs on top.
  - Users run `sudo apt install tekne-nvidia-repo`, then `sudo apt update && sudo apt install tekne-nvidia`. `sudo tekne-nvidia-remove` returns to `nouveau`.
- **Why:**
  - The development laptop's discrete GPU (RTX 3060, Ampere) runs on `nouveau`.
  - Devuan's only driver, 550.163.01, doesn't build for Tekne's kernel. The backports package (`-4~bpo13+1`) supports kernels up to 6.17, and Tekne runs 7.1 (DEC-036). Debian's fixes for 6.19 and 7.0 (`-5`, `-5.1`) are only in sid and forky.
  - Installing the driver pulls in DKMS, a compiler and kernel headers, 33 packages from NVIDIA plus the compiler toolchain. That's too much for an ISO already at 1.85 GiB of GitHub's 2 GiB limit (DEC-020), and the installer needs no network (DEC-006).
- **Source:** `https://developer.download.nvidia.com/compute/cuda/repos/debian13/x86_64/`, a flat repository (`Suites: /`) with `Origin: NVIDIA`. 615.71.09 when decided.
  - **Key:** signed by `0218 2E60 104F CDC2 6EAE 1B85 97A5 D4CB 8793 F200` ("Kitmaker (Debian 13 Trixie)"), pinned by checksum.
  - **Pin:** admits only the driver's six source packages: `nvidia-graphics-drivers`, `nvidia-kmod-open`, `nvidia-modprobe`, `egl-wayland2`, `egl-x11` and `nvidia-egl-gbm`. It blocks `cuda-*` (which `cuda-drivers` shares a source package with) and puts everything else at -1, including NVIDIA's `nvidia-driver-pinning-*`, which would add its own pin.
  - **Open kernel modules only.** From 615, `nvidia-kernel-dkms` is a transitional package for `nvidia-kernel-open-dkms`, so `tekne-nvidia` supports Turing (GTX 16xx, RTX 20xx) and newer GPUs.
  - Installed with `--no-install-recommends` semantics: no `nvidia-persistenced` (it keeps the GPU initialised, so it never powers off), no `nvidia-settings`. `nvidia-powerd` is a hard dependency but ships only a systemd unit, so nothing starts it on Tekne. It's the optional Dynamic Boost daemon.
- **Design:**
  - **Suspend and hibernate need no hook.** NVIDIA's own `/etc/modprobe.d/nvidia.conf` sets `NVreg_UseKernelSuspendNotifiers=1`, `NVreg_PreserveVideoMemoryAllocations=1`, `NVreg_TemporaryFilePath=/var/tmp` and S0ix support, so the kernel saves video memory itself, with no `nvidia-sleep.sh` and no service.
  - **No hybrid sleep.** When a hibernation returns without a fresh boot (a hybrid sleep that wakes from memory, or a hibernation the kernel abandons), the driver stays broken until the next power-off: its PM notifier warns (`nv.c` 4688, 4738, 4981, 5036), every later suspend and hibernate fails with "PM hibernate notifier failed: 0x11", and reboot and poweroff hang. A plain hibernation powers off, so the driver starts fresh when it resumes. `tekne-nvidia` ships `/etc/elogind/sleep.conf.d/tekne-nvidia.conf` with `AllowHybridSleep=no`; elogind then reports hybrid sleep as unavailable, and UPower's critical-battery action falls back to a plain hibernation (DEC-017). A report for NVIDIA's open-gpu-kernel-modules is drafted but not posted yet (SPEC §9.6, V2).
  - **Modprobe options** (`tekne-nvidia`): `NVreg_DynamicPowerManagement=0x02`, so the idle GPU powers off, and `nvidia-drm` `modeset=1`.
  - **udev:** NVIDIA's `60-nvidia.rules` enables runtime power management for the GPU but not for its HDMI audio function, which must suspend too before the GPU can power off. `tekne-nvidia` adds that rule.
  - **TLP, on AC too (from 0.4):** TLP's `RUNTIME_PM_ON_AC=on` turns runtime power management off for every PCI device when plugged in, and reapplies it at boot, on every power-source change, on resume and on `tlp start`, so only TLP's own configuration can change it. Its driver denylist can't single out the GPU's audio function, which shares `snd_hda_intel` with other audio. So `tekne-nvidia`'s postinst runs `/usr/libexec/tekne/tekne-nvidia-tlp`, which lists every PCI function with NVIDIA's vendor ID (`0x10de`) in `/etc/tlp.d/50-tekne-nvidia.conf` as `RUNTIME_PM_ENABLE+="01:00.0 01:00.1"` (the addresses read from sysfs, DEC-047). TLP then keeps them on automatic power management on AC and on battery. Without an NVIDIA device it writes nothing. The file is rewritten on every upgrade (`sudo dpkg-reconfigure tekne-nvidia` reruns it) and removed with the package. A `RUNTIME_PM_ENABLE` the user sets in `/etc/tlp.conf` replaces it.
  - **`tekne-nvidia-remove`** removes it all, back to `nouveau`. It purges both packages and everything built from the driver's six source packages by name. `apt purge --autoremove tekne-nvidia` would leave most of the driver: GTK 4 needs `libvulkan1`, which recommends `mesa-vulkan-drivers | vulkan-icd`, and apt's autoremover keeps every installed provider of a recommended virtual package, so NVIDIA's Vulkan driver, and through it the rest, stays (found by `tests/smoke/nvidia.py`).
  - **`tekne-prime-run CMD`** runs a program on the NVIDIA GPU (PRIME render offload). X stays on the integrated GPU, so a missing or broken module costs offload, not the desktop.
  - **Every build compiles NVIDIA's open module against the kernel the ISO ships.** The source is NVIDIA's `nvidia-kernel-open-dkms`, verified by the repository's signature with the pinned key. A backports kernel that breaks the driver can't reach a release unnoticed.
  - **The installer** prints a hint when it sees an NVIDIA GPU, but doesn't install the driver.
- **Found by the spike, decided separately:**
  - NVIDIA registers its GPU as needing a VT switch on every suspend (`pm_vt_switch_required`). Under seatd, X sometimes never got its seat back, which led to DEC-045.
  - Deep s0i3 sleep reboots the ASUS keyboard's controller, which led to DEC-044.
- **Known limitations:**
  - **Outputs wired to the NVIDIA GPU don't work.** On the development laptop that's the HDMI port. X loads NVIDIA's DDX, but it fails with "Failed to acquire modesetting permission" under seatd, elogind, and X running as root, so there's no NVIDIA X screen and no reverse PRIME. XLibre's `modesetting` DDX over `nvidia-drm` drove the outputs on a desktop in a trial (History, 2026-10-22), where the NVIDIA GPU was the only one. On the laptop, 0.4's Phase 18 found no working version: HDMI shows no picture through `modesetting` either, and the idle GPU never powers off while X drives `nvidia-drm` (History, 2026-11-14). So `tekne-nvidia` keeps NVIDIA's DDX and its snippets as in 0.3. Through the laptop's GPU MUX, with the NVIDIA GPU driving every screen, HDMI does work with a workaround (History, 2026-11-26); DEC-048 plans that as an opt-in mode (Phase 24).
- **Alternatives:** Devuan's 550 from `excalibur-backports`, decided on 2026-10-03, which doesn't build for Tekne's kernel. Rebuilding Debian's `-5.1` for Excalibur and publishing it in Tekne's repository, which would make Tekne responsible for a non-Tekne package and its kernel compatibility.
- **History:** 2026-10-03 decided by the maintainer with SPEC §9 (Q1: backports). 2026-10-05: redesigned after the Phase 11 spike. Backports' 550 failed to build on 7.1 (`in_irq`, `vma->__vm_flags`). NVIDIA's 615 from its own repository built, and offload, idle power-off on battery, suspend and hibernate worked on the laptop with XLibre (DEC-027). The maintainer chose NVIDIA's repository under DEC-026, enabled by an opt-in `tekne-nvidia-repo` package; no sleep hook; the AC power limitation accepted; and HDMI not blocking 0.3. 2026-10-21: the root-X test moves to 0.4, on the maintainer's desktop (RTX 4060 Ti driving its monitors), where outputs on the NVIDIA GPU are the only outputs (SPEC §10). 2026-10-23 (0.3-rc5): hybrid sleep turned off with the driver, decided by the maintainer (SPEC §9.6, V1). On 0.3-rc4 (kernel 7.2.9, driver 615.71.10), a hybrid sleep at critical battery on 2026-10-20 and one by hand on 2026-10-23 left the driver broken; a plain hibernation from a fresh boot still worked, with suspend working afterwards. 2026-10-22: on the maintainer's desktop (RTX 4060 Ti driving its monitors, NVIDIA 615.71.10, `nvidia-drm` modeset=Y, `nouveau` blacklisted), X running as root (`needs_root_rights=yes`) still failed with "Failed to acquire modesetting permission", so it isn't a permissions problem, and root X as an exception to DEC-045 is a dead end. Rootless X with XLibre's `modesetting` DDX over `nvidia-drm` drove both monitors (2560×1440 and 1920×1080), and suspend and hibernate resumed the session. It was packaged on the desktop's branch (`desktop/phase17-root-x`): `/etc/X11/xorg.conf.d/00-tekne-nvidia-modesetting.conf` (`MatchDriver "nvidia-drm"`, `Driver "modesetting"`), with dpkg diversions of the snippets that set `Driver "nvidia"` or a `ModulePath` for `glxserver_nvidia` (`10-nvidia-debian.conf` and `10-nvidia-modules-debian.conf` from `xserver-xlibre-common`, `nvidia-drm-outputclass.conf` from NVIDIA's packages). 2026-11-06: the desktop was dropped (SPEC §10), so that branch isn't merged. The laptop's HDMI port through the same path is Phase 18; on the laptop, X would hold the GPU open for the whole session, so the phase checks idle power-off and offload before it lands. The GPU powering off on AC (below) is Phase 20. 2026-11-10 to 2026-11-14 (Phase 18): six trials by hand on the laptop (NVIDIA 620.70.06, kernel 7.2.11, XLibre 25.2.2), none of them packaged, and Phase 18 doesn't land, decided by the maintainer. (1) The `modesetting` snippet in `/etc/X11/xorg.conf.d` changed nothing: X reads `/usr/share/X11/xorg.conf.d` first. (2) In `/usr/share`, X tried the driver of every matching OutputClass, not only the first: `modesetting` took the NVIDIA GPU as a GPU screen, NVIDIA's DDX loaded on the same device and failed as usual, and then `modesetting` failed `drmSetMaster` ("Permission denied") and X didn't start. (3) With both snippets that set `Driver "nvidia"` diverted, X's autoconfiguration still matched NVIDIA's DDX by PCI vendor and failed the same way; the desktop didn't hit this because its NVIDIA GPU was the primary device. (4) With NVIDIA's DDX itself (`nvidia_drv.so`) diverted, X started with `modesetting` on both GPUs, two providers and the HDMI connector, the desktop on the AMD GPU and offload working, so offload doesn't need NVIDIA's DDX. But the idle GPU stayed `active` on battery, with only X holding it open; in 0.3, X also holds it open and it powers off. (5) An OutputClass with only `Option "AccelMethod" "none"` crashed XLibre (signal 11 in `xf86BusProbe`), apparently because it names no driver or module. (6) The same with `Driver "modesetting"` started: no glamor on the NVIDIA GPU, which became a sink-only provider, but it still stayed `active` on battery. With a monitor plugged in, `xrandr --output HDMI-1-1 --auto` failed in both (4) and (6) ("Configure crtc 4 failed"; X: "failed to set mode: No such file or directory"), at 2560×1440 and at 1920×1080, and the kernel log said nothing. HDMI on the laptop stays a known limitation. Left untried: the kernel's DRM debug log on a failed mode set, and an opt-in HDMI mode that keeps the GPU on while it's used. 2026-11-14 to 2026-11-26 (Phase 20): the GPU now powers off on AC, decided by the maintainer: `tekne-nvidia` lists the GPU's functions in TLP's `RUNTIME_PM_ENABLE`, generated by its postinst (Design, TLP). A by-hand trial on the laptop with the same setting kept both functions `auto` and `suspended` on AC, with offload waking the GPU and the GPU off again 22 s later. The phase was interrupted by lockups when the laptop was plugged in after a while on battery, which turned out to be the system SSD's M.2 slot, not this change: its PCIe link had logged correctable errors on AC since at least 2026-10-10, and they happened with TLP held in battery mode too; moving the SSD to the laptop's other slot ended them. 2026-11-26: a trial by hand of the laptop's GPU MUX, asked for by the maintainer after reading asus-linux.org (which has no HDMI recipe, but documents ASUS's MUX). The laptop has one: `gpu_mux_mode` in `/sys/class/firmware-attributes/asus-armoury/attributes` (and `/sys/devices/platform/asus-nb-wmi`), `1` (hybrid) by default; `0` routes the panel to the NVIDIA GPU at the next boot, which has its own connector for it (`eDP`) next to `HDMI-A-1`. With NVIDIA's DDX diverted (as in Phase 18's trial 4) and the MUX at `0`, the NVIDIA GPU is the boot GPU and X's main screen through `modesetting`, with glamor on it; the desktop renders on it, the backlight is `nvidia_0`, the AMD GPU is a secondary GPU, and the NVIDIA GPU is `active` all the time. An HDMI monitor is detected, and a mode is set without errors. But it shows a picture only when it starts at the desktop's top-left corner, as a mirror of the panel; right of the panel or below it, it shows only the pointer, although X's own copy of that area holds the bar and the wallpaper. This stays the same with TearFree off, with glamor off (ShadowFB), and with atomic mode setting (with which the picture appears at first, then goes blank). A rotated output, which `modesetting` gives its own buffer starting at its top-left corner, shows its picture, so the NVIDIA GPU fails to show an output from partway into a shared buffer. The workaround that keeps it upright and sharp: `xrandr --output HDMI-1 --transform 1,0,0.1,0,1,0,0,0,1 --filter nearest`, a tenth-of-a-pixel shift that gives the output its own buffer (with glamor and without; `xrandr` then reports it 2561 pixels wide). Until Phase 24, the laptop goes back to hybrid mode and 0.3's setup (SPEC §10.8, M5).

### DEC-042 Autologin after LUKS
- **Status:** Decided
- **What:** on encrypted installs, tty1 logs the user in after the LUKS passphrase and starts the X session, so one passphrase reaches the desktop. Only the first login of each boot is automatic: after a logout or an X crash, tty1 asks for the password. Plain installs keep the password login (DEC-014). The lock screen, `sudo` and the other ttys always ask for the password.
- **How:**
  - `/etc/inittab` isn't a conffile: `sysvinit-core`'s postinst generates it, and the installer already rewrites it. For new installs, the installer asks whether to log in automatically when LUKS is chosen. Both it and existing installs use `tekne-autologin on|off` (`tekne-config`), which refuses unless `/` is on dm-crypt. It runs tty1's getty through `/usr/libexec/tekne/tekne-autologin-getty USER`, which passes `--autologin USER` only if `/run/tekne-autologin` doesn't exist yet, and creates it. `/run` is cleared at every boot and kept by hibernation, so the automatic login is once per boot. Package scripts never edit inittab, so a line from 0.3-rc1 or rc2 (`getty --autologin USER`, every login) stays until `tekne-autologin on` is run again; `tekne-autologin status` says so.
  - `tekne-startx.sh` no longer uses `exec startx`. If the X session ends within 15 seconds, whatever `startx` returns, it leaves a marker holding the boot ID in `~/.cache/tekne/` and stays on a console shell, so a broken X can't loop through autologin. The status alone isn't enough: `xinit` reports success when the session client fails. A normal logout still logs out, and tty1 then asks for the password. `startx`'s output, which holds X's own error messages, goes to `~/.local/state/tekne/startx.log` (the previous one kept as `.old`).
  - The keyring starts locked and asks for the password once per session (DEC-030). On new installs, the installer creates it from the login password, because PAM never sees one under autologin.
  - `xss-lock` locks before suspend and hibernate, so resuming still needs the password.
- **Not changed:** the console greeting stays Devuan's (DEC-035).
- **History:** 2026-10-03 decided by the maintainer with SPEC §9 (Q2: one keyring prompt; Q4: no change to DEC-035). 2026-10-05 (Phase 14): the restart-loop guard counts any session shorter than 15 seconds as a failure, not only a non-zero status, and keeps its marker in `~/.cache/tekne/` (elogind removes `/run/user/UID` at logout, which is when the respawned autologin needs it). Same day, approved by the maintainer: the installer's question defaults to yes, and the installer creates the `login` keyring from the login password (DEC-030). 2026-10-18 (0.3-rc3): automatic login only once per boot, and `startx`'s output kept in a log, decided by the maintainer (SPEC §9.6, T1–T2). On 0.3-rc2, XLibre aborted (signal 6) when giving up the seat for a suspend, and tty1's autologin started a new X straight away, in the middle of the suspend. That X came up unlocked, since the lock screen had died with the old one. The second time, the kernel's switch to its suspend console (`vt_move_to_console`, needed with NVIDIA's driver) waited forever for the half-started X. Every later suspend queued behind it, and the laptop stayed awake with the lid closed until the battery died.

### DEC-043 Symbols font: vendored Nerd Fonts "Symbols Only"
- **Status:** Decided
- **What:** `tekne-config` ships Nerd Fonts' "Symbols Only" font, from an upstream release pinned by SHA-256 and checked when the package is built. A fontconfig fallback makes its symbols available after JetBrains Mono, in polybar and alacritty alike. polybar's right-hand modules use its icons instead of text.
- **Why:** neither Devuan nor Debian packages Nerd Fonts. The packaged `fonts-font-awesome` (4.7) and `fonts-material-design-icons-iconfont` cover the bar but not the wider set that terminal tools use.
- **License:** MIT, with the bundled icon sets under their own permissive licences. All are recorded in `tekne-config`'s `debian/copyright`. The font isn't Tekne's artwork, so it stays out of `branding/` (DEC-034).
- **Updating:** change the version and checksum in one commit, and note it in CHANGELOG.md, as for DEC-031's pins.
- **History:** 2026-10-03 decided by the maintainer with SPEC §9 (Q3).

### DEC-044 Hardware quirks
- **Status:** Decided
- **What:** workarounds for specific hardware ship in `tekne-config`. Each is matched to the exact device it fixes, so it does nothing on other machines. Each is listed here, and reported to the upstream project that should fix it, so it can be removed once the fix arrives.
- **Why:** Tekne targets laptops, and some laptop hardware misbehaves in ways Devuan doesn't handle yet. A device-matched workaround in a package is safer than one in the docs that users have to apply by hand, and it's removable.
- **Quirks:**
  - **ASUS N-KEY keyboard (ITE 8910, USB `0b05:19b6`) after deep sleep.** When the platform reaches s0i3, the keyboard's controller reboots: its backlight flashes white, and its keys stay dead after resume. USB resumes it as if nothing happened, so `hid-asus` never redoes its setup handshake. `usbcore`'s `RESET_RESUME` quirk doesn't help, and it froze X's input on resume. A full re-probe of the USB device does help. An elogind hook in `/usr/libexec/system-sleep/` unbinds and rebinds any `0b05:19b6` device after every resume. It adds about 1–2 s, and does nothing if no such device exists. Seen on the development laptop (ASUS ROG Zephyrus G15 GA503RM, kernel 7.1.13) once the NVIDIA driver let it reach s0i3 (DEC-041); it held across 7 suspends and hibernates in the Phase 11 spike. Still present on kernel 7.2.6: with the hook disabled, one deep suspend lost the keyboard again. Reported on 2026-10-05 to the HID maintainers (Jiri Kosina, Benjamin Tissoires) and linux-input@vger.kernel.org: <https://lore.kernel.org/linux-input/rQapwEI4uC2r3hcuO9O69NMtw_9aQCNR3ilmC4AEhjknqM5Q1APnPeR9z-rRrlUEgtzYVvEj0gHQlUkDYsUykFl-cIGCEhUVK5OFEcQfui8=@protonmail.com/T/#u>. Remove the hook once a fixed `hid-asus` reaches Tekne's kernel.
  - **The i8042 keyboard port wakes the laptop with every battery report (from 0.4).** On the same laptop the internal keyboard is the USB one above, so the legacy i8042 keyboard port (`serio0`, "i8042 KBD port") has no keyboard. But the firmware raises that port's interrupt (IRQ 1) along with its ACPI event each time the battery drops by 1%, and the port is allowed to wake the system, so with the lid closed the laptop woke about every 30 minutes (DEC-046). An elogind hook in `/usr/libexec/system-sleep/` (`tekne-asus-i8042-wake`) turns off the i8042 keyboard port's `power/wakeup` before every sleep, only when a `0b05:19b6` USB device exists. The USB keyboard, the lid and the power button still wake the laptop, and a machine with a real i8042 keyboard keeps waking from it. Found and tested on 2026-11-27 (SPEC §10.7, Phase 21). Not reported upstream, decided by the maintainer (2026-11-30); remove the hook if a kernel update ever handles it.
- **History:** 2026-10-05 decided by the maintainer after the Phase 11 spike (SPEC §9). Same day: shipped in `tekne-config` (SPEC §9 Phase 12), rechecked on 7.2.6, and reported upstream. 2026-11-27 (Phase 21): the i8042 keyboard port's wakeup added, decided by the maintainer. 2026-11-30: the maintainer chose not to report that one upstream, an exception to the rule above.

### DEC-045 X uses libseat's logind backend
- **Status:** Decided
- **What:** `tekne-startx.sh` exports `LIBSEAT_BACKEND=logind` before `startx`, so XLibre takes its seat (DRM and input devices, and session switching) from elogind instead of seatd. This applies to every Tekne install, live and installed.
- **Why:**
  - XLibre opens devices through libseat. libseat prefers seatd when its daemon runs, and `seatd` is installed because XLibre needs `libseat1`, which depends on `seatd | logind`, and apt picks the first alternative.
  - The NVIDIA driver registers its GPU as needing a VT switch on every suspend and hibernate (`pm_vt_switch_required` in `nv-pci.c`), so the kernel moves to its suspend console and back, and X's seat is disabled and re-enabled each time.
  - Under seatd, 2 of 4 hibernates in the Phase 11 spike resumed with X's seat still disabled. The console was back on X's VT, but X logged `Disabling seat` and nothing after, and ignored every keyboard. Only a forced power-off recovered.
  - With the logind backend, 5 of 5 resumes worked: 3 hibernates and 2 suspends.
  - Tekne already runs elogind for sessions (DEC-014, SPEC §3.1), so this removes a second seat manager from X's path rather than adding a component.
- **Rootless everywhere:** `tekne-config` adds `needs_root_rights=no` to `/etc/X11/Xwrapper.config`, unless the file already sets `needs_root_rights`, so X always runs as the user and takes its seat as above. Without it, `Xorg.wrap`'s default (`auto`) runs X as root when there's no KMS device: the `fbdev` fallback (DEC-025), with `nomodeset` or a blacklisted `nouveau`. The file isn't a conffile, and `xserver-xlibre-legacy`'s postinst rewrites only its `allowed_users=` line, so the setting survives its upgrades; `tekne-config`'s prerm removes only its own two lines. A temporary `needs_root_rights=yes` (DEC-041's root-X test) is an edit of that line.
- **Scope:** VT switches also happen without NVIDIA, for example `Ctrl+Alt+F2` and back, so this is the default for all installs, not only NVIDIA ones. `seatd` stays installed, though X no longer uses it. elogind also satisfies `libseat1`'s dependency (`logind`), so dropping seatd is possible later. A user's own `~/.xserverrc` or `~/.xinitrc` still wins.
- **Testing:** `tests/smoke/live-boot.py` checks that X logs "Seat opened with backend 'logind'" and runs as the live user, also from "safe graphics" on `fbdev`; `installed-checks.sh` checks the `Xwrapper.config` line. `install.py` checks the log line too `tests/smoke/install.py` in its LUKS cases, where autologin starts X on tty1 (DEC-042). Their hibernate/resume checks cover the switch back, with X running in those cases.
- **Not fixed by it:** NVIDIA's DDX can't get modesetting permission, rootless or as root (DEC-041).
- **History:** 2026-10-05 decided by the maintainer after the Phase 11 spike (SPEC §9), where `~/.xserverrc` set the variable for testing. 2026-10-06 (Phase 14): Testing corrected. Installed systems ran no X during the tests until autologin, so the log check was only in the live session. 2026-10-21 (0.3-rc4): rootless everywhere, chosen by the maintainer (Q4 a) after CI's "safe graphics" run found X running as root on `fbdev`, and so did the maintainer's desktop with `nouveau` blacklisted. In QEMU, rootless X on `fbdev` took its seat from elogind and started the desktop. 2026-11-06: "Not fixed by it" updated with DEC-041's root-X result.

### DEC-046 AC adapters don't wake the system
- **Status:** Decided
- **What:** before every suspend or hibernate, an elogind hook in `tekne-config` (`/usr/libexec/system-sleep/tekne-no-ac-wake`) turns off wakeup for every AC adapter (`power_supply` of type `Mains`). The lid, keyboard and power button still wake the system. Applies to all hardware.
- **Why:** the kernel lets an AC adapter wake the system on every "AC changed" ACPI notification, and the development laptop's firmware (ASUS ROG Zephyrus G15) sends those on battery with nothing plugged in or out: 23 in one day. With the lid closed, each one fully resumed the laptop, and elogind suspended it again about 25 s later. On 2026-10-15 this looped every ~30 s until the battery died and the session was lost. Waking because a charger was plugged in isn't wanted on any laptop, so this isn't a device-matched quirk (DEC-044).
- **Evidence (2026-10-16, `pm_debug_messages` on):** a lid-closed test woke after 2 min with "Wakeup after ACPI Notify sync", and the AC adapter's wakeup source was the one whose event matched (31 s before the lid opened, on the clock that stops in suspend). With its `power/wakeup` set to `disabled`, a 45-minute and an overnight lid-closed test had no 30-second wakes.
- **Why a sleep hook, not a udev rule:** the `ac` driver is a module that udev loads during boot, and the device's `power/wakeup` file may not exist yet when udev processes it. Writing it before each sleep can't race. The hook logs to the kernel log once per boot, when it changes the setting.
- **Not fixed by it, fixed by DEC-044 (from 0.4):** the same laptop also woke about every 30 minutes with the lid closed (also "Wakeup after ACPI Notify sync"), each time the battery dropped by 1%: 1,025 times between 2026-10-25 and 2026-11-26, about 26 s awake each. The battery report comes as an ACPI event, which the kernel handles without waking, and as an interrupt on the i8042 keyboard port, which wakes the system. Neither the AC adapter nor the battery has a wakeup setting to blame, and no counted wakeup source records the port's interrupt. DEC-044's `tekne-asus-i8042-wake` turns off that port's wakeup on the laptops it applies to.
- **History:** 2026-10-17 decided by the maintainer (0.3-rc2, SPEC §9.6), after the 0.3-rc1 dogfooding found the loop. 2026-11-27 (Phase 21): the periodic wakes traced. A lid-closed night on battery with `pm_debug_messages` and a sleep hook logging each wake had 24 wakes, each as the battery dropped 1% (59% to 36%), each with "Triggering wakeup from IRQ 1" (the i8042 keyboard port) beside IRQ 9 (ACPI), and no wakeup source's count rising. With that port's wakeup off, the next lid-closed sleep lasted 77 minutes across two 1% drops, until the lid was opened; the port's interrupt still came, twice per drop, and the kernel went back to sleep.

### DEC-047 Hardware adaptation: one image, decided from hardware facts
- **Status:** Decided
- **What:** one ISO and one set of packages for laptops and desktops alike. Where a behaviour fits only some machines, Tekne decides it from facts the system can read, not from a "laptop" or "desktop" setting:
  - what exists: batteries and AC adapters in `/sys/class/power_supply` (their `type` and `scope`), backlights in `/sys/class/backlight`, network devices, displays
  - device IDs (PCI or USB `vendor:device`), for quirks (DEC-044)
  - the GPU's vendor and the driver that's bound, for graphics (DEC-041)
  - the firmware's chassis type (`/sys/class/dmi/id/chassis_type`) only as a last resort, because firmware often gets it wrong
- **Where it's decided:**
  - **The session**, at login: desktop components, such as the bar. `tekne-bar` (in `tekne-config`, from the herbstluftwm autostart) starts one polybar per monitor and includes the battery, backlight, Wi-Fi and wired-network modules only when the machine has a battery, a backlight, or a network device of that kind; `tekne-bar-watch` restarts the bars when herbstluftwm's monitors change.
  - **Device-matched hooks and rules** in `tekne-*` packages: system behaviour, such as DEC-044's keyboard hook and DEC-046's AC-adapter hook, which act only on the devices they match.
  - **Opt-in packages** for hardware stacks too heavy or risky for every install, such as `tekne-nvidia` (DEC-041).
  - **The installer**, only for what must be on the kernel command line before the system can boot, such as keeping `nomodeset` (docs/installer.md).
- **Why:**
  - The live ISO has to be right on every machine without asking, so the same detection serves the live session and installed systems.
  - Hardware changes after the install: a dock, an external monitor, a new GPU. A setting chosen at install time goes stale; a fact read at login doesn't.
  - One code path, tested in CI on QEMU's hardware (no battery, no backlight), instead of a laptop variant and a desktop variant that drift apart.
- **Not:** separate laptop and desktop ISOs or metapackages, or an installer question about the machine type.
- **History:** 2026-10-21 proposed (Q2), when the maintainer set up a desktop (RTX 4060 Ti driving its monitors, no battery) next to the development laptop, each developing its own hardware's features (AGENTS.md, Machines and branches). Same day, confirmed by the maintainer as written (SPEC §10.5). 2026-11-06: the desktop was dropped, and all development is on the laptop (SPEC §10). The rule stands: the live ISO still has to be right on any machine, and CI's QEMU machine has no battery, backlight or NVIDIA GPU. Same day (Phase 16): the bar's modules and one bar per monitor come from `tekne-bar`.

### DEC-048 HDMI through the GPU MUX
- **Status:** Decided
- **What:** an opt-in "NVIDIA mode" on machines with an ASUS GPU MUX (`gpu_mux_mode` in the `asus-armoury` firmware attributes or `asus-nb-wmi`) and `tekne-nvidia`. In it the NVIDIA GPU drives the panel and the outputs wired to it, the laptop's HDMI port among them. Hybrid mode, 0.3's setup with the idle GPU powering off (DEC-041), stays the default.
  - **Switching:** `sudo tekne-gpu-mode nvidia|hybrid|status` in `tekne-nvidia` writes the MUX, and the user reboots. It refuses without a MUX or without NVIDIA's driver.
  - **X:** chosen at login from the facts (DEC-047): when the NVIDIA GPU is the boot GPU, X drives it with `modesetting`, and NVIDIA's DDX isn't used; otherwise X starts as in 0.3. How X is told is Phase 24's first trial; diverting NVIDIA's DDX for good is out, because in hybrid mode the idle GPU then never powers off.
  - **The blank-output workaround:** the NVIDIA GPU shows an output only when it starts at the desktop's top-left corner (DEC-041's History, 2026-11-26). In the NVIDIA mode, `tekne-bar-watch` gives every other output on it a tenth-of-a-pixel `xrandr` transform with nearest filtering, which gives it its own buffer. It's removed once upstream fixes the cause, which Tekne reports.
- **Costs:** the NVIDIA GPU is on for the whole session, so battery life is shorter; each switch needs a reboot; and an output with the workaround is reported one pixel wider than it is.
- **Why:** NVIDIA's DDX can't drive outputs (DEC-041), and with the AMD GPU driving the panel no `modesetting` setup showed a picture on HDMI (SPEC §10.7, Phase 18). With the NVIDIA GPU driving every screen, HDMI works. Opt-in and decided from the hardware, so no machine without a MUX changes (DEC-047).
- **Not:** a default NVIDIA mode, switching without a reboot, or supergfxctl (it expects systemd, and its own site calls it deprecated).
- **History:** 2026-11-26 reserved and proposed after the trial in DEC-041's History (SPEC §10.7, Phase 24). Same day, decided by the maintainer, who accepted every recommendation (SPEC §10.8, M1–M6). Built in Phase 24, after Phases 21–23.

### DEC-049 A kernel log on disk
- **Status:** Decided
- **What:** installed systems keep the kernel's log in `/var/log/kern.log`, written by Devuan's `rsyslog`. `tekne-config` depends on `rsyslog`, `logrotate`, `cron` and `anacron`, and replaces rsyslog's configuration and rotation with its own: Devuan's two files are diverted to `/usr/share/tekne/diverted/`, and `/etc/rsyslog.conf` and `/etc/logrotate.d/rsyslog` are links to `/usr/share/tekne/rsyslog/`. They're links, not conffiles, because purging a conffile in a diverted path would delete Devuan's file once the diversion is gone.
  - **What's logged:** the kernel's log buffer, what `dmesg` shows, from boot on. That includes the lines programs write to `/dev/kmsg`, such as Tekne's sleep hooks, which the kernel gives the `user` facility, so `imklog` runs with `permitnonkernelfacility`. There's no `/dev/log` socket, so other programs' syslog messages go nowhere, as before 0.4. A file in `/etc/rsyslog.d/` can add them.
  - **Written through:** the action has `sync="on"`, so rsyslog syncs kern.log and its directory after each batch of lines. Without it, lines waited in the page cache, and a power cut lost them and could leave a block of NUL bytes in their place.
  - **Rotation:** weekly, or sooner once the log is over 50 MB when `cron.daily` runs logrotate, keeping eight old logs, compressed from the second: about two months.
  - **anacron runs the daily and weekly jobs:** `/etc/crontab` runs them at 06:25 (Sundays at 06:47 for the weekly ones), and cron doesn't run a time it missed, so a laptop asleep then skips them. anacron runs them at boot and hourly from 07:30 to 23:30 once they're due. By Debian's default (`/etc/default/anacron`) it doesn't run on battery, so a laptop catches up within an hour of being plugged in.
  - **Readers:** `root:adm`, mode 0640, rsyslog's default. The installer doesn't add the user to `adm`: read it with `sudo`, or join `adm`. The kernel already keeps `dmesg` to root (`kernel.dmesg_restrict=1`), and the log holds hardware serials and Wi-Fi BSSIDs.
  - **The live session keeps none:** rsyslog is in the image, which the installer copies, and the live-only live-config component `0163-tekne-live-services` turns its start off at each live boot, and anacron's, which would otherwise run every daily and weekly job minutes after a live boot. The installer copies the pristine squashfs and removes that file.
  - **Upgrades:** `apt upgrade` installs rsyslog and anacron with the new `tekne-config`, which restarts a running rsyslog. anacron's package doesn't start it under sysvinit, so after an upgrade its first run is at the next half hour from 07:30 to 23:30, or the next boot. On a system with a hand-installed rsyslog, its configuration is diverted aside; the logs it wrote besides kern.log (`syslog`, `auth.log` and the others) are no longer written or rotated, and Tekne leaves them for the admin to delete.
- **Why:** nothing was kept, so 0.3-rc1's two hangs went unexplained (SPEC §9.6). initscripts' `bootlogs` saves only each boot's first kernel messages, in `/var/log/dmesg`. Phase 21's lid-closed wakes (DEC-046) and the history of past hibernations (DEC-017) were found in a hand-installed rsyslog's kern.log: 1,025 wakes over a month. The kernel's log alone stays small (a normal week on the development laptop was about 1.4 MB, the whole syslog about four times that) and leaves out authentication logs.
- **Candidates (SPEC §4):** `rsyslog` and `busybox-syslogd` pass. `busybox-syslogd` writes a single file and by default logs to a RAM buffer. `inetutils-syslogd` and `syslog-ng-core` depend on `libsystemd0` (DEC-010), `socklog` needs runit, and `sysklogd` and `metalog` aren't in Excalibur.
- **Not:** the whole syslog by default, or pstore (`efi_pstore`), which records kernel panics but not hangs. A hard hang can still lose its last lines when rsyslog no longer runs to read and write them.
- **Acceptance:** `installed-checks.sh` (for `install.py`, `upgrade.py` and `nvidia.py`) checks that rsyslog runs, that kern.log holds this boot's first line and a line written to `/dev/kmsg`, its owner and mode, that there's no `/dev/log`, both diversions, that logrotate accepts the configuration, and that anacron starts at boot. `install.py` checks that lines written before a hibernation and after its resume are both in kern.log, and (bios-plain) that a line written a second before the VM is killed is in kern.log after the next boot, with no NUL bytes. `live-boot.py` checks that the live session has no rsyslog, no kern.log and no anacron at boot. The maintainer checks that the development laptop's hand-installed rsyslog is replaced (SPEC §10.7, Phase 22).
- **History:** 2026-11-27 reserved (Phase 22) and proposed with eight questions, after a look at the development laptop's hand-installed rsyslog (Debian's default configuration, weekly rotation keeping four). Same day, decided by the maintainer, who accepted every recommendation (SPEC §10.9, K1–K8). Same day, while building it: K6 had said the hand-installed rsyslog's other logs would age out, but logrotate rotates only a log that still exists, so they stay until deleted by hand. The links replaced conffiles for the reason in **What**. 2026-12-05 (Phase 22, before the laptop check): the development laptop's `cron.daily` hadn't run for eight days, because it was asleep or off at 06:25 every morning, so kern.log missed its weekly rotation. The maintainer added `anacron` (SPEC §10.9, L1), and the live-only component, renamed from `0163-tekne-no-kernel-log` to `0163-tekne-live-services`, keeps it off in the live session too. Same day, the laptop check: `tekne-config` replaced the hand-installed rsyslog's configuration (both files diverted, no `/dev/log`, kern.log still `root:adm` 0640), lines written to `/dev/kmsg` reached kern.log before and after its rotation, and anacron's first run (12:53, on AC) rotated kern.log by Tekne's rule while the old `syslog` files stayed as they were. Phase 22 complete. 2026-12-12 (Phase 25, found in Phase 24): a search of the laptop's kern.log for the boots' first lines found none, but rsyslog had written each boot's whole backlog. The boot of 2026-12-05 ended without a shutdown after its last line of 2026-12-08 23:49, leaving 125 NUL bytes in kern.log, and from those on GNU `grep` treats the file as binary and prints no matching line. The maintainer accepted syncing kern.log after each batch, added to **What**, with `install.py`'s power cut (SPEC §10.12, J1–J4). Same day: CI passed (run 48988745423), and with the sync taken out the same power cut lost its line and left NUL bytes. The laptop check passed: rsyslog restarted with the sync, and a line written to `/dev/kmsg` reached kern.log. Phase 25 complete.

### DEC-050 A newer neovim: upstream's release, packaged as `tekne-neovim`
- **Status:** Decided
- **What:** `tekne-neovim` packages upstream's Linux x86_64 release tarball, pinned by version, URL and SHA-256 in `packages/tekne-neovim/vendor/neovim.pin` and checked when the package is built, as DEC-043's font is. It starts at 0.12.7 and follows upstream's patch releases. `tekne-desktop` depends on it instead of Excalibur's `neovim`. It's Tekne's only `amd64` package; the others are `all`.
  - **Layout:** the tarball's tree goes to `/usr/lib/tekne-neovim/` as it is, with its debug symbols stripped. `/usr/bin/nvim` is a link to `/usr/lib/tekne-neovim/bin/nvim`, which finds its runtime and parsers next to itself, so it never reads Excalibur's `/usr/share/nvim/runtime` or `/usr/lib/nvim`. The man page, desktop entry and icon are installed where Debian's are.
  - **Alongside Excalibur's neovim:** no Conflicts, because Tekne upgrades with `apt upgrade`, which never removes a package, and would hold `tekne-desktop` back. Instead `tekne-neovim` diverts the four paths both packages ship (`/usr/bin/nvim`, `/usr/share/man/man1/nvim.1.gz`, `/usr/share/applications/nvim.desktop` and the 128 px `nvim.png`) to `/usr/share/tekne/diverted/`, whether Debian's neovim is installed before or after it. `Provides: neovim (= VERSION)` satisfies `neovim-qt`, the `vim-*` add-ons and `python3-pynvim`'s Recommends without Debian's package.
  - **Alternatives:** `vi`, `vim`, `view`, `ex`, `vimdiff` and `editor` (with an `editor.1.gz` slave), registered at Debian's priority, 30, under `tekne-neovim`'s own paths, so removing Debian's neovim keeps them. `editor` stays nano (40), and `sudo update-alternatives --config editor` changes it.
  - **Dependencies:** what `dh_shlibdeps` finds, which is `libc6` (2.34 or later) and `libgcc-s1`. It recommends `python3-pynvim`, `xclip | xsel` and `xxd`, as Debian's does.
  - **Upgrades from 0.3:** `apt upgrade` installs `tekne-neovim` with the new `tekne-desktop`. Excalibur's `neovim`, `neovim-runtime` and their libraries stay installed, unused; Tekne doesn't remove them. `sudo apt remove neovim neovim-runtime`, then `sudo apt autoremove`, does.
  - **The live session** has it too: the installer copies the live image.
- **Updating:** the agent changes the pin's three lines in one commit, with the CHANGELOG, after checking that the tarball's SHA-256 is the digest GitHub shows for the release asset and that the release's tag is signed (GitHub shows it "Verified"); CI then runs as for any change. The build never looks for new releases. `.github/workflows/upstream-check.yml` runs weekly: for each pinned GitHub release (neovim and DEC-043's Nerd Fonts) it opens an issue when upstream's latest release is newer, or when GitHub's digest for the pinned asset no longer matches the pin. Minor releases (0.13 and later) change configuration and plugin APIs, so they're planned bumps, checked on the development laptop. Debian's security fixes for Excalibur's neovim no longer reach Tekne: an upstream release that fixes a security issue ships in a Tekne point release (such as 0.4.1) holding only that change; other releases wait for Tekne's next release.
- **Why:** Excalibur has 0.10.4, and neither Devuan's nor Debian's backports have neovim. Freia's 0.12 needs tree-sitter 0.26 and six grammar packages, and tree-sitter 0.26 is a Rust package: rebuilding it for Excalibur needs about 50 Rust crates that Excalibur has in older versions or not at all (SPEC §9.5 had guessed "moderate"). Upstream's tarball needs only glibc 2.34 and `libgcc_s`; it bundles LuaJIT, libuv, luv, tree-sitter, utf8proc, unibilium, lpeg and seven parsers. Upstream stopped publishing checksum files after 0.11.2, and signs neither its binaries nor attestations for them, so the pin is Tekne's own checksum, cross-checked with GitHub's digest and the signed tag.
- **Not:** Freia's package or a rebuild of it; a CI job against Freia (SPEC §10.5, U4); building upstream's source, which stays the fallback if upstream's binaries can't be trusted (upstream pins its bundled dependencies by SHA-256 in `cmake.deps/deps.txt`, and none needs Rust); a Tekne configuration for neovim.
- **License:** Apache-2.0, with parts under the Vim license (`:help uganda`, in the runtime). The bundled libraries are under MIT (LuaJIT, libuv, tree-sitter, lpeg, utf8proc and the c, lua, vim and markdown parsers), Apache-2.0 (luv, the vimdoc and query parsers) and LGPL-3.0-or-later (unibilium, linked statically; upstream's source at the pinned tag is its corresponding source). All are recorded in `tekne-neovim`'s `debian/copyright`.
- **Acceptance:** `installed-checks.sh` (for `install.py`, `upgrade.py` and `nvidia.py`) checks `nvim --version` against the pin, that `/usr/bin/nvim` is diverted by `tekne-neovim`, that a headless neovim loads all seven parsers, has its Python provider and finds its help, that `man -w nvim` finds Tekne's page, that `vi`, `vim`, `view`, `ex` and `vimdiff` resolve to `tekne-neovim` and `editor` lists it, and that Debian's `neovim` isn't installed. `upgrade.py` checks that `apt-get --with-new-pkgs upgrade` from 0.3 installs `tekne-neovim` without holding `tekne-desktop` back, then removes Debian's `neovim` and `neovim-runtime` before the installed-system checks. The maintainer checks neovim's defaults on the development laptop: a file edited, tree-sitter highlighting in Lua and Markdown, `:checkhealth` without errors, and `"+y` reaching the X clipboard, plus a configuration of their own if they set one up (SPEC §10.7, Phase 23).
- **History:** 2026-10-03 deferred to 0.4 (SPEC §9.5, Q6). 2026-11-06 made 0.4's goal 7, with the CI job against Freia ruled out (U4). 2026-12-05 reserved (Phase 23) and proposed with eleven questions, after checking: Excalibur 0.10.4-8+deb13u1, no backport, Freia 0.12.6-2, upstream 0.12.7 (released 2026-12-01). Same day, decided by the maintainer, who accepted every recommendation (SPEC §10.10, N1–N11). 2026-12-06: CI passed (run 47684371173), the weekly pin check ran on `master` with both pins current, and the laptop check passed: `tekne-neovim` installed alongside Debian's neovim, which the maintainer then removed, and neovim 0.12.7's defaults worked. Phase 23 complete.
