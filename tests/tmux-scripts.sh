#!/bin/sh
set -eu

test_dir=$(mktemp -d)
test_dir=$(cd "$test_dir" && pwd -P)
trap 'rm -rf "$test_dir"' EXIT

repo=$(cd "$(dirname "$0")/.." && pwd -P)
shell_bin=${TMUX_TEST_SHELL:-$(command -v sh)}
battery_script="$repo/modules/aspects/terminal/_tmux-battery.sh"
keys_script="$repo/modules/aspects/terminal/_tmux-keybindings.sh"
sesh_script="$repo/modules/aspects/terminal/_sesh.sh"

stub_dir="$test_dir/stubs"
nofd_stub_dir="$test_dir/nofd_stubs"
state_dir="$test_dir/state"
fake_home="$test_dir/home"
sysfs_dir="$test_dir/sysfs"
mkdir -p "$stub_dir" "$nofd_stub_dir" "$state_dir" \
	"$fake_home/dotfiles" "$fake_home/work/my app" "$fake_home/.config/nvim" "$fake_home/-dashdir" "$sysfs_dir"

cat >"$stub_dir/stub" <<'EOF'
#!/bin/sh
set -eu

state_dir="${TMUX_TEST_STATE:?}"
cmd="${0##*/}"
tab=$(printf '\t')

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
		*) echo '#1e1e2e #cdd6f4 #cba6f7 #313244 #bac2de #f9e2af #a6e3a1 #89b4fa' ;;
		esac
		;;
	list-keys)
		if [ "$1" = -T ]; then
			printf '%s\n' '|' ',' 'h' 'H' 'C-l' 'M-1' 'S-Left' 'PPage' 'DC' 'BTab'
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
fzf)
	printf 'SHELL=%s\n' "${SHELL-<unset>}" >"$state_dir/fzf_shell.out"
	printf '%s\n' "$@" >"$state_dir/fzf_args.out"
	# Expand one reload command in fzf's child shell without running the helper.
	reload=$(sed -n 's/^--bind=ctrl-t:.*+reload(\(.*\))$/\1/p' "$state_dir/fzf_args.out")
	if [ -n "$reload" ]; then
		"$SHELL" -c "set -- $reload; printf '%s\n' \"\$@\"" >"$state_dir/reload.args"
	fi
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

for command in pmset tmux fzf zoxide fd find eza sleep; do
	ln -s stub "$stub_dir/$command"
done
for command in awk cat cut ls sed sort; do
	ln -s "$(command -v "$command")" "$stub_dir/$command"
done

for entry in "$stub_dir"/*; do
	name=${entry##*/}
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

# 2. _sesh.sh (list, dedup, session naming, preview, kill, connect, pick, zero-arg, env hygiene).
tilde='~'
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
targets=$(printf '%s\n' "$list_out" | awk -F '\t' '{ print $1 ":" $3 }')
[ "$targets" = "tmux:~/dotfiles
tmux:my session
tmux:older
tmux:~/ghost
tmux:detached
dir:$fake_home/work/my app
dir:$fake_home/.config/nvim" ]
[ "$(grep -c '^tmux list-sessions ' "$state_dir/tmux.log")" -eq 1 ]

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
printf 'session preview\n' >"$state_dir/capture.out"
prev_tmux=$(PATH="$stub_dir" TMUX_TEST_STATE="$state_dir" "$shell_bin" "$sesh_script" preview tmux older)
[ "$prev_tmux" = "session preview" ]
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
[ "$(cat "$state_dir/reload.args")" = '/nix/store/fake/bin/sesh
list
tmux' ]
grep -qFx 'tmux attach-session -t =work/my app' "$state_dir/tmux.log"
grep -qFx 'new-session|SELF=<unset>|ORIG=<unset>|PATH=/user/orig/bin' "$state_dir/tmux_env.log"
grep -qFx 'attach-session|SELF=<unset>|ORIG=<unset>|PATH=/user/orig/bin' "$state_dir/tmux_env.log"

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
for pair in 'H H' 'ctrl-l C-l' 'alt-1 M-1' 'shift-Left S-Left' 'page-up PPage'; do
	printf '%s\n  |  Split right\n' "${pair% *}" >"$state_dir/fzf.out"
	key_menu prefix
	grep -qF "/dev/tty1 prefix ${pair#* }" "$state_dir/tmux.log"
done

# The groups share rows in pairs, separated by one blank line.
awk '
	NR == 1 && /Panes.*Windows/ { pairs++ }
	NR == 8 && /^$/ { gap++ }
	NR == 9 && /Sessions.*Tools/ { pairs++ }
	END { exit !(pairs == 2 && gap && NR == 15) }
' "$state_dir/fzf.in"
grep -qFx -- '--footer=?    All shortcuts     Esc  Cancel' "$state_dir/fzf_args.out"
grep -qFx -- '--expect=|,h,H,ctrl-l,alt-1,shift-Left,page-up,delete,shift-tab' "$state_dir/fzf_args.out"
printf '\n  |  Split right\n' >"$state_dir/fzf.out"
key_menu prefix scroll
grep -qFx -- '--border-label= C-b   Ctrl+j/k Scroll ' "$state_dir/fzf_args.out"
grep -qFx -- '--footer=?    All shortcuts     Esc  Cancel' "$state_dir/fzf_args.out"
grep -qF 'ctrl-j:offset-down,ctrl-k:offset-up,scroll-down:offset-down,scroll-up:offset-up' "$state_dir/fzf_args.out"
[ "$(grep -c 'send-keys' "$state_dir/tmux.log")" -eq 0 ]
rm -f "$state_dir/fzf.out"
key_menu move
grep -qFx -- '--footer=Arrows  Move to edge   Esc  Cancel' "$state_dir/fzf_args.out"
awk 'NR == 1 && /Move.*Move and resize/ { pair++ } END { exit !(pair && NR == 7) }' "$state_dir/fzf.in"
[ "$(grep -c 'send-keys' "$state_dir/tmux.log")" -eq 0 ]
