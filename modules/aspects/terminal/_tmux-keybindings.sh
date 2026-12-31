#!/bin/sh
set -eu

tab=$(printf '\t')
client=$2
pane=$3

# Keep tmux in charge of fast prefix chords and repeatable resize keys.
if [ "${4:-}" = wait ]; then
	sleep 0.55
	IFS=' ' read -r current size width height <<EOF
$(tmux display-message -p -c "$client" -t "$pane" '#{client_key_table} #{pane_width}x#{pane_height} #{client_width} #{client_height}')
EOF
	[ "$current" = "$5" ] || exit 0
	[ "$size" = "$6" ] || exit 0
	# Leave three cells on either side of the longest row, plus the border.
	popup_width=49
	if [ "$width" -lt "$popup_width" ] || [ "$height" -lt 12 ]; then
		hint='s Jump   ⌫ Back   N Name task   ? all shortcuts'
		[ "$current" != move ] || hint=', move menu   . resize menu'
		exec tmux display-message -c "$client" -d 0 "$(printf '%-*s' "$width" "$hint")"
	fi
	rows=19
	[ "$current" != move ] || rows=11
	set -- "$1" "$client" "$pane" "$current"
	if [ "$rows" -ge "$height" ]; then
		rows=$((height - 1))
		set -- "$@" scroll
	fi
	exec tmux switch-client -c "$client" -T root \; display-popup -BE -c "$client" \
		-x "$((width - popup_width))" -y "$height" -w "$popup_width" -h "$rows" \
		"$TMUX_SCRIPT_SELF" "$@"
fi
table=${4:-}
scroll=${5:-}
prefixes=$(tmux display-message -p '#{prefix}#{?#{!=:#{prefix2},None}, or #{prefix2},}')

# Use the palette loaded by tmux even when the popup has no shell integration.
theme="#{@thm_bg} #{@thm_fg} #{@thm_$1} #{@thm_surface_0} #{@thm_subtext_0} #{@thm_yellow}"
categories="#{@thm_green} #{@thm_blue} #{@thm_$1} #{@thm_peach} #{@thm_yellow} #{@thm_teal} #{@thm_lavender} #{@thm_pink}"
read -r base text accent surface muted match groups <<EOF
$(tmux display-message -p "$theme $categories")
EOF
set --
if [ -n "$base" ]; then
	set -- --color="bg:$base,fg:$text,bg+:$surface,fg+:$text,hl:$match,hl+:$match" \
		--color="border:$accent,label:$accent,prompt:$accent,pointer:$accent,info:$accent,header:$muted,footer:$muted"
fi

category_colors() {
	for hex in $groups; do
		rgb=$((0x${hex#\#}))
		printf '\033[38;2;%d;%d;%dm ' "$((rgb >> 16))" "$((rgb >> 8 & 255))" "$((rgb & 255))"
	done
}

# The panel shows common chords. Every bound key can still be pressed directly.
hints() {
	awk -v colors="$(category_colors)" -v table="$table" '
		function headings(left, right) {
			left_color = palette[++n]
			right_color = palette[++n]
			printf "%s%-23s\033[0m%s%s\033[0m\n", left_color, left, right_color, right
		}
		function row(left_key, left, right_key, right) {
			printf "%s\033[1m%-5s\033[0m%-18s", left_color, left_key, left
			printf "%s\033[1m%-5s\033[0m%s\n", right_color, right_key, right
		}
		BEGIN {
			split(colors, palette, " ")
			if (table == "move") {
				headings("Move", "Move and resize")
				row("0", "Fill window", "M-1", "Top left")
				row("1", "Top left", "M-2", "Top right")
				row("2", "Top right", "M-3", "Bottom left")
				row("3", "Bottom left", "M-4", "Bottom right")
				row("4", "Bottom right", "M-Up", "Top edge")
				row(",", "Position menu", ".", "Resize menu")
				exit
			}
			headings("Panes", "Windows")
			row("|", "Split right", "c", "New")
			row("-", "Split below", ",", "Rename")
			row("hjkl", "Focus", "0-9", "Select")
			row("HJKL", "Resize", "p/n", "Prev / next")
			row("z", "Zoom", "w", "Choose")
			row("x", "Close", "&", "Close")
			print ""
			headings("Navigation", "Tools")
			row("s", "Jump", "[", "Copy mode")
			row("⌫", "Back", "]", "Paste")
			row("N", "Name task", "=", "Buffers")
			row("$", "Rename session", "g", "Move pane")
			row("d", "Detach", ":", "Command")
			row("?", "All shortcuts", "r", "Reload")
		}' </dev/null
}

hint_key() {
	# Use fzf to decode the terminal key, including modifiers, without a query field.
	keys=$(tmux list-keys -T "$table" -F '#{key_string}' | awk '
		$0 == "," { next }
		$0 == "DC" { $0 = "delete" }
		$0 == "PPage" { $0 = "page-up" }
		$0 == "BTab" { $0 = "shift-tab" }
		$0 == "BSpace" { $0 = "backspace" }
		{
			sub(/^M-/, "alt-"); sub(/^C-/, "ctrl-"); sub(/^S-/, "shift-")
			printf "%s%s", sep, $0
			sep = ","
		}')
	title="$prefixes"
	footer_left=''
	if [ "$table" = move ]; then
		title="$title  g"
		footer_left='Arrows  Move to edge'
	elif [ "$scroll" = scroll ]; then
		title="$title   Ctrl+j/k Scroll"
	fi
	footer=$(printf '%-23sEsc  Cancel' "$footer_left")
	# Scrolling reveals more hints without selecting a shortcut.
	[ -z "$base" ] || set -- "$@" --color="fg:$muted,fg+:$muted,bg+:$base,scrollbar:$accent"
	hints | FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE='' fzf "$@" \
		--no-input --no-info --ansi --layout=reverse --no-sort --pointer=' ' --gutter=' ' --scrollbar='▌' \
		--border=sharp --border-label=" $title " --border-label-pos=3 \
		--bind=ctrl-j:offset-down,ctrl-k:offset-up,scroll-down:offset-down,scroll-up:offset-up \
		--footer="$footer" --expect=, --expect="$keys"
}

bindings() {
	tmux list-keys -F "#{key_table}$tab#{key_string}$tab#{key_note}$tab#{key_command}" |
		awk -F "$tab" -v colors="$(category_colors)" '
		function category(table, key, note, cmd) {
			if (key ~ /Mouse|Wheel|Click/) return "Mouse"
			if (table ~ /^copy-mode/) return "Copy mode"
			if (table == "move" || cmd ~ /^(select-layout|next-layout|rotate-window|switch-client -T move)/) return "Layouts"
			# Menus and popups may contain several unrelated commands.
			if (note ~ /^(Display window|Switch to a window)/) return "Windows"
			if (note ~ /^(Display pane|Search for a pane)/) return "Panes"
			if (note ~ /Switch to a session/ || cmd ~ /-session|switch-client|detach-client|choose-client|choose-tree -Zs|sesh/) return "Sessions"
			if (cmd ~ /-buffer|copy-mode/) return "Clipboard"
			if (cmd ~ /split-window|-pane/) return "Panes"
			if (cmd ~ /-window|choose-tree -Zw/) return "Windows"
			return "General"
		}
		BEGIN {
			count = split("Sessions|Windows|Panes|Layouts|Clipboard|Copy mode|Mouse|General", names, /[|]/)
			split(colors, palette, " ")
			for (i = 1; i <= count; i++)
				label[names[i]] = palette[i] sprintf("%-11s", names[i]) "\033[0m"

			mouse["MouseDown1Pane"] = "Click pane|Focus the pane"
			mouse["MouseDown1Border"] = "Click border|Focus the adjacent pane"
			mouse["MouseDown1Status"] = "Click window tab|Switch to that window"
			mouse["MouseDown1ScrollbarUp"] = "Click above slider|Scroll up one page"
			mouse["MouseDown1ScrollbarDown"] = "Click below slider|Scroll down one page"
			mouse["MouseDown1Control7"] = "Click float control|Float or dock the pane"
			mouse["MouseDown1Control8"] = "Click zoom control|Toggle pane zoom"
			mouse["MouseDown1Control9"] = "Click close control|Ask to close the pane"
			mouse["MouseDown2Pane"] = "Middle-click pane|Paste the tmux buffer"
			mouse["MouseDown3Pane"] = "Right-click pane|Open the pane menu"
			mouse["MouseDown3Status"] = "Right-click tab|Open the window menu"
			mouse["MouseDown3StatusLeft"] = "Right-click session|Open the session menu"
			mouse["MouseDown3Empty"] = "Right-click space|Open the new pane or window menu"
			mouse["MouseDrag1Pane"] = "Drag in pane|Select text"
			mouse["MouseDragEnd1Pane"] = "Release drag|Copy the selection and leave copy mode"
			mouse["MouseDrag1Border"] = "Drag border|Resize panes"
			mouse["MouseDrag1ScrollbarSlider"] = "Drag scrollbar|Scroll to the pointer"
			mouse["WheelUpPane"] = "Wheel up in pane|Scroll up through history"
			mouse["WheelDownPane"] = "Wheel down in pane|Scroll down through history"
			mouse["WheelUpStatus"] = "Wheel up on bar|Switch to the previous window"
			mouse["WheelDownStatus"] = "Wheel down on bar|Switch to the next window"
			mouse["DoubleClick1Pane"] = "Double-click text|Copy the word"
			mouse["TripleClick1Pane"] = "Triple-click text|Copy the line"
			mouse["M-MouseDrag1Pane"] = "Alt+drag pane|Move the pane"
			mouse["M-MouseDrag1Border"] = "Alt+drag border|Move the pane"
			mouse["C-MouseDown1Status"] = "Ctrl+click tab|Swap windows"
			mouse["C-MouseDrag1Pane"] = "Ctrl+drag in pane|Create a pane"
			mouse["C-MouseDrag1Empty"] = "Ctrl+drag in space|Create a pane"
		}
		{
			group = category($1, $2, $3, $4)
			key = $2
			action = $3 ? $3 : $4
			alt = sub(/^M-MouseDown3/, "MouseDown3", key)
			if (key in mouse) {
				split(mouse[key], gesture, /[|]/)
				key = (alt ? "Alt+" : "") gesture[1]
				if (!$3) action = gesture[2]
			}
			sub(/^send-keys -X /, "", action)
			row = sprintf("%s%-13s \033[1m%-*s\033[0m %s", label[group], $1, group == "Mouse" ? 23 : 9, key, action)
			rows[group, ++size[group]] = group "\t" row "\t" $1 "\t" $2 "\t" $4
		}
		END {
			for (i = 1; i <= count; i++)
				for (j = 1; j <= size[names[i]]; j++)
					print rows[names[i], j]
		}'
}

# fzf supplies the category of each filtered result, in display order.
# shellcheck disable=SC2016
jump='
	$0 != last { first[++n] = NR; last = $0 }
	NR == ENVIRON["FZF_POS"] { current = n }
	END { if (n) printf "pos(%d)+offset-middle", first[(current - 1 + step + n) % n + 1] }
'

if [ -n "$table" ]; then
	# fzf prints the pressed key first, then the row under the cursor.
	result=$(hint_key "$@") || exit 0
	IFS= read -r key <<EOF
$result
EOF
	case "$key" in
	'') exit 0 ;;
	delete) key=DC ;;
	page-up) key=PPage ;;
	shift-tab) key=BTab ;;
	backspace) key=BSpace ;;
	ctrl-*) key="C-${key#ctrl-}" ;;
	alt-*) key="M-${key#alt-}" ;;
	shift-*) key="S-${key#shift-}" ;;
	esac
else
	footer='Tab / Shift-Tab  category    Enter  run    F2  command    Esc  close'
	selected=$(
		bindings | SHELL=/bin/sh fzf "$@" --height=100% --layout=reverse \
			--border=sharp --border-label=' tmux keybindings ' --border-label-pos=3 \
			--delimiter="$tab" --with-nth=2 --accept-nth=3,4 --ansi --no-sort --no-hscroll --exact --no-extended --highlight-line \
			--prompt='Search > ' --info=inline-right --header="prefix = $prefixes    root = no prefix" \
			--gutter=' ' --pointer='›' \
			--bind="tab:transform:awk -v step=1 '$jump' {*f1}" \
			--bind="btab:transform:awk -v step=-1 '$jump' {*f1}" \
			--preview='printf "%s %s\n%s\n" {3} {4} {5..}' --preview-window=down,4,wrap,hidden,border-top \
			--bind=f2:toggle-preview --footer="$footer" --bind="focus:change-footer($footer)" \
			--bind='enter:transform:if [ {1} = Mouse ]; then echo "change-footer(Use this gesture directly on its target.    F2  command    Esc  close)"; else echo accept; fi'
	) || exit 0
	[ -n "$selected" ] || exit 0
	IFS="$tab" read -r table key <<EOF
$selected
EOF
fi

# Replay the key in its original table so tmux handles prompts and confirmations.
case "$key" in
*Mouse* | *Wheel* | *Click*) exit 0 ;;
';') key='\\;' ;; # The key passes through two tmux command parsers.
esac
case "$table" in
copy-mode*) tmux copy-mode -t "$pane" ;;
esac
# Run outside the closing popup so the next command can open a prompt or popup.
# Cancelling a confirmation returns 1. Keep that out of the pane's scrollback.
exec tmux run-shell -b 'tmux display-popup -C -c #{q:1} \; switch-client -c #{q:1} -T #{q:2} \; send-keys -K -c #{q:1} -- #{q:3} || :' "$client" "$table" "$key"
