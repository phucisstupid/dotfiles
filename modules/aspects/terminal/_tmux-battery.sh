#!/bin/sh
set -eu

sysfs=${TMUX_BATTERY_SYSFS-/sys/class/power_supply}
status=unknown

# sysfs exposes one value per file. Keep these reads in the shell.
read_attr() {
	value=
	[ -r "$bat/$1" ] && IFS= read -r value <"$bat/$1" || :
}

read_linux() {
	total=0
	count=0
	for bat in "$sysfs"/*; do
		read_attr type
		[ "$value" = Battery ] || continue
		read_attr scope
		[ "$value" != Device ] || continue
		read_attr capacity
		case "$value" in "" | *[!0-9]*) continue ;; esac
		# Remove leading zeroes before shell arithmetic.
		cap=${value#"${value%%[!0]*}"}
		total=$((total + ${cap:-0}))
		count=$((count + 1))

		# On multi-battery machines, charging takes precedence over full.
		read_attr status
		case "$value" in
		Charging) status=charging ;;
		Full) [ "$status" = charging ] || status=charged ;;
		"Not charging")
			if [ "$status" != charging ] && [ "$status" != charged ]; then status=attached; fi
			;;
		Discharging) [ "$status" != unknown ] || status=discharging ;;
		esac
	done
	[ "$count" -gt 0 ] || return 1
	pct=$((total / count))
}

read_macos() {
	out=$(pmset -g batt 2>/dev/null) || return 1
	case "$out" in *'%;'*) ;; *) return 1 ;; esac
	before=${out%%'%;'*}
	pct=${before##*[[:space:]]}
	case "$pct" in "" | *[!0-9]*) return 1 ;; esac
	pct=${pct#"${pct%%[!0]*}"}
	pct=${pct:-0}
	rest=${out#*'%;'}
	case "${rest#"${rest%%[![:space:]]*}"}" in
	charging* | "finishing charge"*) status=charging ;;
	charged*) status=charged ;;
	"AC attached"* | "not charging"*) status=attached ;;
	discharging*) status=discharging ;;
	esac
}

if [ -n "$sysfs" ] && [ -d "$sysfs" ]; then
	read_linux || exit 0
elif command -v pmset >/dev/null; then
	read_macos || exit 0
else
	exit 0
fi

case "${1:-pct}" in
pct)
	printf '%s%%\n' "$pct"; exit 0
	;;
icon) ;;
*)
	echo 'Usage: tmux-battery [icon|pct]' >&2; exit 1
	;;
esac

case "$status" in
charging) echo '󰂄' ;;
charged) echo '󰚥' ;;
attached) echo '󱈑' ;;
discharging)
	if [ "$pct" -ge 95 ]; then
		echo '󰁹'
	elif [ "$pct" -ge 80 ]; then
		echo '󰂁'
	elif [ "$pct" -ge 65 ]; then
		echo '󰁿'
	elif [ "$pct" -ge 50 ]; then
		echo '󰁾'
	elif [ "$pct" -ge 35 ]; then
		echo '󰁽'
	elif [ "$pct" -ge 20 ]; then
		echo '󰁼'
	elif [ "$pct" -ge 10 ]; then
		echo '󰁻'
	else
		echo '󰁺'
	fi
	;;
*) echo '󰂑' ;;
esac
