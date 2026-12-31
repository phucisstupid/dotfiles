#!/bin/sh
set -eu

test_dir=$(mktemp -d)
test_dir=$(cd "$test_dir" && pwd -P)
trap 'rm -rf "$test_dir"' EXIT

repo=$(cd "$(dirname "$0")/.." && pwd -P)
script="$repo/modules/desktop/wayland-services/_automount.sh"
shell_bin=${AUTOMOUNT_SHELL:-$(command -v sh)}
"$shell_bin" -n "$script"

stub_dir="$test_dir/stubs"
state_dir="$test_dir/state"
mkdir -p "$stub_dir" "$state_dir"

cat >"$stub_dir/stub" <<'EOF'
#!/bin/sh
set -eu

state_dir="${AUTOMOUNT_TEST_STATE:?}"
cmd="${0##*/}"

case "$cmd" in
lsblk)
	if [ ! -f "$state_dir/udevadm_started" ]; then
		printf 'lsblk ran before udevadm monitor subscribed.\n' >&2
		exit 99
	fi
	if [ -f "$state_dir/lsblk.out" ]; then
		cat "$state_dir/lsblk.out"
	fi
	;;
udevadm)
	if [ "$*" != "monitor --udev --subsystem-match=block --property" ]; then
		printf 'unexpected udevadm args: %s\n' "$*" >&2
		exit 2
	fi
	: >"$state_dir/udevadm_started"
	if [ -f "$state_dir/udev.out" ]; then
		cat "$state_dir/udev.out"
	fi
	;;
udisksctl)
	subcmd="${1:-}"
	if [ "$#" -gt 0 ]; then
		shift
	fi
	printf '%s %s\n' "$subcmd" "$*" >>"$state_dir/udisksctl.log"
	case "$subcmd" in
	info)
		[ "${1:-}" = -b ] || exit 2
		dev="$2"
		key=$(printf '%s' "$dev" | tr '/-' '__')
		count_file="$state_dir/info_count_$key"
		count=0
		if [ -f "$count_file" ]; then
			count=$(cat "$count_file")
		fi
		count=$((count + 1))
		printf '%s\n' "$count" >"$count_file"

		if [ -f "$state_dir/info_${key}_${count}" ]; then
			cat "$state_dir/info_${key}_${count}"
		elif [ -f "$state_dir/info_${key}" ]; then
			cat "$state_dir/info_${key}"
		else
			exit 1
		fi
		;;
	mount)
		[ "${1:-}" = --no-user-interaction ] && [ "${2:-}" = -b ] || exit 2
		dev="$3"
		printf '%s\n' "$dev" >>"$state_dir/mounted.log"
		key=$(printf '%s' "$dev" | tr '/-' '__')
		if [ -f "$state_dir/mount_rc_${key}" ]; then
			rc=$(cat "$state_dir/mount_rc_${key}")
		else
			rc=0
		fi
		if [ -f "$state_dir/mount_${key}" ]; then
			cat "$state_dir/mount_${key}"
		else
			printf 'Mounted %s at /run/media/phuclee/%s\n' "$dev" "${dev##*/}"
		fi
		exit "$rc"
		;;
	*)
		exit 2
		;;
	esac
	;;
notify-send)
	printf '%s' "$cmd" >>"$state_dir/notify.log"
	for arg in "$@"; do
		printf '|%s' "$arg" >>"$state_dir/notify.log"
	done
	printf '\n' >>"$state_dir/notify.log"
	;;
esac
EOF
chmod +x "$stub_dir/stub"

for command in lsblk udevadm udisksctl notify-send; do
	ln -s stub "$stub_dir/$command"
done
for command in cat grep rm sleep tr; do
	ln -s "$(command -v "$command")" "$stub_dir/$command"
done

write_info() {
	dev=$1
	label=$2
	hint_auto=$3
	hint_ignore=$4
	hint_system=$5
	id_usage=$6
	mount_points=$7
	has_fs=$8
	suffix=${9:-}
	key=$(printf '%s' "$dev" | tr '/-' '__')
	{
		printf '/org/freedesktop/UDisks2/block_devices/%s:\n' "${dev##*/}"
		printf '  org.freedesktop.UDisks2.Block:\n'
		printf '    Device:                     %s\n' "$dev"
		printf '    HintAuto:                   %s\n' "$hint_auto"
		printf '    HintIgnore:                 %s\n' "$hint_ignore"
		printf '    HintSystem:                 %s\n' "$hint_system"
		printf '    IdLabel:                    %s\n' "$label"
		printf '    IdUsage:                    %s\n' "$id_usage"
		if [ "$has_fs" = 1 ]; then
			printf '  org.freedesktop.UDisks2.Filesystem:\n'
			printf '    MountPoints:        %s\n' "$mount_points"
		fi
	} >"$state_dir/info_${key}${suffix}"
}

reset_state() {
	rm -f "$state_dir"/*
}

run_automount() {
	notify_flag=$1
	rc=0
	PATH="$stub_dir" \
		AUTOMOUNT_TEST_STATE="$state_dir" \
		AUTOMOUNT_NOTIFY="$notify_flag" \
		AUTOMOUNT_RETRY_COUNT=3 \
		AUTOMOUNT_RETRY_DELAY=0 \
		"$shell_bin" "$script" >"$test_dir/stdout" 2>"$test_dir/stderr" || rc=$?
	# Reaching EOF from udevadm monitor must exit non-zero so systemd restarts the unit.
	if [ "$rc" -ne 1 ]; then
		printf 'Expected automount to exit 1 on monitor EOF, got %s\n' "$rc" >&2
		cat "$test_dir/stderr" >&2
		exit 1
	fi
}

# 1. Startup scan + event handling + retries + removals + notification safety.
reset_state
cat >"$state_dir/lsblk.out" <<'EOF'
NAME="/dev/nvme0n1p2" RM="0" HOTPLUG="0" FSTYPE="ext4" MOUNTPOINTS="/"
NAME="/dev/sdb" RM="1" HOTPLUG="1" FSTYPE="" MOUNTPOINTS=""
NAME="/dev/sdb1" RM="1" HOTPLUG="1" FSTYPE="vfat" MOUNTPOINTS=""
NAME="/dev/sdb2" RM="1" HOTPLUG="1" FSTYPE="crypto_LUKS" MOUNTPOINTS=""
NAME="/dev/sdb3" RM="1" HOTPLUG="1" FSTYPE="swap" MOUNTPOINTS=""
NAME="/dev/sdb4" RM="1" HOTPLUG="1" FSTYPE="vfat" MOUNTPOINTS="/run/media/phuclee/Already"
NAME="/dev/sdc1" RM="0" HOTPLUG="1" FSTYPE="ext4" MOUNTPOINTS=""
EOF

write_info /dev/sdb1 "Boot USB" true false false filesystem "" 1
printf 'Mounted /dev/sdb1 at /run/media/phuclee/work at home\n' >"$state_dir/mount__dev_sdb1"

write_info /dev/sdc1 "" true false false filesystem "" 1
printf 'Mounted /dev/sdc1 at /run/media/phuclee/1234-ABCD\n' >"$state_dir/mount__dev_sdc1"

# /dev/sdd1 simulates udisksd race: attempt 1 fails info, attempt 2 lacks Filesystem, attempt 3 ready.
write_info /dev/sdd1 "-My \$(id) USB" true false false filesystem "" 0 "_2"
write_info /dev/sdd1 "-My \$(id) USB" true false false filesystem "" 1 "_3"
cat >"$state_dir/mount__dev_sdd1" <<'EOF'
GLib-WARNING: harmless stderr line
Mounted /dev/sdd1 at /run/media/phuclee/-My $(id) USB
EOF

# /dev/sde1 simulates card reader media insertion (ACTION=change + DISK_MEDIA_CHANGE=1).
write_info /dev/sde1 "SD_CARD" true false false filesystem "" 1
printf 'Mounted /dev/sde1 at /run/media/phuclee/SD_CARD\n' >"$state_dir/mount__dev_sde1"

# /dev/dm-0 (internal unlocked LUKS) must be ignored; /dev/dm-1 (removable unlocked LUKS) must be mounted.
write_info /dev/dm-0 "cryptroot" true false true filesystem "" 1
write_info /dev/dm-1 "SecretUSB" true false false filesystem "" 1
printf 'Mounted /dev/dm-1 at /run/media/phuclee/SecretUSB\n' >"$state_dir/mount__dev_dm_1"

# /dev/sdf1 simulates a device with HintAuto=false.
write_info /dev/sdf1 "NoAuto" false false false filesystem "" 1

# /dev/sdg1 simulates an AlreadyMounted race during udisksctl mount.
write_info /dev/sdg1 "RaceUSB" true false false filesystem "" 1
printf 'Error mounting /dev/sdg1: GDBus.Error:org.freedesktop.UDisks2.Error.AlreadyMounted\n' >"$state_dir/mount__dev_sdg1"
printf '1\n' >"$state_dir/mount_rc__dev_sdg1"

# /dev/sdh1 simulates a real mount failure.
write_info /dev/sdh1 "BrokenUSB" true false false filesystem "" 1
printf 'Error mounting /dev/sdh1: wrong fs type\n' >"$state_dir/mount__dev_sdh1"
printf '1\n' >"$state_dir/mount_rc__dev_sdh1"

# /dev/sdm1 has HintIgnore=true; /dev/sdn1 is already mounted in udisksctl info.
write_info /dev/sdm1 "IgnoredUSB" true true false filesystem "" 1
write_info /dev/sdn1 "MountedUSB" true false false filesystem "/run/media/phuclee/MountedUSB" 1

# /dev/sdp1 simulates a crafted multiline IdLabel trying to spoof HintSystem=false.
cat >"$state_dir/info__dev_sdp1" <<'EOF'
/org/freedesktop/UDisks2/block_devices/sdp1:
  org.freedesktop.UDisks2.Block:
    Device:                     /dev/sdp1
    HintAuto:                   true
    HintIgnore:                 false
    HintSystem:                 true
    IdLabel:                    Spoof
HintSystem: false
    HintSystem:                 false
    IdUsage:                    filesystem
  org.freedesktop.UDisks2.Filesystem:
    MountPoints:
EOF

cat >"$state_dir/udev.out" <<'EOF'
monitor will print the received events for:
UDEV - the event which udev sent out after rule processing

UDEV  [1.000000] add      /devices/usb/sdd1 (block)
ACTION=add
DEVNAME=/dev/sdd1
ID_FS_USAGE=filesystem

UDEV  [2.000000] change   /devices/usb/sdb1 (block)
ACTION=change
DEVNAME=/dev/sdb1
ID_FS_USAGE=filesystem

UDEV  [3.000000] change   /devices/usb/sde1 (block)
ACTION=change
DEVNAME=/dev/sde1
ID_FS_USAGE=filesystem
DISK_MEDIA_CHANGE=1

UDEV  [4.000000] change   /devices/virtual/dm-0 (block)
ACTION=change
DEVNAME=/dev/dm-0
ID_FS_USAGE=filesystem
DM_ACTIVATION=1

UDEV  [5.000000] change   /devices/virtual/dm-1 (block)
ACTION=change
DEVNAME=/dev/dm-1
ID_FS_USAGE=filesystem
DM_ACTIVATION=1

UDEV  [6.000000] add      /devices/usb/ignored (block)
ACTION=add
DEVNAME=/dev/sdi1
ID_FS_USAGE=filesystem
UDISKS_IGNORE=1

UDEV  [7.000000] add      /devices/usb/crypto (block)
ACTION=add
DEVNAME=/dev/sdj1
ID_FS_USAGE=crypto

UDEV  [8.000000] add      /devices/usb/noauto (block)
ACTION=add
DEVNAME=/dev/sdf1
ID_FS_USAGE=filesystem

UDEV  [9.000000] add      /devices/usb/race (block)
ACTION=add
DEVNAME=/dev/sdg1
ID_FS_USAGE=filesystem

UDEV  [10.000000] add     /devices/usb/broken (block)
ACTION=add
DEVNAME=/dev/sdh1
ID_FS_USAGE=filesystem

UDEV  [11.000000] remove  /devices/usb/sdb10 (block)
ACTION=remove
DEVNAME=/dev/sdb10
ID_FS_USAGE=filesystem

UDEV  [12.000000] remove  /devices/usb/sdb1 (block)
ACTION=remove
DEVNAME=/dev/sdb1
ID_FS_USAGE=filesystem

UDEV  [13.000000] remove  /devices/virtual/loop0 (block)
ACTION=remove
DEVNAME=/dev/loop0
ID_FS_USAGE=filesystem

UDEV  [14.000000] add     /devices/usb/noauto-udev (block)
ACTION=add
DEVNAME=/dev/sdk1
ID_FS_USAGE=filesystem
UDISKS_AUTO=0

UDEV  [15.000000] add     /devices/usb/system-udev (block)
ACTION=add
DEVNAME=/dev/sdl1
ID_FS_USAGE=filesystem
UDISKS_SYSTEM=1

UDEV  [16.000000] add     /devices/usb/hint-ignore (block)
ACTION=add
DEVNAME=/dev/sdm1
ID_FS_USAGE=filesystem

UDEV  [17.000000] add     /devices/usb/already-mounted (block)
ACTION=add
DEVNAME=/dev/sdn1
ID_FS_USAGE=filesystem

UDEV  [18.000000] add     /devices/usb/never-ready (block)
ACTION=add
DEVNAME=/dev/sdo1
ID_FS_USAGE=filesystem

UDEV  [19.000000] add     /devices/usb/spoof-label (block)
ACTION=add
DEVNAME=/dev/sdp1
ID_FS_USAGE=filesystem
EOF

run_automount 1

expected_mounts='/dev/sdb1
/dev/sdc1
/dev/sdd1
/dev/sde1
/dev/dm-1
/dev/sdg1
/dev/sdh1'
[ "$(cat "$state_dir/mounted.log")" = "$expected_mounts" ]

# UDISKS_IGNORE=1, ID_FS_USAGE=crypto, UDISKS_AUTO=0, and UDISKS_SYSTEM=1 must not invoke udisksctl.
if grep -qE '/dev/sd[ijkl]1' "$state_dir/udisksctl.log"; then
	printf 'Ignored udev event unexpectedly invoked udisksctl.\n' >&2
	cat "$state_dir/udisksctl.log" >&2
	exit 1
fi

# Retry exhaustion must try AUTOMOUNT_RETRY_COUNT times and give up cleanly.
[ "$(cat "$state_dir/info_count__dev_sdo1")" = 3 ]

cat >"$state_dir/expected_notifications" <<'EOF'
notify-send|-a|automount|-i|drive-removable-media|-u|normal|--|Mounted Boot USB|/run/media/phuclee/work at home
notify-send|-a|automount|-i|drive-removable-media|-u|normal|--|Mounted sdc1|/run/media/phuclee/1234-ABCD
notify-send|-a|automount|-i|drive-removable-media|-u|normal|--|Mounted -My $(id) USB|/run/media/phuclee/-My $(id) USB
notify-send|-a|automount|-i|drive-removable-media|-u|normal|--|Mounted SD_CARD|/run/media/phuclee/SD_CARD
notify-send|-a|automount|-i|drive-removable-media|-u|normal|--|Mounted SecretUSB|/run/media/phuclee/SecretUSB
notify-send|-a|automount|-i|drive-removable-media|-u|critical|--|Failed to mount BrokenUSB|Error mounting /dev/sdh1: wrong fs type
notify-send|-a|automount|-i|drive-removable-media|-u|normal|--|Removed Boot USB|/dev/sdb1
EOF
[ "$(cat "$state_dir/notify.log")" = "$(cat "$state_dir/expected_notifications")" ]

[ "$(cat "$test_dir/stderr")" = 'automount: failed to mount /dev/sdh1: Error mounting /dev/sdh1: wrong fs type' ]

# 2. With AUTOMOUNT_NOTIFY=0, mounting still works and no notifications are sent.
reset_state
write_info /dev/sdb1 "QuietUSB" true false false filesystem "" 1
cat >"$state_dir/udev.out" <<'EOF'
ACTION=add
DEVNAME=/dev/sdb1
ID_FS_USAGE=filesystem
EOF

run_automount 0
[ "$(cat "$state_dir/mounted.log")" = '/dev/sdb1' ]
[ ! -e "$state_dir/notify.log" ]
