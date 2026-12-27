#!/bin/sh
set -eu

tab=$(printf '\t')
nl='
'
tmux_icon=$(printf '\033[36m\033[0m')
dir_icon=$(printf '\033[34m\033[0m')

# Use the same short path for the picker and for naming new sessions.
describe_dir() {
	label=$1
	while [ "$label" != / ] && [ "$label" != "${label%/}" ]; do
		label=${label%/}
	done
	if [ -n "${HOME:-}" ]; then
		case "$label" in
		"$HOME") label='~' ;;
		"$HOME"/*) label='~'"/${label#"$HOME"/}" ;;
		esac
	fi
	name=$label
	case "$label" in
	*/*/*)
		parent=${label%/*}
		name=${parent##*/}/${label##*/}
		;;
	esac
	# tmux reserves dots and colons in target names.
	while :; do
		case "$name" in
		*.*) name="${name%%.*}_${name#*.}" ;;
		*:*) name="${name%%:*}_${name#*:}" ;;
		*) break ;;
		esac
	done
}

list_dirs() {
	while IFS= read -r dir; do
		[ -d "$dir" ] || continue
		if [ "$dir" != / ]; then dir=${dir%/}; fi
		describe_dir "$dir"
		case "$nl$1$nl" in *"$nl$name$nl"*) continue ;; esac
		printf 'dir\t%s  %s\t%s\n' "$dir_icon" "$label" "$dir"
	done
}

list_entries() {
	sessions=
	case "$1" in
	all | -a | tmux | -t)
		sessions=$(tmux list-sessions -F '#{?session_last_attached,#{session_last_attached},0}:#{session_name}' 2>/dev/null |
			sort -t: -k1,1rn | cut -d: -f2-)
		printf '%s\n' "$sessions" | while IFS= read -r session; do
			[ -n "$session" ] || continue
			printf 'tmux\t%s  %s\t%s\n' "$tmux_icon" "$session" "$session"
		done
		case "$1" in tmux | -t) return 0 ;; esac
		;;
	zoxide | -z) ;;
	find | -f)
		if command -v fd >/dev/null; then
			fd -H -d 2 -t d -E .Trash -E .git . "${HOME:-.}" 2>/dev/null
		else
			find "${HOME:-.}" -maxdepth 2 -type d 2>/dev/null
		fi | list_dirs ""
		return
		;;
	*)
		echo 'Usage: sesh list [all|tmux|zoxide|find]' >&2; exit 1
		;;
	esac
	zoxide query -l 2>/dev/null | list_dirs "$sessions"
}

# Resolve tmux with the Nix wrapper's tools, then restore the user's environment.
exec_tmux() {
	tmux_bin=$(command -v tmux)
	if [ "${TMUX_SCRIPT_ORIG_PATH+set}" = set ]; then
		export PATH="$TMUX_SCRIPT_ORIG_PATH"
	fi
	unset TMUX_SCRIPT_SELF TMUX_SCRIPT_ORIG_PATH
	exec "$tmux_bin" "$@"
}

connect() {
	case "$#" in
	1)
		target=$1
		kind=dir
		if tmux has-session -t "=$target" 2>/dev/null; then
			kind=tmux
		else
			case "$target" in
			'~') target=${HOME:-~} ;;
			"~"/*) target=${HOME:-~}/${target#"~"/} ;;
			esac
		fi
		;;
	2)
		kind=$1
		target=$2
		;;
	*)
		echo 'Usage: sesh connect [tmux|dir] <target>' >&2; exit 1
		;;
	esac
	[ -n "$target" ] || return 0
	if [ "$kind" = tmux ]; then
		name=$target
	else
		[ -d "$target" ] || {
			printf 'sesh: directory not found: %s\n' "$target" >&2; exit 1
		}
		target=$(CDPATH='' cd -- "$target" && pwd -P)
		describe_dir "$target"
		if ! tmux has-session -t "=$name" 2>/dev/null; then
			(exec_tmux new-session -ds "$name" -c "$target")
		fi
		zoxide add -- "$target" >/dev/null 2>&1 || :
	fi

	if [ -n "${TMUX:-}" ]; then
		exec tmux switch-client -t "=$name"
	fi
	exec_tmux attach-session -t "=$name"
}

pick() {
	if [ "$1" = --popup ]; then set -- --height=100%; else set --; fi
	# fzf runs these bindings in a child shell. Keep paths out of command text.
	# shellcheck disable=SC2016
	selected=$(
		list_entries all | TMUX_SCRIPT_SELF="${TMUX_SCRIPT_SELF:-$0}" SHELL=/bin/sh fzf "$@" \
			--delimiter="$tab" --with-nth=2 --no-sort --ansi \
			--border-label=' sesh ' --prompt='⚡  ' \
			--header='^a all  ^t tmux  ^x zoxide  ^f find  ^d kill' \
			--bind='tab:down,btab:up' \
			--bind='ctrl-a:change-prompt(⚡  )+reload("$TMUX_SCRIPT_SELF" list all)' \
			--bind='ctrl-t:change-prompt(  )+reload("$TMUX_SCRIPT_SELF" list tmux)' \
			--bind='ctrl-x:change-prompt(  )+reload("$TMUX_SCRIPT_SELF" list zoxide)' \
			--bind='ctrl-f:change-prompt(  )+reload("$TMUX_SCRIPT_SELF" list find)' \
			--bind='ctrl-d:execute-silent("$TMUX_SCRIPT_SELF" kill {1} {3})+change-prompt(⚡  )+reload("$TMUX_SCRIPT_SELF" list all)' \
			--preview-window='right:55%' --preview='"$TMUX_SCRIPT_SELF" preview {1} {3}'
	) || exit 0
	[ -n "$selected" ] || exit 0
	IFS="$tab" read -r kind _label target <<EOF
$selected
EOF
	connect "$kind" "$target"
}

case "${1:-pick}" in
pick) pick "${2:-}" ;;
list) list_entries "${2:-all}" ;;
connect)
	shift
	connect "$@"
	;;
last) exec tmux switch-client -l ;;
preview | kill)
	[ "$#" -eq 3 ] || {
		echo "Usage: sesh $1 <tmux|dir> <target>" >&2; exit 1
	}
	case "$1:$2" in
	kill:tmux)
		[ -n "$3" ] || exit 0
		tmux kill-session -t "=$3" 2>/dev/null || :
		;;
	preview:tmux) tmux capture-pane -ep -t "=$3:" 2>/dev/null || : ;;
	preview:dir)
		if command -v eza >/dev/null; then
			eza --all --git --icons --color=always -- "$3" 2>/dev/null || :
		else
			ls -la -- "$3" 2>/dev/null || :
		fi
		;;
	esac
	;;
*)
	echo 'Usage: sesh [pick|list|preview|connect|kill|last]' >&2; exit 1
	;;
esac
