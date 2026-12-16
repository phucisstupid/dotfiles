#!/bin/sh
set -eu

test_dir=$(mktemp -d)
test_dir=$(cd "$test_dir" && pwd -P)
trap 'rm -rf "$test_dir"' EXIT

repo=$(cd "$(dirname "$0")/.." && pwd -P)
shell_bin=${TMUX_TEST_SHELL:-$(command -v sh)}
battery_script="$repo/modules/aspects/terminal/_tmux-battery.sh"
extrakto_script="$repo/modules/aspects/terminal/_tmux-extrakto.sh"
sesh_script="$repo/modules/aspects/terminal/_sesh.sh"

stub_dir="$test_dir/stubs"
wl_stub_dir="$test_dir/wl_stubs"
nofd_stub_dir="$test_dir/nofd_stubs"
state_dir="$test_dir/state"
fake_home="$test_dir/home"
sysfs_dir="$test_dir/sysfs"
mkdir -p "$stub_dir" "$wl_stub_dir" "$nofd_stub_dir" "$state_dir" \
	"$fake_home/dotfiles" "$fake_home/work/my app" "$fake_home/.config/nvim" "$fake_home/-dashdir" "$sysfs_dir"

cat >"$stub_dir/stub" <<'EOF'
#!/bin/sh
set -eu

state_dir="${TMUX_TEST_STATE:?}"
cmd="${0##*/}"
tab=$(printf '\t')

case "$cmd" in
pmset)
	cat "$state_dir/pmset.out"
	;;
tmux)
	sub="${1:-}"
	if [ "$#" -gt 0 ]; then
		shift
	fi
	printf 'tmux %s %s\n' "$sub" "$*" >>"$state_dir/tmux.log"
	case "$sub" in
	capture-pane)
		target=""
		while [ "$#" -gt 0 ]; do
			if [ "$1" = -t ]; then
				target=${2:-}
				shift 2
			else
				shift
			fi
		done
		# Real tmux rejects capture-pane -t "=session" without a trailing ":".
		case "$target" in
		=*:) ;;
		=*)
			printf "can't find pane: %s\n" "$target" >&2
			exit 1
			;;
		esac
		if [ -f "$state_dir/capture.out" ]; then
			cat "$state_dir/capture.out"
		fi
		;;
	load-buffer)
		cat >"$state_dir/tmux_buffer.out"
		;;
	send-keys)
		printf '%s\n' "$*" >"$state_dir/send_keys.out"
		;;
	list-sessions)
		if [ "${1:-}" = -F ]; then
			case "${2:-}" in
			*"$tab"*)
				printf 'tab is sanitized by real tmux list-sessions -F\n' >&2
				exit 99
				;;
			esac
		fi
		if [ -f "$state_dir/sessions.out" ]; then
			if [ "${1:-}" = -F ] && [ "${2:-}" = '#{session_name}' ]; then
				awk -F ':' '{ sub(/^[^:]*:/, ""); print }' "$state_dir/sessions.out"
			elif [ "${1:-}" = -F ] && [ "${2:-}" = '#{?session_last_attached,#{session_last_attached},0}:#{session_name}' ]; then
				cat "$state_dir/sessions.out"
			else
				printf 'unexpected list-sessions args: %s\n' "$*" >&2
				exit 2
			fi
		fi
		;;
	has-session)
		target=""
		while [ "$#" -gt 0 ]; do
			if [ "$1" = -t ]; then
				target=${2#=}
				shift 2
			else
				shift
			fi
		done
		[ -f "$state_dir/sessions.out" ] && awk -F ':' -v t="$target" '{ s = $0; sub(/^[^:]*:/, "", s); if (s == t) found = 1 } END { exit !found }' "$state_dir/sessions.out"
		;;
	new-session | attach-session)
		printf '%s|SELF=%s|ORIG=%s|PATH=%s\n' \
			"$sub" \
			"${TMUX_SCRIPT_SELF-<unset>}" \
			"${TMUX_SCRIPT_ORIG_PATH-<unset>}" \
			"${PATH-<unset>}" >>"$state_dir/tmux_env.log"
		;;
	switch-client | kill-session) ;;
	esac
	;;
pbcopy)
	cat >"$state_dir/clip.out"
	;;
wl-copy)
	cat >"$state_dir/wl_clip.out"
	;;
fzf)
	printf 'SHELL=%s\n' "${SHELL-<unset>}" >"$state_dir/fzf_shell.out"
	printf '%s\n' "$@" >"$state_dir/fzf_args.out"
	cat >"$state_dir/fzf.in"
	if [ -f "$state_dir/fzf.signal" ]; then
		kill -TERM "$(cat "$state_dir/fzf.signal")"
		exit 143
	elif [ -f "$state_dir/fzf.out" ]; then
		cat "$state_dir/fzf.out"
	else
		exit 130
	fi
	;;
zoxide)
	case "${1:-}" in
	query)
		[ -f "$state_dir/zoxide.out" ] && cat "$state_dir/zoxide.out"
		;;
	add)
		[ "${2:-}" = -- ] || {
			printf 'zoxide add missing -- separator: %s\n' "$*" >&2
			exit 2
		}
		printf '%s\n' "$3" >>"$state_dir/zoxide_add.log"
		;;
	esac
	;;
fd)
	[ -f "$state_dir/fd.out" ] && cat "$state_dir/fd.out"
	if [ -f "$state_dir/fd.rc" ]; then
		exit "$(cat "$state_dir/fd.rc")"
	fi
	;;
find)
	[ -f "$state_dir/find.out" ] && cat "$state_dir/find.out"
	if [ -f "$state_dir/find.rc" ]; then
		exit "$(cat "$state_dir/find.rc")"
	fi
	;;
eza)
	printf 'eza:%s\n' "$*"
	;;
esac
EOF
chmod +x "$stub_dir/stub"

for command in pmset tmux pbcopy wl-copy fzf zoxide fd find eza; do
	ln -s stub "$stub_dir/$command"
done
for command in awk cat env ls mktemp rm sed sort; do
	ln -s "$(command -v "$command")" "$stub_dir/$command"
done

for entry in "$stub_dir"/*; do
	name=${entry##*/}
	if [ "$name" != pbcopy ]; then
		ln -s "$entry" "$wl_stub_dir/$name"
	fi
	if [ "$name" != fd ]; then
		ln -s "$entry" "$nofd_stub_dir/$name"
	fi
done

# 1. _tmux-battery.sh (Linux sysfs including CMB0/device-scope/leading-zero/no-newline + unconditional macOS pmset).
mkdir -p "$sysfs_dir/BAT0" "$sysfs_dir/AC" "$sysfs_dir/hidpp_battery_0"
printf 'Battery\n' >"$sysfs_dir/BAT0/type"
printf '85\n' >"$sysfs_dir/BAT0/capacity"
printf 'Discharging\n' >"$sysfs_dir/BAT0/status"
printf 'Mains\n' >"$sysfs_dir/AC/type"
printf '100\n' >"$sysfs_dir/AC/capacity"
printf 'Battery\n' >"$sysfs_dir/hidpp_battery_0/type"
printf 'Device\n' >"$sysfs_dir/hidpp_battery_0/scope"
printf '10\n' >"$sysfs_dir/hidpp_battery_0/capacity"
printf 'Discharging\n' >"$sysfs_dir/hidpp_battery_0/status"
[ "$(TMUX_BATTERY_SYSFS="$sysfs_dir" "$shell_bin" "$battery_script" pct)" = "85%" ]
[ "$(TMUX_BATTERY_SYSFS="$sysfs_dir" "$shell_bin" "$battery_script" icon)" = "󰂁" ]

printf 'Charging\n' >"$sysfs_dir/BAT0/status"
[ "$(TMUX_BATTERY_SYSFS="$sysfs_dir" "$shell_bin" "$battery_script" icon)" = "󰂄" ]

printf 'Not charging\n' >"$sysfs_dir/BAT0/status"
[ "$(TMUX_BATTERY_SYSFS="$sysfs_dir" "$shell_bin" "$battery_script" icon)" = "󱈑" ]

mkdir -p "$sysfs_dir/BAT1"
printf 'Battery\n' >"$sysfs_dir/BAT1/type"
printf '65\n' >"$sysfs_dir/BAT1/capacity"
printf 'Full\n' >"$sysfs_dir/BAT1/status"
[ "$(TMUX_BATTERY_SYSFS="$sysfs_dir" "$shell_bin" "$battery_script" pct)" = "75%" ]
[ "$(TMUX_BATTERY_SYSFS="$sysfs_dir" "$shell_bin" "$battery_script" icon)" = "󰚥" ]

# Non-BAT* name (e.g. lg-gram CMB0) + leading zero capacity + no trailing newline.
cmb_sysfs="$test_dir/cmb_sysfs"
mkdir -p "$cmb_sysfs/CMB0"
printf 'Battery' >"$cmb_sysfs/CMB0/type"
printf '08' >"$cmb_sysfs/CMB0/capacity"
printf 'Discharging' >"$cmb_sysfs/CMB0/status"
[ "$(TMUX_BATTERY_SYSFS="$cmb_sysfs" "$shell_bin" "$battery_script" pct)" = "8%" ]
[ "$(TMUX_BATTERY_SYSFS="$cmb_sysfs" "$shell_bin" "$battery_script" icon)" = "󰁺" ]

empty_sysfs="$test_dir/empty_sysfs"
mkdir -p "$empty_sysfs"
[ -z "$(TMUX_BATTERY_SYSFS="$empty_sysfs" "$shell_bin" "$battery_script" pct)" ]

# Test pmset unconditionally on both Linux and macOS via TMUX_BATTERY_SYSFS="".
tab=$(printf '\t')
printf "Now drawing from 'AC Power'\n -InternalBattery-0 (id=1)%s64%%; charging; 0:42 remaining\n" "$tab" >"$state_dir/pmset.out"
[ "$(TMUX_BATTERY_SYSFS="" PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$battery_script" pct)" = "64%" ]
[ "$(TMUX_BATTERY_SYSFS="" PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$battery_script" icon)" = "󰂄" ]

printf "Now drawing from 'AC Power'\n -InternalBattery-0 (id=1)%s100%%; charged; 0:00 remaining\n" "$tab" >"$state_dir/pmset.out"
[ "$(TMUX_BATTERY_SYSFS="" PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$battery_script" icon)" = "󰚥" ]

printf "Now drawing from 'AC Power'\n -InternalBattery-0 (id=1)%s80%%; AC attached; not charging\n" "$tab" >"$state_dir/pmset.out"
[ "$(TMUX_BATTERY_SYSFS="" PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$battery_script" icon)" = "󱈑" ]

printf "Now drawing from 'AC Power'\n -InternalBattery-0 (id=1)%s80%%; not charging; present: true\n" "$tab" >"$state_dir/pmset.out"
[ "$(TMUX_BATTERY_SYSFS="" PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$battery_script" icon)" = "󱈑" ]

printf "Now drawing from 'Battery Power'\n -InternalBattery-0 (id=1)%s55%%; discharging; 4:10 remaining\n" "$tab" >"$state_dir/pmset.out"
[ "$(TMUX_BATTERY_SYSFS="" PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$battery_script" icon)" = "󰁾" ]

# 2. _tmux-extrakto.sh (extract modes, '=' filenames, shell quoting, SHELL=/bin/sh, copy/insert, wl-copy).
{
	printf '%s\n' \
		'Visit (https://example.com/foo/bar?a=1), or check [~/dotfiles/modules/aspects/cli/bat.nix].' \
		'Error at /nix/store/abc-123/bin/dash:42 "some_identifier" [bracketed] '\''quoted'\'''
	printf '  short a b c deadbeef1234  \n'
} >"$state_dir/capture.out"
cp "$state_dir/capture.out" "$state_dir/pane=1.txt"

paths_out=$(PATH="$stub_dir" "$shell_bin" "$extrakto_script" extract paths "$state_dir/pane=1.txt")
expected_paths='/nix/store/abc-123/bin/dash:42
https://example.com/foo/bar?a=1
~/dotfiles/modules/aspects/cli/bat.nix'
[ "$paths_out" = "$expected_paths" ]

lines_out=$(PATH="$stub_dir" "$shell_bin" "$extrakto_script" extract lines "$state_dir/capture.out")
expected_lines='short a b c deadbeef1234
Error at /nix/store/abc-123/bin/dash:42 "some_identifier" [bracketed] '\''quoted'\''
Visit (https://example.com/foo/bar?a=1), or check [~/dotfiles/modules/aspects/cli/bat.nix].'
[ "$lines_out" = "$expected_lines" ]

tokens_out=$(PATH="$stub_dir" "$shell_bin" "$extrakto_script" extract tokens "$state_dir/capture.out")
printf '%s\n' "$tokens_out" | grep -qFx 'deadbeef1234'
printf '%s\n' "$tokens_out" | grep -qFx 'https://example.com/foo/bar?a=1'
tilde='~'
printf '%s\n' "$tokens_out" | grep -qFx "$tilde/dotfiles/modules/aspects/cli/bat.nix"
if printf '%s\n' "$tokens_out" | grep -qFx '//example.com/foo/bar'; then
	printf 'Unexpected URL path fragment extracted.\n' >&2
	exit 1
fi

printf 'enter\nhttps://example.com/foo/bar?a=1\n' >"$state_dir/fzf.out"
SHELL=/usr/bin/fish TMUX_SCRIPT_SELF="/tmp/a'b\\" \
	PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$extrakto_script" pick %7
[ "$(cat "$state_dir/tmux_buffer.out")" = 'https://example.com/foo/bar?a=1' ]
[ "$(cat "$state_dir/clip.out")" = 'https://example.com/foo/bar?a=1' ]
[ "$(cat "$state_dir/fzf_shell.out")" = 'SHELL=/bin/sh' ]
grep -qF "reload('/tmp/a'\''b\\' extract paths " "$state_dir/fzf_args.out"
quoted_cmd=$(sed -n 's/^--bind=ctrl-p:change-prompt(paths> )+reload(\(.*\))$/\1/p' "$state_dir/fzf_args.out")
[ "$(/bin/sh -c "set -- $quoted_cmd; printf '%s|%s|%s' \"\$1\" \"\$2\" \"\$3\"")" = "/tmp/a'b\\|extract|paths" ]
capture_path=$(/bin/sh -c "set -- $quoted_cmd; printf '%s' \"\$4\"")
[ -n "$capture_path" ]
[ ! -e "${capture_path%/pane.txt}" ]

# SIGTERM during fzf must clean up temp dir under dash.
cat >"$test_dir/run_signal.sh" <<'EOF'
#!/bin/sh
printf '%s\n' "$$" >"$1/fzf.signal"
exec "$2" "$3" pick %7
EOF
rc=0
PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" \
	"$shell_bin" "$test_dir/run_signal.sh" "$state_dir" "$shell_bin" "$extrakto_script" || rc=$?
rm -f "$state_dir/fzf.signal"
[ "$rc" -eq 143 ]
sig_cmd=$(sed -n 's/^--bind=ctrl-p:change-prompt(paths> )+reload(\(.*\))$/\1/p' "$state_dir/fzf_args.out")
sig_capture=$(/bin/sh -c "set -- $sig_cmd; printf '%s' \"\$4\"")
[ -n "$sig_capture" ]
[ ! -e "${sig_capture%/pane.txt}" ]

# Wayland wl-copy fallback when pbcopy is absent.
rm -f "$state_dir/wl_clip.out"
WAYLAND_DISPLAY=wayland-1 PATH="$wl_stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$extrakto_script" pick %7
[ "$(cat "$state_dir/wl_clip.out")" = 'https://example.com/foo/bar?a=1' ]

printf 'tab\n/nix/store/abc-123/bin/dash:42\n' >"$state_dir/fzf.out"
PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$extrakto_script" pick %7
[ "$(cat "$state_dir/send_keys.out")" = '-l -t %7 -- /nix/store/abc-123/bin/dash:42' ]

rm -f "$state_dir/fzf.out" "$state_dir/clip.out"
PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$extrakto_script" pick %7
[ ! -e "$state_dir/clip.out" ]

# 3. _sesh.sh (list, dedup, session naming, preview, kill, connect, pick, zero-arg, env hygiene).
rm -f "$state_dir/tmux.log" "$state_dir/zoxide_add.log" "$state_dir/tmux_env.log"
cat >"$state_dir/sessions.out" <<'EOF'
0:detached
100:older
150:my session
200:~/dotfiles
50:~/ghost
EOF
printf '%s\n%s\n%s\n%s\n' \
	"$fake_home/dotfiles" \
	"$fake_home/work/my app" \
	"$fake_home/.config/nvim" \
	"$fake_home/does-not-exist" >"$state_dir/zoxide.out"

list_out=$(HOME="$fake_home" PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$sesh_script" list all)
first_target=$(printf '%s\n' "$list_out" | sed -n '1p' | awk -F '\t' '{ print $1 ":" $3 }')
second_target=$(printf '%s\n' "$list_out" | sed -n '2p' | awk -F '\t' '{ print $1 ":" $3 }')
third_target=$(printf '%s\n' "$list_out" | sed -n '3p' | awk -F '\t' '{ print $1 ":" $3 }')
fourth_target=$(printf '%s\n' "$list_out" | sed -n '4p' | awk -F '\t' '{ print $1 ":" $3 }')
fifth_target=$(printf '%s\n' "$list_out" | sed -n '5p' | awk -F '\t' '{ print $1 ":" $3 }')
sixth_target=$(printf '%s\n' "$list_out" | sed -n '6p' | awk -F '\t' '{ print $1 ":" $3 }')
seventh_target=$(printf '%s\n' "$list_out" | sed -n '7p' | awk -F '\t' '{ print $1 ":" $3 }')

[ "$first_target" = 'tmux:~/dotfiles' ]
[ "$second_target" = 'tmux:my session' ]
[ "$third_target" = 'tmux:older' ]
[ "$fourth_target" = 'tmux:~/ghost' ]
[ "$fifth_target" = 'tmux:detached' ]
[ "$sixth_target" = "dir:$fake_home/work/my app" ]
[ "$seventh_target" = "dir:$fake_home/.config/nvim" ]
[ "$(printf '%s\n' "$list_out" | awk 'END { print NR }')" = 7 ]

# list find retains partial results even when fd or find exits non-zero (e.g. ~/.Trash permission error).
printf '%s/\n%s\n' "$fake_home/dotfiles" "$fake_home/work/my app" >"$state_dir/fd.out"
printf '1\n' >"$state_dir/fd.rc"
fd_list=$(HOME="$fake_home" PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$sesh_script" list find)
[ "$(printf '%s\n' "$fd_list" | awk 'END { print NR }')" = 2 ]

printf '%s\n' "$fake_home/dotfiles" >"$state_dir/find.out"
printf '1\n' >"$state_dir/find.rc"
find_list=$(HOME="$fake_home" PATH="$nofd_stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$sesh_script" list find)
[ "$(printf '%s\n' "$find_list" | awk -F '\t' '{ print $1 ":" $3 }')" = "dir:$fake_home/dotfiles" ]

# preview tmux must pass -t =<session>: and preview dir must pass -- for leading-dash dirs.
prev_tmux=$(PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$sesh_script" preview tmux older)
printf '%s\n' "$prev_tmux" | grep -qF 'deadbeef1234'
grep -qFx 'tmux capture-pane -ep -t =older:' "$state_dir/tmux.log"

prev_dir=$(PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$sesh_script" preview dir "$fake_home/-dashdir")
[ "$prev_dir" = "eza:--all --git --icons --color=always -- $fake_home/-dashdir" ]

PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$sesh_script" kill dir "$fake_home/work/my app"
if grep -q 'kill-session' "$state_dir/tmux.log"; then
	printf 'kill dir must not call tmux kill-session.\n' >&2
	exit 1
fi
PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$sesh_script" kill tmux older
grep -qFx 'tmux kill-session -t =older' "$state_dir/tmux.log"

# 1-arg connect: existing ~/ghost session matched before tilde expansion.
rm -f "$state_dir/tmux.log"
TMUX=/tmp/tmux-1000/default,1,0 HOME="$fake_home" PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" \
	"$shell_bin" "$sesh_script" connect "$tilde/ghost"
grep -qFx 'tmux switch-client -t =~/ghost' "$state_dir/tmux.log"

# 1-arg connect: tilde path for new dir creates session and adds to zoxide with --.
rm -f "$state_dir/tmux.log" "$state_dir/zoxide_add.log"
TMUX=/tmp/tmux-1000/default,1,0 HOME="$fake_home" PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" \
	"$shell_bin" "$sesh_script" connect "$tilde/work/my app"
grep -qFx "tmux new-session -ds work/my app -c $fake_home/work/my app" "$state_dir/tmux.log"
grep -qFx 'tmux switch-client -t =work/my app' "$state_dir/tmux.log"
[ "$(cat "$state_dir/zoxide_add.log")" = "$fake_home/work/my app" ]

# 1-arg connect: relative '.' canonicalizes to physical path and matches existing ~/dotfiles session.
rm -f "$state_dir/tmux.log"
(
	cd "$fake_home/dotfiles"
	TMUX=/tmp/tmux-1000/default,1,0 HOME="$fake_home" PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" \
		"$shell_bin" "$sesh_script" connect .
)
if grep -q 'new-session' "$state_dir/tmux.log"; then
	printf 'connect . should reuse existing ~/dotfiles session.\n' >&2
	exit 1
fi
grep -qFx 'tmux switch-client -t =~/dotfiles' "$state_dir/tmux.log"

# Connecting to ~/.config/nvim inside tmux sanitizes '.' -> '_' and switches client.
rm -f "$state_dir/tmux.log" "$state_dir/zoxide_add.log"
TMUX=/tmp/tmux-1000/default,1,0 HOME="$fake_home" PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" \
	"$shell_bin" "$sesh_script" connect dir "$fake_home/.config/nvim"
grep -qFx "tmux new-session -ds _config/nvim -c $fake_home/.config/nvim" "$state_dir/tmux.log"
grep -qFx 'tmux switch-client -t =_config/nvim' "$state_dir/tmux.log"
[ "$(cat "$state_dir/zoxide_add.log")" = "$fake_home/.config/nvim" ]

# Invoking sesh with NO arguments (as via `s` alias) opens picker without dash shift error,
# runs fzf under SHELL=/bin/sh, and strips wrapper env vars / restores PATH when launching tmux.
rm -f "$state_dir/tmux.log" "$state_dir/tmux_env.log"
printf 'dir%sicon  ~/work/my app%s%s\n' "$tab" "$tab" "$fake_home/work/my app" >"$state_dir/fzf.out"
env -u TMUX SHELL=/usr/bin/fish HOME="$fake_home" PATH="$stub_dir" \
	TMUX_SCRIPT_SELF=/nix/store/fake/bin/sesh TMUX_SCRIPT_ORIG_PATH=/user/orig/bin \
	TMUX_TEST_STATE="$state_dir" \
	"$shell_bin" "$sesh_script"
[ "$(cat "$state_dir/fzf_shell.out")" = 'SHELL=/bin/sh' ]
grep -qFx "tmux new-session -ds work/my app -c $fake_home/work/my app" "$state_dir/tmux.log"
grep -qFx 'tmux attach-session -t =work/my app' "$state_dir/tmux.log"
grep -qFx 'new-session|SELF=<unset>|ORIG=<unset>|PATH=/user/orig/bin' "$state_dir/tmux_env.log"
grep -qFx 'attach-session|SELF=<unset>|ORIG=<unset>|PATH=/user/orig/bin' "$state_dir/tmux_env.log"
