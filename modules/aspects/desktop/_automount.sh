#!/bin/sh
set -eu

tab=$(printf '\t')
nl='
'
mounted=""

strip_ws() {
	val=$1
	val=${val#"${val%%[![:space:]]*}"}
	val=${val%"${val##*[![:space:]]}"}
}

notify() {
	[ "${AUTOMOUNT_NOTIFY:-0}" = 1 ] || return 0
	command -v notify-send >/dev/null 2>&1 || return 0
	urgency=$1
	shift
	notify-send -a automount -i drive-removable-media -u "$urgency" -- "$@" >/dev/null 2>&1 || true
}

forget_mount() {
	target=$1
	removed_title=""
	next_mounted=""
	while IFS= read -r entry; do
		[ -n "$entry" ] || continue
		case "$entry" in
		"$target$tab"*)
			removed_title=${entry#*"$tab"}
			;;
		*)
			next_mounted="${next_mounted}${entry}${nl}"
			;;
		esac
	done <<EOF
$mounted
EOF
	mounted=$next_mounted
}

remember_mount() {
	forget_mount "$1"
	mounted="${mounted}${1}${tab}${2}${nl}"
}

on_remove() {
	forget_mount "$1"
	if [ -n "$removed_title" ]; then
		notify normal "Removed $removed_title" "$1"
	fi
}

# Returns 0 when eligible and unmounted, 1 when ineligible or mounted, 2 when udisks2 is not ready yet.
check_device() {
	dev=$1
	info=$(LC_ALL=C udisksctl info -b "$dev" 2>/dev/null) || return 2

	iface=""
	has_fs=0
	hint_auto=""
	hint_ignore=""
	hint_system=""
	id_usage=""
	mount_points=""
	dev_label=""

	while IFS= read -r info_line; do
		case "$info_line" in
		"  org.freedesktop.UDisks2."*:)
			strip_ws "$info_line"
			iface=${val%:}
			if [ "$iface" = org.freedesktop.UDisks2.Filesystem ]; then
				has_fs=1
			fi
			;;
		"    HintAuto:"*)
			if [ "$iface" = org.freedesktop.UDisks2.Block ] && [ -z "$hint_auto" ]; then
				strip_ws "${info_line#"    HintAuto:"}"
				hint_auto=$val
			fi
			;;
		"    HintIgnore:"*)
			if [ "$iface" = org.freedesktop.UDisks2.Block ] && [ -z "$hint_ignore" ]; then
				strip_ws "${info_line#"    HintIgnore:"}"
				hint_ignore=$val
			fi
			;;
		"    HintSystem:"*)
			if [ "$iface" = org.freedesktop.UDisks2.Block ] && [ -z "$hint_system" ]; then
				strip_ws "${info_line#"    HintSystem:"}"
				hint_system=$val
			fi
			;;
		"    IdLabel:"*)
			if [ "$iface" = org.freedesktop.UDisks2.Block ]; then
				strip_ws "${info_line#"    IdLabel:"}"
				dev_label=$val
			fi
			;;
		"    IdUsage:"*)
			if [ "$iface" = org.freedesktop.UDisks2.Block ]; then
				strip_ws "${info_line#"    IdUsage:"}"
				id_usage=$val
			fi
			;;
		"    MountPoints:"*)
			if [ "$iface" = org.freedesktop.UDisks2.Filesystem ]; then
				strip_ws "${info_line#"    MountPoints:"}"
				mount_points=$val
			fi
			;;
		esac
	done <<EOF
$info
EOF

	if [ "$hint_auto" != true ] || [ "$hint_ignore" != false ] || [ "$hint_system" != false ]; then
		return 1
	fi
	if [ -n "$id_usage" ] && [ "$id_usage" != filesystem ]; then
		return 1
	fi
	if [ "$has_fs" -ne 1 ]; then
		return 2
	fi
	if [ -n "$mount_points" ]; then
		return 1
	fi
	return 0
}

mount_device() {
	dev=$1
	case "$dev" in
	/dev/*) ;;
	*) return 0 ;;
	esac

	retries=${AUTOMOUNT_RETRY_COUNT:-5}
	delay=${AUTOMOUNT_RETRY_DELAY:-0.2}
	attempt=0

	while :; do
		rc=0
		check_device "$dev" || rc=$?
		case "$rc" in
		0) break ;;
		1) return 0 ;;
		*)
			attempt=$((attempt + 1))
			if [ "$attempt" -ge "$retries" ]; then
				return 0
			fi
			sleep "$delay"
			;;
		esac
	done

	title=${dev_label:-${dev##*/}}
	if out=$(LC_ALL=C udisksctl mount --no-user-interaction -b "$dev" 2>&1); then
		mount_point=$out
		while IFS= read -r out_line; do
			case "$out_line" in
			"Mounted "*" at "*)
				mount_point=${out_line#*" at "}
				break
				;;
			esac
		done <<EOF
$out
EOF
		remember_mount "$dev" "$title"
		notify normal "Mounted $title" "$mount_point"
	else
		case "$out" in
		*AlreadyMounted*) return 0 ;;
		esac
		printf '%s\n' "automount: failed to mount $dev: $out" >&2
		notify critical "Failed to mount $title" "$out"
	fi
}

mount_existing() {
	devices=$(lsblk -Pnpo NAME,RM,HOTPLUG,FSTYPE,MOUNTPOINTS 2>/dev/null) || return 0
	while IFS= read -r lsblk_line; do
		case "$lsblk_line" in
		*' RM="1" '* | *' HOTPLUG="1" '*)
			case "$lsblk_line" in
			*' FSTYPE="" '* | *' FSTYPE="crypto_LUKS" '* | *' FSTYPE="swap" '*) continue ;;
			esac
			case "$lsblk_line" in
			*' MOUNTPOINTS=""')
				dev=${lsblk_line#NAME=\"}
				dev=${dev%%\"*}
				mount_device "$dev"
				;;
			esac
			;;
		esac
	done <<EOF
$devices
EOF
}

reset_event() {
	action=""
	devname=""
	fs_usage=""
	udisks_ignore=""
	udisks_auto=""
	udisks_system=""
	media_change=""
	dm_activation=""
}

handle_event() {
	[ -n "$devname" ] || return 0

	case "$action" in
	add) ;;
	change)
		if [ "$media_change" != 1 ] && [ "$dm_activation" != 1 ]; then
			return 0
		fi
		;;
	remove)
		on_remove "$devname"
		return 0
		;;
	*)
		return 0
		;;
	esac

	if [ "$fs_usage" != filesystem ] || [ "$udisks_ignore" = 1 ] || [ "$udisks_auto" = 0 ] || [ "$udisks_system" = 1 ]; then
		return 0
	fi

	mount_device "$devname"
}

udevadm monitor --udev --subsystem-match=block --property | {
	reset_event
	scanned=0
	in_header=0
	while IFS= read -r line; do
		if [ "$scanned" -eq 0 ]; then
			case "$line" in
			"monitor will print"*)
				in_header=1
				continue
				;;
			"")
				if [ "$in_header" -eq 1 ]; then
					mount_existing
					scanned=1
					continue
				fi
				;;
			*)
				if [ "$in_header" -eq 1 ]; then
					continue
				fi
				mount_existing
				scanned=1
				;;
			esac
		fi
		case "$line" in
		"")
			handle_event
			reset_event
			;;
		ACTION=*) action=${line#ACTION=} ;;
		DEVNAME=*) devname=${line#DEVNAME=} ;;
		ID_FS_USAGE=*) fs_usage=${line#ID_FS_USAGE=} ;;
		UDISKS_IGNORE=*) udisks_ignore=${line#UDISKS_IGNORE=} ;;
		UDISKS_AUTO=*) udisks_auto=${line#UDISKS_AUTO=} ;;
		UDISKS_SYSTEM=*) udisks_system=${line#UDISKS_SYSTEM=} ;;
		DISK_MEDIA_CHANGE=*) media_change=${line#DISK_MEDIA_CHANGE=} ;;
		DM_ACTIVATION=*) dm_activation=${line#DM_ACTIVATION=} ;;
		esac
	done
	if [ "$scanned" -eq 0 ]; then
		mount_existing
	fi
	handle_event
	exit 1
}
