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
state_dir="$test_dir/state"
fake_home="$test_dir/home"
sysfs_dir="$test_dir/sysfs"
mkdir -p "$stub_dir" "$state_dir" "$fake_home/dotfiles" "$fake_home/work/my app" "$fake_home/.config/nvim" "$sysfs_dir"

cat >"$stub_dir/stub" <<'EOF'
#!/bin/sh
set -eu

state_dir="${TMUX_TEST_STATE:?}"
cmd="${0##*/}"

case "$cmd" in
pmset)
	cat "$state_dir/pmset.out"
	;;
tmux)
	sub="${1:-}"
	shift || true
	printf 'tmux %s %s\n' "$sub" "$*" >>"$state_dir/tmux.log"
	case "$sub" in
	capture-pane)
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
		if [ -f "$state_dir/sessions.out" ]; then
			if [ "${1:-}" = -F ] && [ "${2:-}" = '#{session_name}' ]; then
				awk -F '\t' '{ print $2 }' "$state_dir/sessions.out"
			else
				cat "$state_dir/sessions.out"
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
		[ -f "$state_dir/sessions.out" ] && awk -F '\t' -v t="$target" '$2 == t { found = 1 } END { exit !found }' "$state_dir/sessions.out"
		;;
	new-session | switch-client | attach-session | kill-session) ;;
	esac
	;;
pbcopy | wl-copy)
	cat >"$state_dir/clip.out"
	;;
fzf)
	cat >"$state_dir/fzf.in"
	if [ -f "$state_dir/fzf.out" ]; then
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
		printf '%s\n' "$2" >>"$state_dir/zoxide_add.log"
		;;
	esac
	;;
fd)
	[ -f "$state_dir/fd.out" ] && cat "$state_dir/fd.out"
	;;
eza)
	printf 'eza:%s\n' "$*"
	;;
esac
EOF
chmod +x "$stub_dir/stub"

for command in pmset tmux pbcopy wl-copy fzf zoxide fd eza; do
	ln -s stub "$stub_dir/$command"
done
for command in awk cat ls mktemp rm sed sort; do
	ln -s "$(command -v "$command")" "$stub_dir/$command"
done

# 1. _tmux-battery.sh (Linux sysfs + macOS pmset).
mkdir -p "$sysfs_dir/BAT0"
printf '85\n' >"$sysfs_dir/BAT0/capacity"
printf 'Discharging\n' >"$sysfs_dir/BAT0/status"
[ "$(TMUX_BATTERY_SYSFS="$sysfs_dir" "$shell_bin" "$battery_script" pct)" = "85%" ]
[ "$(TMUX_BATTERY_SYSFS="$sysfs_dir" "$shell_bin" "$battery_script" icon)" = "󰂁" ]

printf 'Charging\n' >"$sysfs_dir/BAT0/status"
[ "$(TMUX_BATTERY_SYSFS="$sysfs_dir" "$shell_bin" "$battery_script" icon)" = "󰂄" ]

printf 'Not charging\n' >"$sysfs_dir/BAT0/status"
[ "$(TMUX_BATTERY_SYSFS="$sysfs_dir" "$shell_bin" "$battery_script" icon)" = "󱈑" ]

mkdir -p "$sysfs_dir/BAT1"
printf '65\n' >"$sysfs_dir/BAT1/capacity"
printf 'Full\n' >"$sysfs_dir/BAT1/status"
[ "$(TMUX_BATTERY_SYSFS="$sysfs_dir" "$shell_bin" "$battery_script" pct)" = "75%" ]
[ "$(TMUX_BATTERY_SYSFS="$sysfs_dir" "$shell_bin" "$battery_script" icon)" = "󰚥" ]

empty_sysfs="$test_dir/empty_sysfs"
mkdir -p "$empty_sysfs"
[ -z "$(TMUX_BATTERY_SYSFS="$empty_sysfs" "$shell_bin" "$battery_script" pct)" ]

tab=$(printf '\t')
printf "Now drawing from 'AC Power'\n -InternalBattery-0 (id=1)%s64%%; charging; 0:42 remaining\n" "$tab" >"$state_dir/pmset.out"
if [ ! -d /sys/class/power_supply ]; then
	[ "$(PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$battery_script" pct)" = "64%" ]
	[ "$(PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$battery_script" icon)" = "󰂄" ]
fi

# 2. _tmux-extrakto.sh (extract modes + copy/insert actions).
cat >"$state_dir/capture.out" <<'EOF'
Visit (https://example.com/foo/bar?a=1), or check [~/dotfiles/modules/aspects/cli/bat.nix].
Error at /nix/store/abc-123/bin/dash:42 "some_identifier" [bracketed] 'quoted'
short a b c deadbeef1234
EOF

paths_out=$(PATH="$stub_dir" "$shell_bin" "$extrakto_script" extract paths "$state_dir/capture.out")
expected_paths='/nix/store/abc-123/bin/dash:42
https://example.com/foo/bar?a=1
~/dotfiles/modules/aspects/cli/bat.nix'
[ "$paths_out" = "$expected_paths" ]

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
PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$extrakto_script" pick %7
[ "$(cat "$state_dir/tmux_buffer.out")" = 'https://example.com/foo/bar?a=1' ]
[ "$(cat "$state_dir/clip.out")" = 'https://example.com/foo/bar?a=1' ]

printf 'tab\n/nix/store/abc-123/bin/dash:42\n' >"$state_dir/fzf.out"
PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$extrakto_script" pick %7
[ "$(cat "$state_dir/send_keys.out")" = '-l -t %7 -- /nix/store/abc-123/bin/dash:42' ]

rm -f "$state_dir/fzf.out" "$state_dir/clip.out"
PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$extrakto_script" pick %7
[ ! -e "$state_dir/clip.out" ]

# 3. _sesh.sh (list, dedup, session naming, preview, kill, connect, pick).
rm -f "$state_dir/tmux.log" "$state_dir/zoxide_add.log"
printf '100%solder\n200%s~/dotfiles\n' "$tab" "$tab" >"$state_dir/sessions.out"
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

[ "$first_target" = 'tmux:~/dotfiles' ]
[ "$second_target" = 'tmux:older' ]
[ "$third_target" = "dir:$fake_home/work/my app" ]
[ "$fourth_target" = "dir:$fake_home/.config/nvim" ]
[ "$(printf '%s\n' "$list_out" | awk 'END { print NR }')" = 4 ]

prev_dir=$(PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$sesh_script" preview dir "$fake_home/work/my app")
[ "$prev_dir" = "eza:--all --git --icons --color=always $fake_home/work/my app" ]

PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$sesh_script" kill dir "$fake_home/work/my app"
if grep -q 'kill-session' "$state_dir/tmux.log"; then
	printf 'kill dir must not call tmux kill-session.\n' >&2
	exit 1
fi
PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$sesh_script" kill tmux older
grep -qFx 'tmux kill-session -t =older' "$state_dir/tmux.log"

# Connecting to ~/.config/nvim inside tmux sanitizes '.' -> '_' and switches client.
rm -f "$state_dir/tmux.log" "$state_dir/zoxide_add.log"
TMUX=/tmp/tmux-1000/default,1,0 HOME="$fake_home" PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" \
	"$shell_bin" "$sesh_script" connect dir "$fake_home/.config/nvim"
grep -qFx "tmux new-session -ds _config/nvim -c $fake_home/.config/nvim" "$state_dir/tmux.log"
grep -qFx 'tmux switch-client -t =_config/nvim' "$state_dir/tmux.log"
[ "$(cat "$state_dir/zoxide_add.log")" = "$fake_home/.config/nvim" ]

# Picking a directory with spaces outside tmux creates session and attaches.
rm -f "$state_dir/tmux.log"
printf 'dir%sicon  ~/work/my app%s%s\n' "$tab" "$tab" "$fake_home/work/my app" >"$state_dir/fzf.out"
env -u TMUX HOME="$fake_home" PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" \
	"$shell_bin" "$sesh_script" pick
grep -qFx "tmux new-session -ds work/my app -c $fake_home/work/my app" "$state_dir/tmux.log"
grep -qFx 'tmux attach-session -t =work/my app' "$state_dir/tmux.log"
