#!/bin/sh
set -eu

test_dir=$(mktemp -d)
test_dir=$(cd "$test_dir" && pwd -P)
trap 'rm -rf "$test_dir"' EXIT

repo=$(cd "$(dirname "$0")/.." && pwd -P)
scripts="$repo/modules/terminal/multiplexers"
shell_bin=${TMUX_TEST_SHELL:-$(command -v sh)}
battery_script="$scripts/_tmux-battery.sh"
keys_script="$scripts/_tmux-keybindings.sh"
sesh_script="$scripts/_sesh.sh"

for script in "$battery_script" "$keys_script" "$sesh_script"; do
	"$shell_bin" -n "$script"
done

stub_dir="$test_dir/stubs"
state_dir="$test_dir/state"
fake_home="$test_dir/home"
sysfs_dir="$test_dir/sysfs"
mkdir -p "$stub_dir" "$state_dir" \
	"$fake_home/dotfiles" "$fake_home/work/my app" "$fake_home/.config/nvim" "$fake_home/-dashdir" "$sysfs_dir"

cat >"$stub_dir/stub" <<'EOF'
#!/bin/sh
set -eu

state_dir="${TMUX_TEST_STATE:?}"
cmd="${0##*/}"

case "$cmd" in
sleep)
	printf 'sleep %s\n' "$*" >>"$state_dir/tmux.log"
	;;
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
	display-message)
		case "$*" in
		*'#{client_key_table}'*) cat "$state_dir/client" ;;
		*'#{prefix}'*) echo C-b ;;
		*'#{client_name}'*) echo /dev/tty1 ;;
		*'#{client_width}'*) echo '55 12' ;;
		'-p #{@thm_surface_0}') echo '#313244' ;;
		*'#{pane_id}'*) echo %5 ;;
		*) echo '#1e1e2e #cdd6f4 #cba6f7 #313244 #bac2de #f9e2af #a6e3a1 #89b4fa' ;;
		esac
		;;
	list-panes)
		if [ "$1" = -s ]; then
			cat "$state_dir/selected-pane"
		else
			cat "$state_dir/panes.out"
		fi
		;;
	show-options) cat "$state_dir/back.out" ;;
	list-keys)
		if [ "$1" = -T ]; then
			printf '%s\n' '|' ',' 'h' 'H' 'C-l' 'M-1' 'S-Left' 'PPage' 'DC' 'BTab' 'BSpace' 'N'
			exit 0
		fi
		printf 'prefix\t|\t\tsplit-window -h\n'
		printf 'root\tM-1\tFirst window\tselect-window -t 1\n'
		printf 'prefix\t$\tRename session\tcommand-prompt { rename-session "%%%%" }\n'
		printf 'copy-mode-vi\ty\t\tsend-keys -X copy-selection-and-cancel\n'
		printf 'prefix\t<\tDisplay window menu\tdisplay-menu split-window\n'
		printf 'root\tWheelUpPane\t\tcopy-mode -e\n'
		printf 'root\tM-MouseDown3Pane\t\tdisplay-menu -x M -y M\n'
		printf 'copy-mode-vi\tMouseDragEnd1Pane\t\tsend-keys -X copy-pipe-and-cancel\n'
		printf 'custom\tx\t\tdisplay-message hello\n'
		;;
	capture-pane) cat "$state_dir/capture.out" ;;
	has-session) grep -Fxq "${2#=}" "$state_dir/sessions.out" ;;
	new-session | attach-session)
		printf '%s|SELF=%s|ORIG=%s|PATH=%s\n' \
			"$sub" \
			"${TMUX_SCRIPT_SELF-<unset>}" \
			"${TMUX_SCRIPT_ORIG_PATH-<unset>}" \
			"${PATH-<unset>}" >>"$state_dir/tmux_env.log"
		;;
	switch-client)
		# Simulate a return pane that has closed.
		if [ "${4:-}" = %99 ]; then exit 1; fi
		;;
	esac
	;;
fzf)
	printf 'SHELL=%s\n' "${SHELL-<unset>}" >"$state_dir/fzf_shell.out"
	printf '%s\n' "$@" >"$state_dir/fzf_args.out"
	if grep -qFx -- '--accept-nth=1' "$state_dir/fzf_args.out"; then
		cat >"$state_dir/confirm.in"
		[ -s "$state_dir/confirm.out" ] || exit 130
		cat "$state_dir/confirm.out"
		exit 0
	fi
	cat >"$state_dir/fzf.in"
	if grep -qFx -- '--print-query' "$state_dir/fzf_args.out"; then
		printf '%s\n' "${TEST_QUERY:-}"
		if [ -f "$state_dir/action" ]; then
			# Send one shortcut, then cancel when the picker reopens.
			[ -s "$state_dir/action" ] || exit 130
			cat "$state_dir/action"
			: >"$state_dir/action"
		fi
	fi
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
		[ "${2:-}" = -- ] || {
			printf 'zoxide add missing -- separator: %s\n' "$*" >&2
			exit 2
		}
		printf '%s\n' "$3" >>"$state_dir/zoxide_add.log"
		;;
	esac
	;;
eza)
	printf 'eza:%s\n' "$*"
	;;
esac
EOF
chmod +x "$stub_dir/stub"

for command in pmset tmux fzf zoxide eza sleep; do
	ln -s stub "$stub_dir/$command"
done
for command in awk cat grep ls sort tail; do
	ln -s "$(command -v "$command")" "$stub_dir/$command"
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
[ "$(TMUX_BATTERY_SYSFS="$sysfs_dir" "$shell_bin" "$battery_script" status)" = "  󰂁 85%" ]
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
TMUX_BATTERY_SYSFS="$empty_sysfs" "$shell_bin" "$battery_script" status >"$state_dir/no-battery"
printf '\n' | cmp - "$state_dir/no-battery"

# Test pmset unconditionally on both Linux and macOS via TMUX_BATTERY_SYSFS="".
tab=$(printf '\t')
printf "Now drawing from 'AC Power'\n -InternalBattery-0 (id=1)%s64%%; charging; 0:42 remaining\n" "$tab" >"$state_dir/pmset.out"
[ "$(TMUX_BATTERY_SYSFS="" PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$battery_script" pct)" = "64%" ]
[ "$(TMUX_BATTERY_SYSFS="" PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$battery_script" status)" = "  󰂄 64%" ]
[ "$(TMUX_BATTERY_SYSFS="" PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$battery_script" icon)" = "󰂄" ]

printf "Now drawing from 'AC Power'\n -InternalBattery-0 (id=1)%s100%%; charged; 0:00 remaining\n" "$tab" >"$state_dir/pmset.out"
[ "$(TMUX_BATTERY_SYSFS="" PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$battery_script" icon)" = "󰚥" ]

printf "Now drawing from 'AC Power'\n -InternalBattery-0 (id=1)%s80%%; AC attached; not charging\n" "$tab" >"$state_dir/pmset.out"
[ "$(TMUX_BATTERY_SYSFS="" PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$battery_script" icon)" = "󱈑" ]

printf "Now drawing from 'AC Power'\n -InternalBattery-0 (id=1)%s80%%; not charging; present: true\n" "$tab" >"$state_dir/pmset.out"
[ "$(TMUX_BATTERY_SYSFS="" PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$battery_script" icon)" = "󱈑" ]

printf "Now drawing from 'Battery Power'\n -InternalBattery-0 (id=1)%s55%%; discharging; 4:10 remaining\n" "$tab" >"$state_dir/pmset.out"
[ "$(TMUX_BATTERY_SYSFS="" PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$battery_script" icon)" = "󰁾" ]

# 2. _sesh.sh: panes and unopened directories share a single picker.
run_sesh() {
	HOME="$fake_home" PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$sesh_script" "$@"
}

tilde='~'
printf '%s\n' "$tilde/dotfiles" "$tilde/ghost" >"$state_dir/sessions.out"
printf '%s\n' "$fake_home/dotfiles" "$fake_home/work/my app" "$fake_home/.config/nvim" \
	"$fake_home/.config/nvim/" "$fake_home/does-not-exist" >"$state_dir/zoxide.out"

# Keep distinct panes in one directory. Skip linked duplicates, open paths
# (even in numbered sessions), and folders that would reuse a session name.
{
	printf "07\t%%4\t\$4\t~/dotfiles:1.0\tfish\t%s\thome\n" "$fake_home"
	printf "09\t%%9\t\$1\t1:2.1\tnvim\t%s\tnvim\n" "$fake_home/work/my app"
	printf "010\t%%8\t\$1\t1:2.0\tfish\t%s\tbuild\n" "$fake_home/work/my app"
	printf "010\t%%8\t\$3\tlinked:1.0\tfish\t%s\tbuild\n" "$fake_home/work/my app"
} >"$state_dir/panes.out"
TMUX_PANE='' run_sesh list >"$state_dir/entries"
[ "$(cut -f1,3 "$state_dir/entries")" = "task${tab}%8
task${tab}%9
task${tab}%4
dir${tab}$fake_home/.config/nvim" ]
grep -q 'build.*my app.*1:2.0.*fish' "$state_dir/entries"
grep -q 'nvim.*my app.*1:2.1' "$state_dir/entries"
grep -q 'home .*~/dotfiles:1.0' "$state_dir/entries"
[ "$(grep -Ec '●|home .*home .*~/dotfiles' "$state_dir/entries")" -eq 0 ]
[ "$(grep -c '^tmux list-panes -a' "$state_dir/tmux.log")" -eq 1 ]
grep -qF '#{E:automatic-rename-format}' "$state_dir/tmux.log"
TMUX_PANE=%9 run_sesh list >"$state_dir/current"
[ "$(grep '●' "$state_dir/current" | cut -f3)" = %9 ]

# Include scrollback even if the preview is only one line tall. Leading dashes in directory names stay data.
printf 'first\nlast\n\n\n' >"$state_dir/capture.out"
[ "$(FZF_PREVIEW_LINES=1 run_sesh preview task %8)" = "first
last" ]
grep -qFx 'tmux capture-pane -ep -S -200 -t %8' "$state_dir/tmux.log"
[ "$(run_sesh preview dir "$fake_home/-dashdir")" = "eza:--all --git --icons --color=always -- $fake_home/-dashdir" ]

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
	"$shell_bin" "$sesh_script" connect "$fake_home/.config/nvim"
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

# Outside tmux, selecting a pane attaches straight to it.
head -n 1 "$state_dir/entries" >"$state_dir/fzf.out"
TMUX='' run_sesh
grep -qFx 'tmux attach-session -t %8' "$state_dir/tmux.log"
cmp "$state_dir/entries" "$state_dir/fzf.in"

# The shell command and prefix binding share a compact popup, clamped to the client.
: >"$state_dir/tmux.log"
rm -f "$state_dir/fzf.out"
TMUX=/tmp/test,1,0 TMUX_PANE=%7 run_sesh
grep -qFx -- '--tmux=center,55,12' "$state_dir/fzf_args.out"
TMUX=/tmp/test,1,0 run_sesh pick /dev/tty1 %7
grep -qFx -- '--tmux=center,55,12' "$state_dir/fzf_args.out"
cmp "$state_dir/entries" "$state_dir/fzf.in"
grep -qF 'ctrl-o:transform' "$state_dir/fzf_args.out"
grep -qF 'ctrl-x:transform' "$state_dir/fzf_args.out"
[ "$(grep -Ec '^--preview=|f2:|toggle-header' "$state_dir/fzf_args.out")" -eq 0 ]

# Expanding preserves the query and match. Only the expanded view runs previews.
head -n 1 "$state_dir/entries" >"$state_dir/fzf.out"
echo 'ctrl-o 2' >"$state_dir/action"
TEST_QUERY='my app' TMUX='' run_sesh
grep -qFx -- '--query=my app' "$state_dir/fzf_args.out"
grep -qFx -- '--bind=load:pos(2)' "$state_dir/fzf_args.out"
grep -qFx -- '--no-select-1' "$state_dir/fzf_args.out"
grep -qFx -- '--preview-window=right,60%,wrap,follow,border-left,noinfo,<56(53%)' "$state_dir/fzf_args.out"
grep -qF 'Shift-↑↓ Scroll' "$state_dir/fzf_args.out"

# Confirm only against the session shown in the selected row, even for linked panes.
confirm() {
	echo 'ctrl-x 1' >"$state_dir/action"
	printf '%s' "$1" >"$state_dir/confirm.out"
	TMUX='' run_sesh
}
printf '1:2\t1:2.0\tbuild\n' >"$state_dir/selected-pane"
confirm '' # Esc aborts fzf without selecting a row.
[ "$(cut -f1 "$state_dir/confirm.in")" = "pane
session" ]
grep -q 'Kill pane.*1:2.0.*build' "$state_dir/confirm.in"
grep -q 'Kill session.*1.*all windows' "$state_dir/confirm.in"
grep -qF "tmux list-panes -s -t \$1 -f #{==:#{pane_id},%8}" "$state_dir/tmux.log"
[ "$(grep -c '^tmux kill-' "$state_dir/tmux.log")" -eq 0 ]
confirm pane
grep -qFx 'tmux kill-pane -t %8' "$state_dir/tmux.log"
printf '1:1\t1:2.0\tbuild\n' >"$state_dir/selected-pane"
confirm session
[ "$(cut -f1 "$state_dir/confirm.in")" = session ]
grep -qFx "tmux kill-session -t \$1" "$state_dir/tmux.log"

# A vanished pane or directory never reaches confirmation, even with a stale key event.
rm -f "$state_dir/confirm.in"
: >"$state_dir/selected-pane"
confirm pane
tail -n 1 "$state_dir/entries" >"$state_dir/fzf.out"
confirm session
[ ! -e "$state_dir/confirm.in" ]
[ "$(grep -c '^tmux kill-' "$state_dir/tmux.log")" -eq 2 ]
rm -f "$state_dir/action"

# Cancelling or selecting the current pane leaves Back alone.
head -n 1 "$state_dir/entries" >"$state_dir/fzf.out"
TMUX=/tmp/test,1,0 run_sesh pick /dev/tty1 %8
[ "$(grep -Ec 'switch-client|set-option' "$state_dir/tmux.log")" -eq 0 ]
[ "$(grep '●' "$state_dir/fzf.in" | cut -f3)" = %8 ]

# Both pane and folder selections save the origin after switching.
head -n 1 "$state_dir/entries" >"$state_dir/fzf.out"
TMUX=/tmp/test,1,0 run_sesh pick /dev/tty1 %7
grep -qFx 'tmux switch-client -c /dev/tty1 -t %8 ; set-option -g @sesh-back-/dev/tty1 %7' "$state_dir/tmux.log"
tail -n 1 "$state_dir/entries" >"$state_dir/fzf.out"
TMUX=/tmp/test,1,0 run_sesh pick /dev/tty1 %8
grep -qFx 'tmux display-message -p -t =_config/nvim: #{pane_id}' "$state_dir/tmux.log"
grep -qFx 'tmux switch-client -c /dev/tty1 -t %5 ; set-option -g @sesh-back-/dev/tty1 %8' "$state_dir/tmux.log"

# Back consumes the return point even when the original pane has closed.
echo %8 >"$state_dir/back.out"
run_sesh back /dev/tty1
grep -qFx 'tmux show-options -gqv @sesh-back-/dev/tty1' "$state_dir/tmux.log"
grep -qFx 'tmux switch-client -c /dev/tty1 -t %8' "$state_dir/tmux.log"
grep -qFx 'tmux set-option -gu @sesh-back-/dev/tty1' "$state_dir/tmux.log"
: >"$state_dir/tmux.log"
echo %99 >"$state_dir/back.out"
run_sesh back /dev/tty1 >/dev/null
grep -qFx 'tmux display-message -c /dev/tty1 Previous pane closed' "$state_dir/tmux.log"
grep -qFx 'tmux set-option -gu @sesh-back-/dev/tty1' "$state_dir/tmux.log"

# 3. The key menu keeps the command for preview and replays the key on the invoking client.
key_menu() {
	: >"$state_dir/tmux.log"
	PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" TMUX_SCRIPT_SELF=/bin/key-menu \
		"$shell_bin" "$keys_script" mauve /dev/tty1 %7 "$@"
}
rm -f "$state_dir/fzf.out"
key_menu
[ "$(grep -c '^sleep ' "$state_dir/tmux.log")" -eq 0 ]
[ "$(grep -c 'send-keys' "$state_dir/tmux.log")" -eq 0 ]
grep -qF 'border:#cba6f7' "$state_dir/fzf_args.out"
grep -qFx -- '--accept-nth=3,4' "$state_dir/fzf_args.out"
grep -qFx -- '--bind=f2:toggle-preview' "$state_dir/fzf_args.out"
grep -qF "$(printf '\033[38;2;166;227;161mSessions')" "$state_dir/fzf.in"
cut -f2 "$state_dir/fzf.in" >"$state_dir/labels"
grep -qF 'Wheel up in pane' "$state_dir/labels"
grep -qF 'Alt+Right-click pane' "$state_dir/labels"
grep -qF 'Copy the selection and leave copy mode' "$state_dir/labels"
[ "$(grep -Ec 'MouseDown|send-keys|display-menu -x' "$state_dir/labels")" -eq 0 ]
[ "$(cut -f1,5 "$state_dir/fzf.in")" = "Sessions${tab}command-prompt { rename-session \"%%\" }
Windows${tab}select-window -t 1
Windows${tab}display-menu split-window
Panes${tab}split-window -h
Copy mode${tab}send-keys -X copy-selection-and-cancel
Mouse${tab}copy-mode -e
Mouse${tab}display-menu -x M -y M
Mouse${tab}send-keys -X copy-pipe-and-cancel
General${tab}display-message hello" ]

for pair in 'prefix |' 'root M-1' 'custom x' 'copy-mode-vi y' 'prefix ;'; do
	table=${pair% *}
	key=${pair#* }
	printf '%s\t%s\n' "$table" "$key" >"$state_dir/fzf.out"
	key_menu
	[ "$table" != copy-mode-vi ] || grep -qFx 'tmux copy-mode -t %7' "$state_dir/tmux.log"
	[ "$key" != ';' ] || key='\\;'
	grep -qF "send-keys -K -c #{q:1} -- #{q:3} || : /dev/tty1 $table $key" "$state_dir/tmux.log"
done

printf 'root\tWheelUpPane\n' >"$state_dir/fzf.out"
key_menu
[ "$(grep -c 'send-keys' "$state_dir/tmux.log")" -eq 0 ]

# A quick chord or a switch to another table must not open stale hints.
for current in root move; do
	echo "$current 120x34 120 35" >"$state_dir/client"
	key_menu wait prefix 120x34
	[ "$(sed -n '1p' "$state_dir/tmux.log")" = 'sleep 0.55' ]
	[ "$(grep -c 'display-popup' "$state_dir/tmux.log")" -eq 0 ]
done
echo 'prefix 120x34 120 35' >"$state_dir/client"
key_menu wait prefix 115x34
[ "$(grep -c 'display-popup' "$state_dir/tmux.log")" -eq 0 ]
key_menu wait prefix 120x34
[ "$(sed -n '1p' "$state_dir/tmux.log")" = 'sleep 0.55' ]
# Keep the same two-by-two panel against the bottom right at every client width.
grep -qFx 'tmux switch-client -c /dev/tty1 -T root ; display-popup -BE -c /dev/tty1 -x 71 -y 35 -w 49 -h 19 /bin/key-menu mauve /dev/tty1 %7 prefix' "$state_dir/tmux.log"
echo 'prefix 160x49 160 50' >"$state_dir/client"
key_menu wait prefix 160x49
grep -qF -- '-x 111 -y 50 -w 49 -h 19' "$state_dir/tmux.log"
echo 'prefix 80x23 80 24' >"$state_dir/client"
key_menu wait prefix 80x23
grep -qF -- '-x 31 -y 24 -w 49 -h 19' "$state_dir/tmux.log"
echo 'prefix 49x11 49 12' >"$state_dir/client"
key_menu wait prefix 49x11
grep -qF -- '-x 0 -y 12 -w 49 -h 11 /bin/key-menu mauve /dev/tty1 %7 prefix scroll' "$state_dir/tmux.log"
echo 'move 120x34 120 35' >"$state_dir/client"
key_menu wait move 120x34
[ "$(sed -n '1p' "$state_dir/tmux.log")" = 'sleep 0.55' ]
grep -qF -- '-x 71 -y 35 -w 49 -h 11 /bin/key-menu mauve /dev/tty1 %7 move' "$state_dir/tmux.log"
for size in '48x23 48 24' '80x10 80 11'; do
	echo "prefix $size" >"$state_dir/client"
	key_menu wait prefix "${size%% *}" >/dev/null
	grep -qF '? all shortcuts' "$state_dir/tmux.log"
done

# Hints accept a single key and preserve tmux case and modifier names.
for pair in 'H H' 'N N' 'backspace BSpace' 'ctrl-l C-l' 'alt-1 M-1' 'shift-Left S-Left' 'page-up PPage'; do
	printf '%s\n  |  Split right\n' "${pair% *}" >"$state_dir/fzf.out"
	key_menu prefix
	grep -qF "/dev/tty1 prefix ${pair#* }" "$state_dir/tmux.log"
done

# The groups share rows in pairs, separated by one blank line.
awk '
	NR == 1 && /Panes.*Windows/ { pairs++ }
	NR == 8 && /^$/ { gap++ }
	NR == 9 && /Navigation.*Tools/ { pairs++ }
	NR == 10 && /s.*Jump.*Copy mode/ { nav++ }
	NR == 11 && /⌫.*Back.*Paste/ { nav++ }
	NR == 12 && /N.*Name task.*Buffers/ { nav++ }
	NR == 15 && /All shortcuts.*Reload/ { nav++ }
	END { exit !(pairs == 2 && gap && nav == 4 && NR == 15) }
' "$state_dir/fzf.in"
grep -qE -- '^--footer= +Esc  Cancel$' "$state_dir/fzf_args.out"
grep -qFx -- '--expect=|,h,H,ctrl-l,alt-1,shift-Left,page-up,delete,shift-tab,backspace,N' "$state_dir/fzf_args.out"
printf '\n  |  Split right\n' >"$state_dir/fzf.out"
key_menu prefix scroll
grep -qFx -- '--border-label= C-b   Ctrl+j/k Scroll ' "$state_dir/fzf_args.out"
grep -qE -- '^--footer= +Esc  Cancel$' "$state_dir/fzf_args.out"
grep -qF 'ctrl-j:offset-down,ctrl-k:offset-up,scroll-down:offset-down,scroll-up:offset-up' "$state_dir/fzf_args.out"
[ "$(grep -c 'send-keys' "$state_dir/tmux.log")" -eq 0 ]
rm -f "$state_dir/fzf.out"
key_menu move
grep -qFx -- '--footer=Arrows  Move to edge   Esc  Cancel' "$state_dir/fzf_args.out"
awk 'NR == 1 && /Move.*Move and resize/ { pair++ } END { exit !(pair && NR == 7) }' "$state_dir/fzf.in"
[ "$(grep -c 'send-keys' "$state_dir/tmux.log")" -eq 0 ]
