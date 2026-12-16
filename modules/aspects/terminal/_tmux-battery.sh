#!/bin/sh
set -eu

mode=${1:-pct}
tab=$(printf '\t')
pct=""
status=unknown

read_linux() {
	total=0
	count=0
	status=unknown

	for bat in "$sysfs"/*; do
		[ -r "$bat/type" ] || continue
		type=""
		IFS= read -r type <"$bat/type" || true
		[ "$type" = Battery ] || continue

		if [ -r "$bat/scope" ]; then
			scope=""
			IFS= read -r scope <"$bat/scope" || true
			[ "$scope" != Device ] || continue
		fi

		[ -r "$bat/capacity" ] || continue
		cap=""
		IFS= read -r cap <"$bat/capacity" || true
		case "$cap" in
		"" | *[!0-9]*) continue ;;
		esac
		cap=${cap#"${cap%%[!0]*}"}
		cap=${cap:-0}
		total=$((total + cap))
		count=$((count + 1))

		if [ -r "$bat/status" ]; then
			st=""
			IFS= read -r st <"$bat/status" || true
			case "$st" in
			Charging) status=charging ;;
			Full)
				if [ "$status" != charging ]; then
					status=charged
				fi
				;;
			"Not charging")
				if [ "$status" != charging ] && [ "$status" != charged ]; then
					status=attached
				fi
				;;
			Discharging)
				if [ "$status" = unknown ]; then
					status=discharging
				fi
				;;
			esac
		fi
	done

	[ "$count" -gt 0 ] || return 1
	pct=$((total / count))
}

read_darwin() {
	out=$(pmset -g batt 2>/dev/null) || return 1
	while IFS= read -r line; do
		case "$line" in
		*"%;"*)
			before_pct=${line%%"%;"*}
			pct=${before_pct##*"$tab"}
			pct=${pct##* }
			case "$pct" in
			"" | *[!0-9]*) return 1 ;;
			esac
			pct=${pct#"${pct%%[!0]*}"}
			pct=${pct:-0}
			rest=${line#*"%;"}
			rest=${rest#"${rest%%[![:space:]]*}"}
			case "$rest" in
			charging* | "finishing charge"*) status=charging ;;
			charged*) status=charged ;;
			"AC attached"* | "not charging"*) status=attached ;;
			discharging*) status=discharging ;;
			*) status=unknown ;;
			esac
			return 0
			;;
		esac
	done <<EOF
$out
EOF
	return 1
}

sysfs=${TMUX_BATTERY_SYSFS-/sys/class/power_supply}
if [ -n "$sysfs" ] && [ -d "$sysfs" ]; then
	read_linux || exit 0
elif command -v pmset >/dev/null 2>&1; then
	read_darwin || exit 0
else
	exit 0
fi

case "$mode" in
pct)
	printf '%s%%\n' "$pct"
	;;
icon)
	case "$status" in
	charging) printf '󰂄\n' ;;
	charged) printf '󰚥\n' ;;
	attached) printf '󱈑\n' ;;
	discharging)
		if [ "$pct" -ge 95 ]; then
			printf '󰁹\n'
		elif [ "$pct" -ge 80 ]; then
			printf '󰂁\n'
		elif [ "$pct" -ge 65 ]; then
			printf '󰁿\n'
		elif [ "$pct" -ge 50 ]; then
			printf '󰁾\n'
		elif [ "$pct" -ge 35 ]; then
			printf '󰁽\n'
		elif [ "$pct" -ge 20 ]; then
			printf '󰁼\n'
		elif [ "$pct" -ge 10 ]; then
			printf '󰁻\n'
		else
			printf '󰁺\n'
		fi
		;;
	*) printf '󰂑\n' ;;
	esac
	;;
*)
	printf 'Usage: tmux-battery [icon|pct]\n' >&2
	exit 1
	;;
esac
