#!/bin/sh
set -eu

tab=$(printf '\t')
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
			if (note ~ /Switch to a session/ || cmd ~ /-session|switch-client|detach-client|choose-client|choose-tree -Zs|sesh|resurrect/) return "Sessions"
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
		}
		{
			group = category($1, $2, $3, $4)
			action = $3 ? $3 : $4
			if (action ~ /resurrect\/scripts\/save\.sh/) action = "Save sessions (resurrect)"
			if (action ~ /resurrect\/scripts\/restore\.sh/) action = "Restore sessions (resurrect)"
			sub(/^send-keys -X /, "", action)
			row = sprintf("%s%-13s \033[1m%-9s\033[0m %s", label[group], $1, $2, action)
			rows[group, ++size[group]] = group "\t" row "\t" $4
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

bindings | SHELL=/bin/sh fzf "$@" --height=100% --layout=reverse \
	--border=sharp --border-label=' tmux keybindings ' --border-label-pos=3 \
	--delimiter="$tab" --with-nth=2 --ansi --no-sort --no-hscroll --exact --no-extended --highlight-line \
	--prompt='Search > ' --info=inline-right --header="prefix = $prefixes    root = no prefix" \
	--gutter=' ' --pointer='›' \
	--bind="tab:transform:awk -v step=1 '$jump' {*f1}" \
	--bind="btab:transform:awk -v step=-1 '$jump' {*f1}" \
	--preview='printf "%s\n" {3..}' --preview-window=down,4,wrap,hidden,border-top \
	--bind=enter:toggle-preview --footer='Tab / Shift-Tab  category    Enter  command    Esc  close' >/dev/null
