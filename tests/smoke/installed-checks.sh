#!/bin/sh
# Runs as root inside an installed Tekne system booted by tests/smoke/install.py
# (delivered through QEMU fw_cfg). Prints KEY=VALUE lines; install.py compares
# them with what the answers file asked for (docs/installer.md §6).

echo "PID1=$(cat /proc/1/comm)"
[ -d /run/systemd/system ] && echo RUN_SYSTEMD=present || echo RUN_SYSTEMD=absent
echo "SYSTEMD_PKGS=$(dpkg-query -W -f '${Package}\n' | grep -c systemd)"
echo "LIVE_PKGS=$(dpkg-query -W -f '${Package} ${db:Status-Status}\n' 'live-*' tekne-installer 2>/dev/null | awk '$2 == "installed"' | wc -l)"
echo "LIVE_FILES=$(ls /usr/lib/live/config/0161-tekne-autologin /usr/lib/live/config/0162-tekne-console /usr/lib/live/config/0163-tekne-live-services /usr/local/sbin/tekne-serial-getty /usr/share/tekne-installer 2>/dev/null | wc -l)"
# DEC-042: autologin is on tty1 only, and only where the installer was asked
# for it (or tekne-autologin turned it on). The live session's autologin on
# tty1-6 must never reach an installed system.
echo "AUTOLOGIN=$(tekne-autologin status)"
echo "AUTOLOGIN_OTHER_TTYS=$(grep -v '[[:space:]]tty1[[:space:]]*$' /etc/inittab | grep -c -- '--autologin')"
# Autologin is for a boot's first login only: tekne-autologin-getty leaves a
# marker in /run when it uses it. Its X session's output goes to startx.log.
echo "AUTOLOGIN_ONCE=$([ -d /run/tekne-autologin ] && echo used || echo unused)"
echo "STARTX_LOG=$([ -s /home/tester/.local/state/tekne/startx.log ] && echo present || echo none)"

echo "ROOT_FS=$(findmnt -no FSTYPE /)"
echo "BOOT_FS=$(findmnt -no FSTYPE /boot)"
echo "EFI_FS=$(findmnt -no FSTYPE /boot/efi 2>/dev/null || echo none)"
echo "CRYPT=$(lsblk -rno TYPE | grep -c crypt)"

echo "SWAP_ACTIVE=$(swapon --show=NAME --noheadings | grep -cx /swapfile)"
echo "SWAP_GIB=$(( $(stat -c %s /swapfile) / 1073741824 ))"
echo "SWAP_OFFSET=$(filefrag -v /swapfile | awk '$1 == "0:" { sub(/\.\.$/, "", $4); print $4; exit }')"
echo "CMDLINE_OFFSET=$(sed -n 's/.*resume_offset=\([0-9]*\).*/\1/p' /proc/cmdline)"
echo "CMDLINE_RESUME=$(sed -n 's/.*resume=UUID=\([^ ]*\).*/\1/p' /proc/cmdline)"
# The installer keeps the live session's nomodeset, in a GRUB file of its own.
echo "NOMODESET=$(grep -qw nomodeset /proc/cmdline && echo yes || echo no)"
# DEC-045: tekne-config makes X rootless even without KMS (fbdev).
echo "XWRAPPER_ROOTLESS=$(grep -qx 'needs_root_rights=no' /etc/X11/Xwrapper.config 2>/dev/null && echo yes || echo no)"
echo "NOMODESET_CFG=$([ -f /etc/default/grub.d/tekne-nomodeset.cfg ] && echo present || echo absent)"
echo "ROOT_UUID=$(findmnt -no UUID /)"

echo "OS_ID=$(. /etc/os-release && echo "${ID}")"
# DEC-036: the kernel comes from excalibur-backports.
case "$(uname -r) $(dpkg-query -W -f '${Version}' linux-image-amd64)" in
	*bpo*) echo "KERNEL=backports" ;;
	*)     echo "KERNEL=stable" ;;
esac
# DEC-040: Tekne's own repository is configured: its source, pin and key.
echo "TEKNE_REPO=$([ -f /etc/apt/sources.list.d/tekne.sources ] && [ -f /etc/apt/preferences.d/tekne.pref ] \
	&& [ -f /usr/share/tekne/keyrings/tekne.gpg ] && echo configured || echo missing)"
# DEC-036: the build fetches through pkgmaster.devuan.org, but installed
# systems use Devuan's round robin, for each of the three suites.
suites="$(awk '$1 == "deb" && $2 == "http://deb.devuan.org/merged/" { print $3 }' /etc/apt/sources.list | sort | tr '\n' ' ')"
echo "APT_MIRROR=$([ "${suites}" = "excalibur excalibur-security excalibur-updates " ] \
	&& ! grep -rqs pkgmaster /etc/apt && echo deb.devuan.org || echo "wrong: ${suites:-none}$(grep -rls pkgmaster /etc/apt | tr '\n' ' ')")"
echo "GRUB_THEME=$([ -f /boot/grub/themes/tekne/theme.txt ] && echo present || echo missing)"
echo "HOSTNAME=$(cat /etc/hostname)"
echo "TIMEZONE=$(cat /etc/timezone)"
echo "LANG=$(sed -n 's/^LANG=//p' /etc/default/locale | tr -d '"')"
echo "KEYMAP=$(sed -n 's/^XKBLAYOUT=//p' /etc/default/keyboard | tr -d '"')"
echo "ROOT_PASSWORD=$(passwd -S root | awk '{print $2}')"
echo "USER_GROUPS=$(id -nG tester | tr ' ' ',')"
# DEC-030: logging in with a password (install.py logs in on the serial
# console, PAM service "login") starts the keyring daemon with that password.
echo "KEYRING_DAEMON=$(pgrep -u tester -x gnome-keyring-d >/dev/null && echo running || echo missing)"
# pam_gnome_keyring needs XDG_RUNTIME_DIR, which pam_elogind sets up.
echo "PAM_ORDER=$(awk '/pam_elogind/ { e = NR } /pam_gnome_keyring/ { g = NR } END { print (e && g && e < g) ? "ok" : "wrong" }' /etc/pam.d/common-session)"
# Then ask over D-Bus whether the login keyring is unlocked. With autologin,
# tekne-session already put the daemon's Secret Service on tty1's X session
# bus (DEC-042), and the password login above unlocked it there. Otherwise, do
# what tekne-session does (start the secrets component on a session bus); the
# daemon creates the keyring on first use, from the login password.
uid="$(id -u tester)"
collection=/org/freedesktop/secrets/collection/login
query="dbus-send --session --print-reply --dest=org.freedesktop.secrets ${collection} org.freedesktop.DBus.Properties.Get string:org.freedesktop.Secret.Collection string:Locked"
wm="$(pgrep -u tester -x herbstluftwm | head -n 1)"
if [ -n "${wm}" ]; then
	bus="$(tr '\0' '\n' < "/proc/${wm}/environ" | sed -n 's/^DBUS_SESSION_BUS_ADDRESS=//p')"
	locked="$(sudo -u tester env DBUS_SESSION_BUS_ADDRESS="${bus}" ${query} 2>/dev/null | awk '/boolean/ { print $3 }')"
else
	locked="$(sudo -u tester env HOME=/home/tester XDG_RUNTIME_DIR="/run/user/${uid}" dbus-run-session -- sh -c \
		"gnome-keyring-daemon --start --components=secrets >/dev/null 2>&1; ${query}" 2>/dev/null \
		| awk '/boolean/ { print $3 }')"
fi
case "${locked}" in
	false) echo "LOGIN_KEYRING=unlocked" ;;
	true)  echo "LOGIN_KEYRING=locked" ;;
	*)     echo "LOGIN_KEYRING=missing" ;;
esac
echo "FIREWALL=$(nft list chain inet tekne input 2>/dev/null | grep -q 'policy drop' && echo loaded || echo missing)"
# Resume fixes (SPEC §9.4). DEC-045: tty1's startx gets libseat's logind
# backend. DEC-044: the ASUS keyboard hook does nothing without that keyboard.
# DEC-025: TLP's sleep hook runs from the directory Devuan's elogind reads.
echo "SEAT_BACKEND=$(sed -n 's/.*export LIBSEAT_BACKEND="\${LIBSEAT_BACKEND:-\([a-z]*\)}".*/\1/p' /etc/profile.d/tekne-startx.sh)"
kmsg_before="$(dmesg | grep -c tekne-asus-keyboard)"
/usr/libexec/system-sleep/tekne-asus-keyboard post suspend
hook_rc=$?
echo "ASUS_KBD_HOOK=$([ "${hook_rc}" = 0 ] && [ "$(dmesg | grep -c tekne-asus-keyboard)" = "${kmsg_before}" ] && echo idle || echo acted)"
# DEC-046: AC adapters don't wake the system. QEMU has none, so the hook must
# run cleanly and change nothing.
hook=/usr/libexec/system-sleep/tekne-no-ac-wake
kmsg_before="$(dmesg | grep -c tekne-no-ac-wake)"
if [ -x "${hook}" ]; then
	"${hook}" pre suspend
	echo "AC_WAKE_HOOK=$([ $? = 0 ] && [ "$(dmesg | grep -c tekne-no-ac-wake)" = "${kmsg_before}" ] && echo idle || echo acted)"
else
	echo "AC_WAKE_HOOK=missing"
fi
# DEC-044/DEC-046: the i8042 port's wakeup is turned off only where the ASUS
# N-KEY USB keyboard is. QEMU's PS/2 keyboard keeps it; a fake sysfs with that
# keyboard loses it on the KBD port only.
hook=/usr/libexec/system-sleep/tekne-asus-i8042-wake
if [ -x "${hook}" ]; then
	kbd_wakeup_before="$(cat /sys/bus/serio/devices/serio0/power/wakeup 2>/dev/null)"
	"${hook}" pre suspend
	echo "ASUS_I8042_HOOK=$([ $? = 0 ] && [ "$(cat /sys/bus/serio/devices/serio0/power/wakeup 2>/dev/null)" = "${kbd_wakeup_before}" ] && echo idle || echo acted)"
	fake=/tmp/tekne-i8042-sys
	rm -rf "${fake}"
	mkdir -p "${fake}/bus/usb/devices/1-2" "${fake}/bus/serio/devices/serio0/power" \
		"${fake}/bus/serio/devices/serio1/power"
	echo 0b05 > "${fake}/bus/usb/devices/1-2/idVendor"
	echo 19b6 > "${fake}/bus/usb/devices/1-2/idProduct"
	echo "i8042 KBD port" > "${fake}/bus/serio/devices/serio0/description"
	echo "i8042 AUX port" > "${fake}/bus/serio/devices/serio1/description"
	echo enabled > "${fake}/bus/serio/devices/serio0/power/wakeup"
	echo enabled > "${fake}/bus/serio/devices/serio1/power/wakeup"
	"${hook}" pre suspend "${fake}"
	echo "ASUS_I8042_FAKE=$(cat "${fake}/bus/serio/devices/serio0/power/wakeup"),$(cat "${fake}/bus/serio/devices/serio1/power/wakeup")"
	rm -rf "${fake}"
else
	echo "ASUS_I8042_HOOK=missing"
fi
# DEC-044: tekne-branding's GRUB file adds the GPIO 16 wake quirk only on the
# ASUS GA503RM. The VM's DMI gives an unchanged command line, and its kernel
# booted without it; a fake DMI directory of that board gets the parameter.
cfg=/etc/default/grub.d/tekne-asus-gpio-wake.cfg
if [ -r "${cfg}" ]; then
	real="$(GRUB_CMDLINE_LINUX_DEFAULT=x sh -c ". ${cfg}; echo \"\${GRUB_CMDLINE_LINUX_DEFAULT}\"")"
	fake=/tmp/tekne-dmi
	rm -rf "${fake}"; mkdir -p "${fake}"
	echo "ASUSTeK COMPUTER INC." > "${fake}/board_vendor"
	echo GA503RM > "${fake}/board_name"
	board="$(TEKNE_DMI="${fake}" GRUB_CMDLINE_LINUX_DEFAULT=x sh -c ". ${cfg}; echo \"\${GRUB_CMDLINE_LINUX_DEFAULT}\"")"
	rm -rf "${fake}"
	echo "ASUS_GPIO_WAKE=$([ "${real}" = x ] && echo unchanged || echo "${real}"),$([ "${board}" = "x gpiolib_acpi.ignore_wake=AMDI0030:00@16" ] && echo added || echo "${board}")"
else
	echo "ASUS_GPIO_WAKE=missing"
fi
echo "ASUS_GPIO_CMDLINE=$(grep -q gpiolib_acpi /proc/cmdline && echo present || echo absent)"
# DEC-044: tekne-config's udev rule tags the ASUS N-KEY keyboard (input IDs
# 0003:0b05:19b6) as a keyboard only, and its libinput quirk hides the node's
# EV_REL axes, so X doesn't split it into a pointer and a keyboard subdevice.
# libinput reads the tags of the event node and of its parent input device, so
# both count, and makes any keyboard with a wheel a pointer too. Two uinput
# devices with keys, pointer axes and wheels: one with those IDs loses the
# mouse tag and, with X running, is added whole; one with another product ID
# keeps the tag and is split, like any other machine's keyboard (DEC-047).
modprobe uinput 2>/dev/null
python3 -I - <<'EOF' 2>&1 || echo "ASUS_NKEY_TAGS=error"
import fcntl, glob, os, struct, subprocess, time

XLOG = "/home/tester/.local/state/xorg/Xorg.0.log"
X_RUNNING = subprocess.run(["pgrep", "-u", "tester", "-x", "Xorg"],
                           capture_output=True).returncode == 0

def xlog_from(offset):
    try:
        with open(XLOG, "rb") as f:
            f.seek(offset)
            return f.read().decode(errors="replace")
    except OSError:
        return ""

def check(product, name):
    try:
        start = os.path.getsize(XLOG)
    except OSError:
        start = 0
    fd = os.open("/dev/uinput", os.O_WRONLY | os.O_NONBLOCK)
    try:
        fcntl.ioctl(fd, 0x40045564, 1)          # UI_SET_EVBIT EV_KEY
        for code in list(range(1, 128)) + [0x110, 0x111]:  # keys, BTN_LEFT/RIGHT
            fcntl.ioctl(fd, 0x40045565, code)   # UI_SET_KEYBIT
        fcntl.ioctl(fd, 0x40045564, 2)          # UI_SET_EVBIT EV_REL
        for code in (0, 1, 6, 8):               # REL_X, REL_Y, REL_HWHEEL, REL_WHEEL
            fcntl.ioctl(fd, 0x40045566, code)   # UI_SET_RELBIT
        setup = struct.pack("HHHH80sI", 3, 0x0b05, product, 1, name.encode(), 0)
        fcntl.ioctl(fd, 0x405c5503, setup)      # UI_DEV_SETUP
        fcntl.ioctl(fd, 0x5501)                 # UI_DEV_CREATE
        node = None
        for _ in range(50):
            for n in glob.glob("/sys/class/input/event*"):
                with open(n + "/device/name") as f:
                    if f.read().strip() == name:
                        node = n
            if node:
                break
            time.sleep(0.1)
        subprocess.run(["udevadm", "settle"], check=False)
        props = []
        for dev in (node, os.path.realpath(node + "/device")):
            props += subprocess.run(["udevadm", "info", "-q", "property", dev],
                                    capture_output=True, text=True).stdout.split()
        kbd = "ID_INPUT_KEYBOARD=1" in props
        mouse = "ID_INPUT_MOUSE=1" in props
        tags = "+".join(t for t, on in (("keyboard", kbd), ("mouse", mouse)) if on) or "none"
        # X adds a keyboard device in both cases: the device itself, or the
        # keyboard subdevice it splits off.
        if not X_RUNNING:
            x = "no-x"
        else:
            added = f'Adding extended input device "{name}" (type: KEYBOARD'
            for _ in range(100):
                if added in xlog_from(start):
                    break
                time.sleep(0.1)
            time.sleep(0.5)
            log = xlog_from(start)
            if added not in log:
                x = "not-added"
            elif f"{name}: needs a virtual subdevice" in log:
                x = "split"
            else:
                x = "keyboard"
        return tags, x
    finally:
        try:
            fcntl.ioctl(fd, 0x5502)             # UI_DEV_DESTROY
        finally:
            os.close(fd)

tags, x = check(0x19b6, "tekne-check N-KEY")
print(f"ASUS_NKEY_TAGS={tags}")
print(f"ASUS_NKEY_X={x}")
tags, x = check(0x19b7, "tekne-check other")
print(f"OTHER_KBD_TAGS={tags}")
print(f"OTHER_KBD_X={x}")
EOF
# DEC-049: rsyslog keeps the kernel's log (what dmesg shows) in kern.log,
# from boot on, with lines written to /dev/kmsg (Tekne's sleep hooks), and
# nothing else: no /dev/log socket. tekne-config replaces rsyslog's own
# configuration and rotation through diversions.
echo "KERNLOG_RUNNING=$(pgrep -x rsyslogd >/dev/null && echo yes || echo no)"
echo "KERNLOG_BOOT=$(grep -qF "Linux version $(uname -r) " /var/log/kern.log 2>/dev/null && echo present || echo missing)"
token="tekne-kernlog-check-$(od -An -N8 -tx1 /dev/urandom | tr -d ' \n')"
echo "${token}" > /dev/kmsg
i=0; while [ $i -lt 10 ] && ! grep -qF "${token}" /var/log/kern.log 2>/dev/null; do sleep 0.5; i=$((i+1)); done
echo "KERNLOG_WRITE=$(grep -qF "${token}" /var/log/kern.log 2>/dev/null && echo written || echo missing)"
echo "KERNLOG_MODE=$(stat -c %U:%G:%a /var/log/kern.log 2>/dev/null || echo none)"
echo "KERNLOG_SOCKET=$([ -e /dev/log ] && echo present || echo absent)"
echo "KERNLOG_DIVERTED=$(dpkg-divert --listpackage /etc/rsyslog.conf),$(dpkg-divert --listpackage /etc/logrotate.d/rsyslog)"
/usr/sbin/logrotate -d /etc/logrotate.conf > /tmp/tekne-logrotate.txt 2>&1 && rotate_rc=0 || rotate_rc=$?
echo "KERNLOG_ROTATE=$([ "${rotate_rc}" = 0 ] && grep -q '^rotating pattern: /var/log/kern.log weekly .*(8 rotations)' /tmp/tekne-logrotate.txt && echo ok || echo "failed-${rotate_rc}")"
rm -f /tmp/tekne-logrotate.txt
# DEC-049: anacron starts at boot and from cron, so daily and weekly jobs
# (logrotate among them) run even when the machine slept through 06:25.
echo "ANACRON=$([ -x /usr/sbin/anacron ] && [ -f /etc/cron.d/anacron ] && ls /etc/rc2.d/S*anacron >/dev/null 2>&1 && echo enabled || echo missing)"
# DEC-017: UPower hybrid-sleeps at critical battery. Asking it starts the
# daemon through D-Bus activation, which must work without systemd.
echo "UPOWER_CRITICAL=$(upower --dump 2>/dev/null | awk '$1 == "critical-action:" { print $2; exit }')"
# DEC-041: tekne-nvidia turns hybrid sleep off (UPower then hibernates instead).
echo "HYBRID_SLEEP=$(dbus-send --system --print-reply --dest=org.freedesktop.login1 /org/freedesktop/login1 \
	org.freedesktop.login1.Manager.CanHybridSleep 2>/dev/null | awk -F'"' '/string/ { print $2 }')"
echo "TLP_SLEEP_HOOK=$([ -x /usr/libexec/system-sleep/49-tekne-tlp ] && [ -x /usr/lib/elogind/system-sleep/49-tlp-sleep ] && echo linked || echo missing)"
echo "GRUB_PKG=$(dpkg-query -W -f '${Package} ${db:Status-Status}\n' grub-pc grub-efi-amd64 2>/dev/null | awk '$2 == "installed" { print $1 }')"
# Phase 12, per user: XDG directories made by the installer, and the shell
# defaults new users get from /etc/skel/.bash_aliases (bat as cat; fastfetch
# with Tekne's logo when tekne-terminal starts a shell). upgrade.py's user
# predates these, so there they must be absent: Tekne never writes into an
# existing home.
as_tester() { sudo -u tester env HOME=/home/tester "$@"; }
echo "XDG_DIRS=$(as_tester sh -c '. "$HOME/.config/user-dirs.dirs" 2>/dev/null && [ -d "${XDG_DOCUMENTS_DIR:-/nonexistent}" ] && [ -d "${XDG_DOWNLOAD_DIR:-/nonexistent}" ]' && echo present || echo missing)"
echo "CAT_ALIAS=$(as_tester bash -ic 'alias cat' 2>/dev/null | grep -q batcat && echo batcat || echo none)"
echo "FASTFETCH_LOGO=$(as_tester env TEKNE_FASTFETCH=1 bash -ic true 2>/dev/null | grep -q '████████████████' && echo tekne || echo none)"
# DEC-050: neovim is tekne-neovim's, upstream's release in /usr/lib/tekne-neovim/
# (install.py compares the version with vendor/neovim.pin). Debian's 0.10 isn't
# installed: not on new installs, and upgrade.py removes it before these checks.
echo "NVIM_VERSION=$(as_tester nvim --version 2>/dev/null | head -n 1)"
echo "NVIM_DIVERTED=$(dpkg-divert --listpackage /usr/bin/nvim)"
echo "NVIM_DEBIAN=$(dpkg-query -W -f '${Package} ${db:Status-Status}\n' neovim neovim-runtime 2>/dev/null \
	| awk '$2 == "installed" { print $1 }' | tr '\n' ' ' | sed 's/ $//' | grep . || echo none)"
# A headless neovim as the user: every bundled parser loads and parses, the
# Python provider (python3-pynvim) works, and :help finds its tags.
cat > /tmp/tekne-nvim-check.lua <<'EOF'
local bad = {}
for _, lang in ipairs({ 'c', 'lua', 'vim', 'vimdoc', 'query', 'markdown', 'markdown_inline' }) do
  local ok, loaded = pcall(vim.treesitter.language.add, lang)
  if not (ok and loaded) then table.insert(bad, 'parser-' .. lang) end
end
if not pcall(function() vim.treesitter.get_string_parser('local x = 1', 'lua'):parse() end) then
  table.insert(bad, 'parse')
end
if vim.fn.has('python3') ~= 1 then table.insert(bad, 'python3') end
if not pcall(vim.cmd.help, 'nvim') then table.insert(bad, 'help') end
io.stdout:write(#bad == 0 and 'ok' or table.concat(bad, ','))
EOF
chmod 644 /tmp/tekne-nvim-check.lua
nvim_out="$(as_tester nvim -l /tmp/tekne-nvim-check.lua 2>/dev/null)" || nvim_out="failed-$?"
echo "NVIM_RUNTIME=${nvim_out:-empty}"
rm -f /tmp/tekne-nvim-check.lua
echo "NVIM_MAN=$([ "$(man -w nvim 2>/dev/null)" = /usr/share/man/man1/nvim.1.gz ] \
	&& [ "$(dpkg-divert --listpackage /usr/share/man/man1/nvim.1.gz)" = tekne-neovim ] && echo tekne || echo other)"
nvim_alts=""
for a in vi vim view ex vimdiff; do
	case "$(readlink -f "/usr/bin/${a}")" in
		/usr/lib/tekne-neovim/*|/usr/libexec/tekne-neovim/*) ;;
		*) nvim_alts="${nvim_alts}${a}," ;;
	esac
done
update-alternatives --list editor 2>/dev/null | grep -qx /usr/lib/tekne-neovim/bin/nvim || nvim_alts="${nvim_alts}editor,"
echo "NVIM_ALTERNATIVES=${nvim_alts:-ok}"
# Phase 14 (DEC-042). With autologin, tty1 started tester's X session with no
# login (install.py waits for it before running this). Installed systems
# without autologin run no X during the tests.
echo "TTY1_X=$(pgrep -u tester -x Xorg >/dev/null && pgrep -u tester -x herbstluftwm >/dev/null && echo running || echo none)"
# Phase 16 (DEC-047): tester's bar, on QEMU's one monitor, has only the modules
# its hardware has, and polybar reported no errors. Without X, no bar.
if pgrep -u tester -x herbstluftwm >/dev/null; then
	for _ in $(seq 30); do pgrep -u tester -x polybar >/dev/null && break; sleep 1; done
	sleep 3
fi
echo "BARS=$(pgrep -u tester -x polybar | wc -l)"
echo "BAR_MODULES=$(sed -n 's/^bar [^:]*: //p' /home/tester/.local/state/tekne/bar.log 2>/dev/null | head -n 1 | grep . || echo none)"
# Not the tray's messages about other programs' icons (live-boot.py says why).
echo "BAR_ERRORS=$(cat /home/tester/.local/state/tekne/bar.log 2>/dev/null | grep -i -E 'error|disabling module' | grep -c -v -E 'tray: |_XEMBED_INFO')"
# DEC-045, on an installed system: X took its seat from elogind.
echo "SEAT_LOG=$(grep -q "Seat opened with backend 'logind'" /home/tester/.local/state/xorg/Xorg.0.log 2>/dev/null && echo logind || echo none)"
# tekne-autologin: refused without an encrypted root; with one, turning it
# off and on again (or on and off) leaves /etc/inittab byte for byte the same.
cp /etc/inittab /tmp/inittab.before
if [ "$(lsblk -rno TYPE | grep -c crypt)" = 0 ]; then
	tekne-autologin on tester >/dev/null 2>&1 && result=accepted || result=refused
elif [ "$(tekne-autologin status)" = off ]; then
	tekne-autologin on tester >/dev/null && tekne-autologin off >/dev/null && result=roundtrip || result=failed
else
	user="$(tekne-autologin status | cut -d' ' -f2)"
	tekne-autologin off >/dev/null && tekne-autologin on "${user}" >/dev/null && result=roundtrip || result=failed
fi
cmp -s /etc/inittab /tmp/inittab.before || result="${result}-changed"
cp /tmp/inittab.before /etc/inittab
echo "AUTOLOGIN_CMD=${result}"
# Under autologin PAM never sees a password, so tekne-install creates the login
# keyring (DEC-030). Made before this boot means the installer made it (or, after
# an upgrade, an earlier password login did), not this boot's serial login.
keyring_born="$(stat -c %W /home/tester/.local/share/keyrings/login.keyring 2>/dev/null || echo 0)"
boot_time="$(awk '$1 == "btime" { print $2 }' /proc/stat)"
if [ "${keyring_born}" = 0 ]; then echo "KEYRING_CREATED=unknown"
elif [ "${keyring_born}" -lt "${boot_time}" ]; then echo "KEYRING_CREATED=before-boot"
else echo "KEYRING_CREATED=this-boot"
fi
