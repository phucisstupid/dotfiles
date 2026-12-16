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
	printf "'"
	printf '%s' "$1" | sed "s/'/'\\\\''/g"
	printf "'"
}

display_path() {
	dir=$1
	while [ "$dir" != / ] && [ "${dir%/}" != "$dir" ]; do
		dir=${dir%/}
	done
	if [ -n "${HOME:-}" ]; then
		if [ "$dir" = "$HOME" ]; then
			printf '~\n'
			return
		elif [ "${dir#"$HOME"/}" != "$dir" ]; then
			printf '%s/%s\n' '~' "${dir#"$HOME"/}"
			return
		fi
	fi
	printf '%s\n' "$dir"
}

session_name_for_dir() {
	rel=$(display_path "$1")
	case "$rel" in
	*/*/*)
		base=${rel##*/}
		parent=${rel%/*}
		parent=${parent##*/}
		name="$parent/$base"
		;;
	*)
		name=$rel
		;;
	esac

	while :; do
		case "$name" in
		*.*) name="${name%%.*}_${name#*.}" ;;
		*:*) name="${name%%:*}_${name#*:}" ;;
		*) break ;;
		esac
	done
	printf '%s\n' "$name"
}

list_tmux() {
	raw=$(tmux list-sessions -F "#{session_last_attached}${tab}#{session_name}" 2>/dev/null) || return 0
	[ -n "$raw" ] || return 0
	sorted=$(printf '%s\n' "$raw" | sort -rn)
	while IFS="$tab" read -r _ts name; do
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
			sname=$(session_name_for_dir "$dir")
			case "$nl$skip_sessions$nl" in
			*"$nl$sname$nl"*) continue ;;
			esac
		fi
		label=$(display_path "$dir")
		printf 'dir%s%s  %s%s%s\n' "$tab" "$dir_icon" "$label" "$tab" "$dir"
	done <<EOF
$dirs
EOF
}

list_find() {
	root=${HOME:-.}
	if command -v fd >/dev/null 2>&1; then
		dirs=$(fd -H -d 2 -t d -E .Trash -E .git . "$root" 2>/dev/null) || return 0
	else
		dirs=$(find "$root" -maxdepth 2 -type d 2>/dev/null) || return 0
	fi
	[ -n "$dirs" ] || return 0
	while IFS= read -r dir; do
		[ -d "$dir" ] || continue
		dir=${dir%/}
		[ -n "$dir" ] || dir=/
		label=$(display_path "$dir")
		printf 'dir%s%s  %s%s%s\n' "$tab" "$dir_icon" "$label" "$tab" "$dir"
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
		tmux capture-pane -ep -t "=$target" 2>/dev/null || true
		;;
	dir)
		if command -v eza >/dev/null 2>&1; then
			eza --all --git --icons --color=always "$target" 2>/dev/null || true
		else
			ls -la "$target" 2>/dev/null || true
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
		case "$target" in
		"~") target=${HOME:-~} ;;
		"~"/*) target="${HOME:-~}/${target#"~"/}" ;;
		esac
		if tmux has-session -t "=$target" 2>/dev/null; then
			kind=tmux
		else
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
		name=$(session_name_for_dir "$target")
		if ! tmux has-session -t "=$name" 2>/dev/null; then
			tmux new-session -ds "$name" -c "$target"
		fi
		if command -v zoxide >/dev/null 2>&1; then
			zoxide add "$target" >/dev/null 2>&1 || true
		fi
	fi

	if [ -n "${TMUX:-}" ]; then
		tmux switch-client -t "=$name"
	else
		exec tmux attach-session -t "=$name"
	fi
}

pick_session() {
	popup_flag=""
	if [ "${1:-}" = --popup ]; then
		popup_flag="--height=100%"
	fi
	self_q=$(shell_quote "$self")
	selected=$(
		# shellcheck disable=SC2086
		list_mode all | fzf \
			$popup_flag \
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
	shift || true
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
