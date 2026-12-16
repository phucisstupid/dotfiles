#!/bin/sh
set -eu

self=${TMUX_SCRIPT_SELF:-$0}

shell_quote() {
	printf "'"
	printf '%s' "$1" | sed "s/'/'\\\\''/g"
	printf "'"
}

extract_mode() {
	mode=$1
	file=$2
	awk -v mode="$mode" '
		function emit(tok) {
			if (tok != "" && !(tok in seen)) {
				seen[tok] = 1
				print tok
			}
		}
		function clean_token(tok) {
			gsub(/^[]"\047`<>(){},;:[]+/, "", tok)
			gsub(/[]"\047`<>(){},;:!?.[]+$/, "", tok)
			return tok
		}
		function scan_regex(line, re,    rest, tok) {
			rest = line
			while (match(rest, re)) {
				tok = substr(rest, RSTART, RLENGTH)
				gsub(/[].,;:!?)}]+$/, "", tok)
				emit(tok)
				rest = substr(rest, RSTART + RLENGTH)
			}
		}
		{ lines[NR] = $0 }
		END {
			url_re = "(https?|ftp|ssh|file)://[^][[:space:]\"\047<>(){}]+"
			path_re = "([~.]?/|[A-Za-z0-9_.-]+/)[A-Za-z0-9_./:@%+-]+"
			for (i = NR; i >= 1; i--) {
				line = lines[i]
				if (mode == "lines") {
					gsub(/^[[:space:]]+|[[:space:]]+$/, "", line)
					emit(line)
				} else if (mode == "paths") {
					scan_regex(line, url_re)
					no_urls = line
					gsub(url_re, " ", no_urls)
					scan_regex(no_urls, path_re)
				} else {
					scan_regex(line, url_re)
					no_urls = line
					gsub(url_re, " ", no_urls)
					scan_regex(no_urls, path_re)
					n = split(no_urls, parts, /[[:space:]]+/)
					for (j = n; j >= 1; j--) {
						tok = clean_token(parts[j])
						if (length(tok) >= 4 || index(tok, "/") > 0) {
							emit(tok)
						}
					}
				}
			}
		}
	' "$file"
}

copy_text() {
	printf '%s' "$1" | tmux load-buffer -w - 2>/dev/null || true
	if command -v pbcopy >/dev/null 2>&1; then
		printf '%s' "$1" | pbcopy
	elif [ -n "${WAYLAND_DISPLAY:-}" ] && command -v wl-copy >/dev/null 2>&1; then
		printf '%s' "$1" | wl-copy
	fi
}

pick_pane() {
	pane_id=$1
	tmp_dir=$(mktemp -d)
	trap 'rm -rf "$tmp_dir"' EXIT
	capture="$tmp_dir/pane.txt"

	tmux capture-pane -J -p -t "$pane_id" -S -2000 >"$capture"

	self_q=$(shell_quote "$self")
	capture_q=$(shell_quote "$capture")

	out=$(
		extract_mode tokens "$capture" | fzf \
			--height=100% \
			--no-sort \
			--prompt='tokens> ' \
			--header='^a tokens  ^p paths/urls  ^l lines  enter copy  tab insert' \
			--expect=enter,tab \
			--bind="ctrl-a:change-prompt(tokens> )+reload($self_q extract tokens $capture_q)" \
			--bind="ctrl-p:change-prompt(paths> )+reload($self_q extract paths $capture_q)" \
			--bind="ctrl-l:change-prompt(lines> )+reload($self_q extract lines $capture_q)"
	) || exit 0

	key=$(printf '%s\n' "$out" | sed -n '1p')
	sel=$(printf '%s\n' "$out" | sed -n '2p')
	[ -n "$sel" ] || exit 0

	if [ "$key" = tab ]; then
		tmux send-keys -l -t "$pane_id" -- "$sel"
	else
		copy_text "$sel"
	fi
}

case "${1:-}" in
extract)
	[ "$#" -eq 3 ] || {
		printf 'Usage: tmux-extrakto extract <tokens|paths|lines> <file>\n' >&2
		exit 1
	}
	extract_mode "$2" "$3"
	;;
pick)
	[ "$#" -eq 2 ] || {
		printf 'Usage: tmux-extrakto pick <pane-id>\n' >&2
		exit 1
	}
	pick_pane "$2"
	;;
*)
	printf 'Usage: tmux-extrakto <pick <pane-id>|extract <mode> <file>>\n' >&2
	exit 1
	;;
esac
