#!/bin/sh
set -eu

self=${TMUX_SCRIPT_SELF:-$0}
tab=$(printf '\t')
esc=$(printf '\033')
nl='
'
tmux_icon="${esc}[36m${esc}[0m"
dir_icon="${esc}[34m${esc}[0m"

shell_quote() {
	q_val=$1
	q_out="'"
	while :; do
		case "$q_val" in
		*"'"*)
			q_out="${q_out}${q_val%%"'"*}'\\''"
			q_val=${q_val#*"'"}
			;;
		*)
			q_out="${q_out}${q_val}'"
			break
			;;
		esac
	done
}

display_path() {
	dp_dir=$1
	while [ "$dp_dir" != / ] && [ "${dp_dir%/}" != "$dp_dir" ]; do
		dp_dir=${dp_dir%/}
	done
	if [ -n "${HOME:-}" ]; then
		if [ "$dp_dir" = "$HOME" ]; then
			display_out='~'
			return
		elif [ "${dp_dir#"$HOME"/}" != "$dp_dir" ]; then
			display_out='~'"/${dp_dir#"$HOME"/}"
			return
		fi
	fi
	display_out=$dp_dir
}

session_name_for_dir() {
	display_path "$1"
	sn_rel=$display_out
	case "$sn_rel" in
	*/*/*)
		sn_base=${sn_rel##*/}
		sn_parent=${sn_rel%/*}
		sn_parent=${sn_parent##*/}
		sn_name="$sn_parent/$sn_base"
		;;
	*)
		sn_name=$sn_rel
		;;
	esac

	while :; do
		case "$sn_name" in
		*.*) sn_name="${sn_name%%.*}_${sn_name#*.}" ;;
		*:*) sn_name="${sn_name%%:*}_${sn_name#*:}" ;;
		*) break ;;
		esac
	done
	session_out=$sn_name
}

run_clean_tmux() {
	tmux_bin=$(command -v tmux)
	if [ "${TMUX_SCRIPT_ORIG_PATH+set}" = set ]; then
		env -u TMUX_SCRIPT_SELF -u TMUX_SCRIPT_ORIG_PATH PATH="$TMUX_SCRIPT_ORIG_PATH" "$tmux_bin" "$@"
	else
		env -u TMUX_SCRIPT_SELF "$tmux_bin" "$@"
	fi
}

exec_clean_tmux() {
	tmux_bin=$(command -v tmux)
	if [ "${TMUX_SCRIPT_ORIG_PATH+set}" = set ]; then
		exec env -u TMUX_SCRIPT_SELF -u TMUX_SCRIPT_ORIG_PATH PATH="$TMUX_SCRIPT_ORIG_PATH" "$tmux_bin" "$@"
	else
		exec env -u TMUX_SCRIPT_SELF "$tmux_bin" "$@"
	fi
}

list_tmux() {
	raw=$(tmux list-sessions -F '#{?session_last_attached,#{session_last_attached},0}:#{session_name}' 2>/dev/null) || return 0
	[ -n "$raw" ] || return 0
	sorted=$(printf '%s\n' "$raw" | sort -t : -k1,1rn)
	while IFS= read -r line; do
		case "$line" in
		*:*) ;;
		*) continue ;;
		esac
		name=${line#*:}
		[ -n "$name" ] || continue
		printf 'tmux%s%s  %s%s%s\n' "$tab" "$tmux_icon" "$name" "$tab" "$name"
	done <<EOF
$sorted
EOF
}

list_zoxide() {
	skip_sessions=${1:-}
	dirs=$(zoxide query -l 2>/dev/null) || return 0
	[ -n "$dirs" ] || return 0
	while IFS= read -r dir; do
		[ -d "$dir" ] || continue
		if [ -n "$skip_sessions" ]; then
			session_name_for_dir "$dir"
			case "$nl$skip_sessions$nl" in
			*"$nl$session_out$nl"*) continue ;;
			esac
			label=$display_out
		else
			display_path "$dir"
			label=$display_out
		fi
		printf 'dir%s%s  %s%s%s\n' "$tab" "$dir_icon" "$label" "$tab" "$dir"
	done <<EOF
$dirs
EOF
}

list_find() {
	root=${HOME:-.}
	if command -v fd >/dev/null 2>&1; then
		dirs=$(fd -H -d 2 -t d -E .Trash -E .git . "$root" 2>/dev/null) || true
	else
		dirs=$(find "$root" -maxdepth 2 -type d 2>/dev/null) || true
	fi
	[ -n "$dirs" ] || return 0
	while IFS= read -r dir; do
		[ -d "$dir" ] || continue
		dir=${dir%/}
		[ -n "$dir" ] || dir=/
		display_path "$dir"
		printf 'dir%s%s  %s%s%s\n' "$tab" "$dir_icon" "$display_out" "$tab" "$dir"
	done <<EOF
$dirs
EOF
}

list_mode() {
	case "${1:-all}" in
	all | -a)
		active=$(tmux list-sessions -F '#{session_name}' 2>/dev/null || true)
		list_tmux
		list_zoxide "$active"
		;;
	tmux | -t)
		list_tmux
		;;
	zoxide | -z)
		list_zoxide ""
		;;
	find | -f)
		list_find
		;;
	*)
		printf 'Usage: sesh list [all|tmux|zoxide|find]\n' >&2
		exit 1
		;;
	esac
}

preview_entry() {
	kind=$1
	target=$2
	case "$kind" in
	tmux)
		tmux capture-pane -ep -t "=$target:" 2>/dev/null || true
		;;
	dir)
		if command -v eza >/dev/null 2>&1; then
			eza --all --git --icons --color=always -- "$target" 2>/dev/null || true
		else
			ls -la -- "$target" 2>/dev/null || true
		fi
		;;
	esac
}

kill_entry() {
	kind=$1
	target=$2
	if [ "$kind" = tmux ] && [ -n "$target" ]; then
		tmux kill-session -t "=$target" 2>/dev/null || true
	fi
}

connect_target() {
	if [ "$#" -eq 2 ]; then
		kind=$1
		target=$2
	elif [ "$#" -eq 1 ]; then
		kind=""
		target=$1
	else
		printf 'Usage: sesh connect [tmux|dir] <target>\n' >&2
		exit 1
	fi

	[ -n "$target" ] || return 0

	if [ -z "$kind" ]; then
		if tmux has-session -t "=$target" 2>/dev/null; then
			kind=tmux
		else
			case "$target" in
			"~") target=${HOME:-~} ;;
			"~"/*) target="${HOME:-~}/${target#"~"/}" ;;
			esac
			kind=dir
		fi
	fi

	if [ "$kind" = tmux ]; then
		name=$target
	else
		[ -d "$target" ] || {
			printf 'sesh: directory not found: %s\n' "$target" >&2
			exit 1
		}
		target=$(cd -- "$target" && pwd -P)
		session_name_for_dir "$target"
		name=$session_out
		if ! tmux has-session -t "=$name" 2>/dev/null; then
			run_clean_tmux new-session -ds "$name" -c "$target"
		fi
		if command -v zoxide >/dev/null 2>&1; then
			zoxide add -- "$target" >/dev/null 2>&1 || true
		fi
	fi

	if [ -n "${TMUX:-}" ]; then
		tmux switch-client -t "=$name"
	else
		exec_clean_tmux attach-session -t "=$name"
	fi
}

pick_session() {
	popup_mode=${1:-}
	shell_quote "$self"
	self_q=$q_out
	set --
	if [ "$popup_mode" = --popup ]; then
		set -- --height=100%
	fi
	selected=$(
		list_mode all | SHELL=/bin/sh fzf "$@" \
			--delimiter="$tab" \
			--with-nth=2 \
			--no-sort \
			--ansi \
			--border-label=' sesh ' \
			--prompt='⚡  ' \
			--header='^a all  ^t tmux  ^x zoxide  ^f find  ^d kill' \
			--bind='tab:down,btab:up' \
			--bind="ctrl-a:change-prompt(⚡  )+reload($self_q list all)" \
			--bind="ctrl-t:change-prompt(  )+reload($self_q list tmux)" \
			--bind="ctrl-x:change-prompt(  )+reload($self_q list zoxide)" \
			--bind="ctrl-f:change-prompt(  )+reload($self_q list find)" \
			--bind="ctrl-d:execute-silent($self_q kill {1} {3})+change-prompt(⚡  )+reload($self_q list all)" \
			--preview-window='right:55%' \
			--preview="$self_q preview {1} {3}"
	) || exit 0

	[ -n "$selected" ] || exit 0
	IFS="$tab" read -r kind _label target <<EOF
$selected
EOF
	connect_target "$kind" "$target"
}

case "${1:-pick}" in
pick)
	if [ "$#" -gt 0 ]; then
		shift
	fi
	pick_session "${1:-}"
	;;
list)
	shift
	list_mode "${1:-all}"
	;;
preview)
	[ "$#" -eq 3 ] || {
		printf 'Usage: sesh preview <tmux|dir> <target>\n' >&2
		exit 1
	}
	preview_entry "$2" "$3"
	;;
kill)
	[ "$#" -eq 3 ] || {
		printf 'Usage: sesh kill <tmux|dir> <target>\n' >&2
		exit 1
	}
	kill_entry "$2" "$3"
	;;
connect)
	shift
	connect_target "$@"
	;;
last)
	tmux switch-client -l
	;;
*)
	printf 'Usage: sesh [pick|list|preview|connect|kill|last]\n' >&2
	exit 1
	;;
esac
