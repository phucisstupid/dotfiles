#!/bin/sh
set -eu

tab=$(printf '\t')
client=$2
pane=$3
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

# Replay the key in its original table so tmux handles prompts and confirmations.
case "$key" in
*Mouse* | *Wheel* | *Click*) exit 0 ;;
';') key='\;' ;;
esac
case "$table" in
copy-mode*) tmux copy-mode -t "$pane" ;;
esac
exec tmux display-popup -C -c "$client" \; switch-client -c "$client" -T "$table" \; send-keys -K -c "$client" -- "$key"
