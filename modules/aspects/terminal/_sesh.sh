#!/bin/sh
set -eu

tab=$(printf '\t')
nl='
'
tmux_icon=$(printf '\033[36m\033[0m')
current_icon=$(printf '\033[32m●\033[0m')
dir_icon=$(printf '\033[34m\033[0m')
# Expand the bar's automatic name for each pane, including inactive splits.
pane_label='#{?#{n:@sesh-task},#{@sesh-task},#{E:automatic-rename-format}}'
client=
self=${TMUX_SCRIPT_SELF:-$0}

# Only the middle field is visible. Always act on the original target.
row() {
	printf '%s\t%s  %-*s  \033[2m%s\033[0m\t%s\n' "$1" "$2" "$label_width" "$3" "$4" "$5"
}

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

# Every live pane is a destination. A folder is useful only if it opens a new one.
list_entries() {
	label_width=18
	if [ "${expanded:-0}" -eq 1 ]; then label_width=10; fi
	open=$nl
	seen=$nl
	# tmux orders panes within each window. Rank visits across all sessions too.
	activity='#{?@sesh-visited,#{@sesh-visited},#{pane_last_output_time}}'
	panes=$(
		tmux list-panes -a -r -O activity -F "0$activity$tab#D$tab#{session_id}$tab#S:#I.#P$tab#{?pane_current_command,#{pane_current_command},shell}$tab#{pane_current_path}$tab$pane_label" 2>/dev/null |
			LC_ALL=C sort -s -k1,1nr
	)
	while IFS="$tab" read -r _time pane sid location program dir label; do
		[ -n "$pane" ] || continue
		session=${location%:*}
		open="$open$session$nl$dir$nl"
		# A window linked into several sessions still has the same pane IDs.
		case "$seen" in *"$nl$pane$nl"*) continue ;; esac
		seen="$seen$pane$nl"
		folder=${dir##*/}
		folder=${folder:-/}
		label=${label:-$program}
		if [ "$label" != "$folder" ]; then
			case "$session" in
			"$folder" | */"$folder") ;;
			*) location="$folder  $location" ;;
			esac
			if [ "$label" != "$program" ]; then location="$location  ·  $program"; fi
		fi
		icon=$tmux_icon
		if [ "$pane" = "${origin:-${TMUX_PANE:-}}" ]; then icon=$current_icon; fi
		row task "$icon" "$label" "$location" "$pane$tab$sid"
	done <<EOF
$panes
EOF

	zoxide query -l 2>/dev/null | while IFS= read -r dir; do
		[ -d "$dir" ] || continue
		if [ "$dir" != / ]; then dir=${dir%/}; fi
		describe_dir "$dir"
		case "$open" in *"$nl$dir$nl"* | *"$nl$name$nl"*) continue ;; esac
		open="$open$dir$nl"
		case "$label" in
		/*/* | '~'/*) row dir "$dir_icon" "${label##*/}" "${label%/*}" "$dir" ;;
		*) row dir "$dir_icon" "$label" "" "$dir" ;;
		esac
	done
}

back() {
	pane=$(tmux show-options -gqv "@sesh-back-$1")
	[ -n "$pane" ] || return 0
	tmux switch-client -c "$1" -t "$pane" 2>/dev/null ||
		tmux display-message -c "$1" 'Previous pane closed'
	tmux set-option -gu "@sesh-back-$1"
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

# Use an exact pane target whether attaching from the shell or jumping in tmux.
visit() {
	[ -n "$1" ] || return 0
	if [ -n "$client" ]; then
		[ "$1" != "$origin" ] || return 0
		exec tmux switch-client -c "$client" -t "$1" \; set-option -g "@sesh-back-$client" "$origin"
	fi
	if [ -n "${TMUX:-}" ]; then
		exec tmux switch-client -t "$1"
	fi
	exec_tmux attach-session -t "$1"
}

connect() {
	target=$1
	case "$target" in
	'~') target=${HOME:-~} ;;
	"~"/*) target=${HOME:-~}/${target#"~"/} ;;
	esac
	[ -d "$target" ] || {
		printf 'sesh: directory not found: %s\n' "$target" >&2
		exit 1
	}
	target=$(CDPATH='' cd -- "$target" && pwd -P)
	describe_dir "$target"
	if ! tmux has-session -t "=$name" 2>/dev/null; then
		(exec_tmux new-session -ds "$name" -c "$target")
	fi
	zoxide add -- "$target" >/dev/null 2>&1 || :
	if [ -n "$client" ]; then
		visit "$(tmux display-message -p -t "=$name:" '#{pane_id}')"
	else
		visit "=$name"
	fi
}

# Use the same layout for a tmux popup and for a standalone terminal.
finder() {
	w=$1
	h=$2
	shift 2
	if [ -n "$client" ]; then
		[ "$w" -le "$width" ] || w=$width
		[ "$h" -le "$height" ] || h=$height
		set -- --tmux="center,$w,$h" "$@"
	elif [ "$h" -lt "$height" ]; then
		margin=0
		if [ "$width" -gt "$w" ]; then margin=$(((width - w) / 2)); fi
		set -- --height="$h" --margin="0,$margin" "$@"
	fi
	# A single action or a restored search with one match still needs confirmation.
	TMUX_SCRIPT_SELF="$self" SHELL=/bin/sh fzf "$@" --layout=reverse --ansi --no-sort --no-select-1 \
		--border=rounded --padding=0,1 --border-label-pos=-3:bottom \
		--pointer='›' --gutter=' ' --highlight-line --no-scrollbar --bind='tab:down,btab:up' \
		--color="border:8,label:7:dim,info:8,prompt:5:bold,pointer:5,hl:6:bold,hl+:6:bold,fg+:-1,bg+:${surface:-236}"
}

# The same pane can be linked into several sessions. Use the session in its row.
confirm_kill() {
	pane=$1
	sid=$2
	[ -n "$pane" ] && [ -n "$sid" ] || return 0
	info=$(tmux list-panes -s -t "$sid" -f "#{==:#{pane_id},$pane}" \
		-F "#{session_windows}:#{window_panes}$tab#S:#I.#P$tab$pane_label" 2>/dev/null) || return 0
	[ -n "$info" ] || return 0
	IFS="$tab" read -r counts location task <<EOF
$info
EOF
	choice=$(
		{
			# Killing the only pane would also close the session.
			if [ "$counts" != 1:1 ]; then
				printf 'pane\tKill pane      %s   \033[2m%s\033[0m\n' "$location" "$task"
			fi
			printf 'session\tKill session   %s   \033[2mall windows\033[0m\n' "${location%:*}"
		} | finder 64 4 --no-input --no-info --delimiter="$tab" --with-nth=2 --accept-nth=1 \
			--border-label=' Enter Confirm   Esc Cancel '
	) || return 0
	case "$choice" in
	pane) tmux kill-pane -t "$pane" ;;
	session) tmux kill-session -t "$sid" ;;
	*) return 0 ;;
	esac
	query=
}

pick() {
	width=72
	height=24
	if [ -n "${TMUX:-}" ]; then
		client=${1:-$(tmux display-message -p '#{client_name}')}
		origin=${2:-${TMUX_PANE:-$(tmux display-message -p '#{pane_id}')}}
		read -r width height surface <<EOF
$(tmux display-message -p -c "$client" '#{client_width} #{client_height} #{@thm_surface_0}')
EOF
	elif [ -t 0 ]; then
		read -r height width <<EOF
$(stty size)
EOF
	fi

	# Reopen at the same match when switching between compact and full size.
	query=
	pos=1
	expanded=0
	while :; do
		if [ "$expanded" -eq 1 ]; then
			# shellcheck disable=SC2016
			set -- "$width" "$height" --ghost='Search…' --border-label=' Ctrl-O Compact   Shift-↑↓ Scroll   Ctrl-X Kill ' \
				--preview-window='right,60%,wrap,follow,border-left,noinfo,<56(53%)' \
				--preview='"$TMUX_SCRIPT_SELF" preview {1} {3}'
		else
			set -- 72 13 --ghost='Search panes and folders…' --border-label=' Ctrl-O Preview   Ctrl-X Kill '
		fi
		# shellcheck disable=SC2016
		selected=$(
			list_entries | finder "$@" --delimiter="$tab" --with-nth=2 \
				--prompt='Jump  › ' --input-border=bottom --info=inline-right --no-separator \
				--query="$query" --print-query --bind="load:pos($pos)" \
				--bind='ctrl-o:transform:echo "print(ctrl-o $FZF_POS)+accept"' \
				--bind='ctrl-x:transform:if [ {1} = task ]; then echo "print(ctrl-x $FZF_POS)+accept"; fi'
		) || exit 0
		query=${selected%%"$nl"*}
		result=${selected#*"$nl"}
		IFS="$tab" read -r kind _label target sid <<EOF
${result##*"$nl"}
EOF
		# Only Ctrl-O and Ctrl-X print an extra line with the key and position.
		key=${result%%"$nl"*}
		pos=${key#* }
		case "${key%% *}" in
		ctrl-o) expanded=$((1 - expanded)) ;;
		ctrl-x) [ "$kind" != task ] || confirm_kill "$target" "$sid" ;;
		*)
			case "$kind" in
			task) visit "$target" ;;
			dir) connect "$target" ;;
			esac
			return
			;;
		esac
	done
}

case "${1:-pick}" in
pick) pick "${2:-}" "${3:-}" ;;
back) back "${2:?missing tmux client}" ;;
list) list_entries ;;
connect)
	[ "$#" -eq 2 ] || {
		echo 'Usage: sesh connect <session-or-directory>' >&2; exit 1
	}
	if tmux has-session -t "=$2" 2>/dev/null; then
		visit "=$2"
	else
		connect "$2"
	fi
	;;
preview)
	case "${2:-}" in
	task)
		# Keep recent scrollback and trim the empty space below the prompt.
		output=$(tmux capture-pane -ep -S -200 -t "$3" 2>/dev/null) || exit 0
		printf '%s\n' "$output"
		;;
	dir)
		if command -v eza >/dev/null; then
			eza --all --git --icons --color=always -- "$3" 2>/dev/null || :
		else
			ls -la -- "$3" 2>/dev/null || :
		fi
		;;
	esac
	;;
*)
	echo 'Usage: sesh [pick|list|preview|connect|back]' >&2
	exit 1
	;;
esac
