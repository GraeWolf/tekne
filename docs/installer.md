# tekne-installer

A gum-based TUI that installs the running live system to a single whole disk,
with optional LUKS2 encryption, on BIOS or UEFI machines. Scope is fixed by DEC-005.

## 1. Approach

The installer **copies the live system image** to the target, then removes
live-only packages and configures the target system. This is the same model
Devuan's `refractainstaller` uses. It needs no network during install, and the
installed system matches what the user tested live.

The source is the pristine squashfs (`/run/live/rootfs/filesystem.squashfs`), not
the running root. Changes the live session makes at runtime therefore never
reach the installed system: the live user, autologin, and files live-config
generates at boot.

Implementation: `/usr/sbin/tekne-install`, a bash script using `gum` for all
prompts, packaged as `tekne-installer` (live image only). The interactive and
unattended paths share every validation and install step.

It runs in a terminal, so it doesn't need the live desktop: run `sudo
tekne-install` from the desktop's terminal or from any tty. Where the desktop
doesn't start (for example an NVIDIA-only desktop on `nouveau`), boot GRUB's
"Tekne live (console, no desktop)" entry. It adds `nomodeset` and
`tekne.console`, and the live-config component `0162-tekne-console` then keeps
tty1 on a console, with the command in the login message.

## 2. Flow

1. **Preflight**
   - The script must run as root in the live session. Otherwise it exits.
   - It detects the firmware mode (`/sys/firmware/efi` means UEFI, otherwise BIOS) and shows it. Installing in the other mode isn't supported.
   - It lists candidate disks (`lsblk`), excluding the live medium, read-only devices, and disks smaller than 20 GiB plus the swapfile size (installed RAM, rounded up to the next GiB).
2. **Target disk.** The user picks a disk with `gum choose`, which shows model, size, and existing partitions.
3. **Encryption.** "Encrypt the disk?" (`gum confirm`). If yes, the user enters a passphrase twice (`gum input --password`), with a minimum length and a match check. Then "Log in automatically after unlocking?" (default yes, DEC-042): tty1 logs the user in after the LUKS passphrase, so it's the only one needed to reach the desktop. Unencrypted installs always keep the password login.
4. **System settings**
   - Hostname (default `tekne`)
   - Timezone (a filtered list from `/usr/share/zoneinfo`)
   - Locale (a curated short list, with an option to type one)
   - Keyboard layout (defaults to the live session's layout)
5. **User.** Full name, username (validated), and password twice. The user joins `sudo`, `audio`, `video`, `netdev`, `plugdev`, and `bluetooth`. The root account is locked.
6. **Summary and confirmation.** Show every choice, including "Graphics": `nomodeset` if the live session was booted with it (below), otherwise the GPU driver. The user has to type the disk name (for example `nvme0n1`) to proceed. Anything else aborts, and nothing has been written yet.
7. **Partition**, from a fixed layout (§3).
8. **Encrypt and format.** Run `cryptsetup luksFormat --type luks2` if encryption was chosen, then `mkfs.vfat` for the ESP and `mkfs.ext4` for the other partitions.
9. **Copy** the live root to the target with `rsync -aHAX` (excluding `/proc`, `/sys`, `/dev`, `/run`, `/tmp`, `/media`, and live-only paths), and show progress. `/boot`'s contents are copied in a second pass, because `/boot` is a separate partition and a hard link can't cross filesystems: from kernel 7.2, `/usr/lib/modules/VERSION/vmlinuz` and `config` are hard links to the copies in `/boot`.
10. **Configure the target** in a chroot:
    - `fstab` and `crypttab` by UUID. The LUKS mapping is named `tekne`, so the boot prompt reads "Please unlock disk tekne:" (DEC-037)
    - Hostname, `/etc/hosts`, timezone, locale, and keyboard (`/etc/default/keyboard`)
    - Create the user, lock root, and create the user's XDG directories (`xdg-user-dirs-update`, named for the chosen locale)
    - With autologin: run the target's `tekne-autologin on USER` (from `tekne-config`, the same command existing installs use), which runs tty1's getty through `tekne-autologin-getty USER`: an automatic login once per boot. Then create the user's `login` keyring from their password (DEC-030): PAM never sees a password under autologin, so nothing else would. `gnome-keyring-daemon --unlock` runs as the user with the password on stdin, under a private runtime directory in the target's `/run`.
    - Purge the live packages (`live-boot*`, `live-config*`, `live-tools`) and `tekne-installer`. Remove Tekne's live-only files (`0161-tekne-autologin`, `0162-tekne-console`, `0163-tekne-live-services`, `tekne-serial-getty`), and restore `/etc/inittab` from `/usr/share/sysvinit/inittab`, which drops the live image's serial test getty.
    - Create the swapfile (DEC-017): `/swapfile`, size = RAM rounded up to the next GiB, mode 0600, created with `mkswap --file` so it has no holes
    - Configure resume: `resume=UUID=<root fs UUID> resume_offset=<offset>` go on the kernel command line (`GRUB_CMDLINE_LINUX`), because initramfs-tools reads `resume_offset` only from there. The offset is the first physical extent from `filefrag -v /swapfile`. `/etc/initramfs-tools/conf.d/resume` gets `RESUME=UUID=…`, which makes sure the resume hook is in the initramfs.
    - Keep `nomodeset` if the live session was booted with it ("safe graphics" or "console, no desktop"): `/etc/default/grub.d/tekne-nomodeset.cfg` adds it to `GRUB_CMDLINE_LINUX_DEFAULT`, and its comment says how to remove it. A GPU driver that broke the live session would otherwise hang the first boot or lose its display, as `nouveau` did on an RTX 4060 Ti. X then runs on the firmware's framebuffer through `fbdev` (docs/desktop-stack.md). The installer's last message repeats how to remove it.
    - Install `grub-pc` (BIOS) or `grub-efi-amd64` (UEFI) offline from `.deb`s the build downloads into `/usr/share/tekne-installer/debs/`. The two conflict, so neither can be in the live image; their `-bin` packages are. debconf is preseeded so future GRUB upgrades reinstall to the right disk, and on UEFI keep the removable-media copy.
    - `cryptsetup`, `cryptsetup-initramfs`, `efibootmgr` and the GRUB package are marked manually installed, so `apt autoremove` can't take them.
    - Run `update-initramfs -u -k all`
    - Run `grub-install` (UEFI: with an NVRAM entry, plus `--removable`; `efivarfs` is mounted first if needed), then `update-grub`
11. **Finish.** Unmount, close LUKS, copy the install log to the target's `/var/log/tekne-installer.log`, and offer to reboot.

## 3. Partition layouts (GPT in both modes)

| # | UEFI | BIOS | Size | FS |
|---|---|---|---|---|
| 1 | ESP | BIOS boot (`bios_grub`) | 512 MiB / 1 MiB | vfat / none |
| 2 | `/boot` | `/boot` | 1 GiB | ext4 |
| 3 | `/` (LUKS2 if encrypted) | `/` (LUKS2 if encrypted) | rest | ext4 |

`/boot` is a separate, unencrypted partition in both modes. This keeps GRUB simple,
because GRUB's LUKS2 support is limited, and only one passphrase prompt (in the
initramfs) is needed.

## 4. Error handling

- `set -Eeuo pipefail` plus an `ERR`/`EXIT` trap. The trap unmounts everything under the target mountpoint, closes the LUKS mapping, and prints the log path.
- There's no rollback: once step 7 starts, the disk has been wiped. Each run starts from scratch, so a failed install is fixed by re-running the installer.
- Every command and its output goes to `/var/log/tekne-installer.log`, which never contains passphrases or passwords.
- Passwords are passed to `cryptsetup` and `chpasswd` on stdin, never as command-line arguments.

## 5. UX rules

- Every prompt screen shows its step number (for example "step 3/5"), and `Esc` goes back until the confirmation step.
- No destructive action happens before the confirmation (§2 step 6).
- Messages are short and technical. No wizard fluff.

## 6. Unattended mode (for tests)

`tekne-install --answers <file>` reads a `KEY=value` answers file: `DISK=`,
`CONFIRM_DISK=`, `ENCRYPT=`, `LUKS_PASSPHRASE=`, `AUTOLOGIN=`, `HOSTNAME=`, `TZ=`,
`LOCALE=`, `KEYMAP=`, `FULLNAME=`, `USERNAME=`, `PASSWORD=`, `SERIAL_CONSOLE=`, and `NOMODESET=`.
`AUTOLOGIN=` defaults to `no`, and `yes` needs `ENCRYPT=yes`. `SERIAL_CONSOLE=`
adds a serial getty and `console=ttyS0` to the installed system, for tests. That
getty never logs in automatically. `NOMODESET=` defaults to whether the live
session was booted with `nomodeset`, so a test can ask for it from the serial
entry. The
file is parsed, never sourced, and unknown keys are an error. Every value goes
through the same validation as the interactive prompts.

For automated tests, the answers file reaches the live system through **QEMU
fw_cfg** (`-fw_cfg name=opt/tekne/answers,file=…`). The `tekne-autoinstall`
init script (in `tekne-installer`) runs the installer unattended and then
powers off, but only when **both** of these hold:
- the live system was booted from the "serial console" GRUB entry (`tekne.serial`)
- the fw_cfg answers file exists

fw_cfg exists only in QEMU, so an automated install can never erase a disk on
real hardware, and there's no extra boot menu entry. (GRUB 2.12 in Excalibur
has no `hiddenentry`, so a hidden entry wasn't an option.)

`tests/smoke/install.py` runs the {BIOS, UEFI} × {plain, LUKS} matrix on blank
virtual disks. It then boots each installed disk, logs in over serial, and runs
`tests/smoke/installed-checks.sh` as root (also passed via fw_cfg) to check:
- A login prompt appears (for LUKS runs, after the passphrase is sent over serial).
- The no-systemd runtime check passes.
- The user can `sudo`.
- `lsblk` shows the expected layout.
- No live-* packages remain.
- Hostname, timezone, locale and keyboard match the answers file; root is locked; the user is in `sudo`.
- Tekne's firewall is loaded, and the right GRUB package is installed.
- neovim is `tekne-neovim`'s (DEC-050): `nvim --version` matches `vendor/neovim.pin`, `/usr/bin/nvim` is diverted by `tekne-neovim`, a headless neovim loads all seven parsers, has its Python provider and finds its help, `man -w nvim` finds Tekne's page, `vi`, `vim`, `view`, `ex` and `vimdiff` resolve to it and `editor` lists it, and Debian's `neovim` isn't installed.
- The swapfile is active and RAM-sized, and the kernel's `resume=`/`resume_offset=` match the root filesystem and swapfile.
- Autologin (DEC-042). The LUKS cases ask for it:
  - tty1's getty runs through `tekne-autologin-getty tester`, no other getty logs in automatically, and the boot's one automatic login has been used. X's output is in `startx.log`.
  - tty1 starts X with no login. X logged "Seat opened with backend 'logind'" (DEC-045).
  - The `login` keyring existed before that boot, so the installer made it. It's unlocked on the X session's bus after the serial password login.
  - Locking the session (`loginctl lock-sessions`) starts `i3lock`. A wrong password typed on the VM's keyboard, through QEMU's monitor, leaves it locked, and the right one unlocks it.
  - The plain cases have no autologin, and `tekne-autologin on` refuses there. On the LUKS cases, turning it off and on again leaves `/etc/inittab` unchanged.
- uefi-plain asks for `NOMODESET=yes`: the installed system boots with `nomodeset`, from `tekne-nomodeset.cfg`. The other cases have neither.
- uefi-luks only: with X broken on purpose, tty1 starts X once or twice and then stays on a console shell, even after that shell is logged out. Logging that shell out brings a password prompt, not another automatic login, and tty2's getty still asks for a login.

Then it hibernates each installed system with `loginctl hibernate`, boots the disk again, and checks that the same session resumed (a token written to `/dev/shm` before hibernating is still there). In the LUKS cases, X is running on tty1 while it hibernates. In bios-plain it then cuts the power (DEC-049): it writes a line to `/dev/kmsg`, waits until rsyslog has written it to kern.log, kills the VM a second later, and checks after the next boot that the line is still there and kern.log holds no NUL bytes.

`tests/smoke/upgrade.py` installs the previous release with UEFI and LUKS, upgrades it through apt (which must install `tekne-neovim` beside Debian's `neovim` and divert its `nvim`; Debian's `neovim` and `neovim-runtime` are then removed, and nothing else with them), and turns autologin on with `tekne-autologin on`, the way an existing install does. The reboot is then checked like the LUKS cases above.
