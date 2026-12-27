#!/bin/sh
set -eu

test_dir=$(mktemp -d)
test_dir=$(cd "$test_dir" && pwd -P)
trap 'rm -rf "$test_dir"' EXIT
dotfiles="$test_dir/dotfiles"
stub_dir="$test_dir/stubs"
test_home="$test_dir/home"
launcher="$test_home/.local/bin/dotfiles"
local_flake="$test_home/.config/selected-host-nixos"
report="$local_flake/facter.json"
mkdir -p \
	"$stub_dir" \
	"$test_dir/modules/hosts/local-host" \
	"$test_dir/modules/hosts/selected-host"
shell_bin=${DOTFILES_SHELL:-$(command -v sh)}
if [ -n "${DOTFILES_SHELL:-}" ]; then
	{
		printf '#!%s\n' "$DOTFILES_SHELL"
		sed '1d' "$(dirname "$0")/../dotfiles"
	} >"$dotfiles"
	chmod +x "$dotfiles"
else
	cp "$(dirname "$0")/../dotfiles" "$dotfiles"
fi

cat >"$test_dir/run_signal.sh" <<'EOF'
#!/bin/sh
printf '%s\n' "$$" >"$1"
shift
exec "$@"
EOF

for flag in help -h --help; do
	PATH="$test_dir/no-tools" "$dotfiles" "$flag" >/dev/null
done

cat >"$stub_dir/stub" <<'EOF'
#!/bin/sh
case "${0##*/}" in
uname) printf '%s\n' "${DOTFILES_TEST_PLATFORM:-Darwin}" ;;
hostname) printf '%s\n' local-host ;;
sudo)
  if [ -n "${DOTFILES_TEST_SIGNAL_PID_FILE:-}" ] && [ -f "$DOTFILES_TEST_SIGNAL_PID_FILE" ]; then
    kill -TERM "$(cat "$DOTFILES_TEST_SIGNAL_PID_FILE")"
    exit 143
  fi
  if [ "${1:-}" = installer ]; then
    printf '%s %s\n' "${0##*/}" "$*"
    exit 0
  fi
  [ "$*" = "${DOTFILES_TEST_FACTER_COMMAND:-nixos-facter}" ] || exit 1
  default_report='{}'
  printf '%s\n' "${DOTFILES_TEST_REPORT:-$default_report}"
  exit "${DOTFILES_TEST_FACTER_STATUS:-0}"
  ;;
pkgutil)
  [ "$1" = --check-signature ] && [ -s "$2" ] || exit 1
  case "${DOTFILES_TEST_SIGNATURE:-valid}" in
  error) exit 1 ;;
  unsigned) ;;
  *) printf '%s\n' '   Notarization: trusted by the Apple notary service' ;;
  esac
  if [ "${DOTFILES_TEST_SIGNATURE:-valid}" != wrong-signer ]; then
    printf '%s\n' '    1. Developer ID Installer: Determinate Systems, Inc. (X3JQ4VPJZ6)'
  fi
  ;;
git)
  [ "$PWD" = "$DOTFILES_TEST_REPO" ] || exit 1
  case "${1:-}" in
  branch) printf '%s\n' "${DOTFILES_TEST_BRANCH-main}" ;;
  status) printf '%s\n' "${DOTFILES_TEST_GIT_STATUS:-}" ;;
  *) printf '%s %s\n' "${0##*/}" "$*" ;;
  esac
  ;;
curl)
  printf '%s %s\n' "${0##*/}" "$*"
  while [ "$1" != -o ]; do shift; done
  printf '%s\n' 'fake-pkg' >"$2"
  if [ -n "${DOTFILES_TEST_SIGNAL_PID_FILE:-}" ] && [ -f "$DOTFILES_TEST_SIGNAL_PID_FILE" ]; then
    kill -TERM "$(cat "$DOTFILES_TEST_SIGNAL_PID_FILE")"
    exit 143
  fi
  ;;
mo | nh | nix)
  if [ "${0##*/}" = nh ] && [ "${DOTFILES_TEST_NH_FAIL:-}" = 1 ]; then exit 1; fi
  [ "$PWD" = "$DOTFILES_TEST_REPO" ] || exit 1
  printf '%s %s\n' "${0##*/}" "$*"
  ;;
esac
EOF
chmod +x "$stub_dir/stub"
for command in uname hostname sudo nixos-facter git nh mo nix curl pkgutil; do
	ln -s stub "$stub_dir/$command"
done
for command in cat chmod dirname grep ln mkdir mktemp mv readlink rm; do
	ln -s "$(command -v "$command")" "$stub_dir/$command"
done
export PATH="$stub_dir"
export DOTFILES_TEST_REPO="$test_dir" HOME="$test_home"
unset DOTFILES_LOCAL_FLAKE XDG_CONFIG_HOME

# A rejected request must report the error before running Git, sudo, or nh.
expect_error() {
	expected=$1
	shift
	if stdout=$("$dotfiles" "$@" 2>"$test_dir/stderr") ||
		[ -n "$stdout" ] || ! grep -qF -- "$expected" "$test_dir/stderr"; then
		printf '%s\n' "Expected '$*' to fail with '$expected', got '$stdout'." >&2
		cat "$test_dir/stderr" >&2
		exit 1
	fi
}

# Darwin build does not install the launcher symlink.
[ "$("$dotfiles" build)" = 'nh darwin build . -H local-host' ]
[ ! -e "$launcher" ]
[ "$("$dotfiles" build --host=selected-host -- --dry)" = 'nh darwin build . -H selected-host --dry' ]

[ "$("$dotfiles" switch)" = 'nh darwin switch . -H local-host' ]
[ "$(readlink "$launcher")" = "$dotfiles" ]
[ "$("$dotfiles" switch --host=selected-host -- --dry)" = 'nh darwin switch . -H selected-host --dry' ]

# The installed command resolves the checkout even when called from elsewhere and uses --inputs-from . for nh.
rm "$stub_dir/nh"
output=$(
	cd "$test_home"
	PATH="$test_home/.local/bin:$PATH" \
		dotfiles switch -H selected-host
)
[ "$output" = 'nix run --inputs-from . nixpkgs#nh -- darwin switch . -H selected-host' ]
[ "$("$dotfiles" clean --dry)" = 'nix run --inputs-from . nixpkgs#nh -- clean all --keep 5 --keep-since 7d --keep-one --dry
mo clean --dry-run
mo optimize --dry-run' ]
ln -s stub "$stub_dir/nh"

# Darwin update requires clean main and switches directly.
[ "$("$dotfiles" update -H selected-host)" = 'git pull --ff-only
nh darwin switch . -H selected-host' ]

# All three operations require a separate local hardware flake.
for action in build switch update; do
	DOTFILES_TEST_PLATFORM=Linux expect_error "Missing local hardware flake at $local_flake/flake.nix" "$action" -H selected-host
done

# Create the default local hardware flake and verify Linux build, update, and facter without git add.
mkdir -p "$local_flake"
printf '%s\n' '{ }' >"$local_flake/flake.nix"

[ "$(DOTFILES_TEST_PLATFORM=Linux "$dotfiles" build --host=selected-host)" = "nh os build path:$local_flake -H selected-host --override-input dotfiles ." ]
[ "$(cat "$report")" = '{}' ]
[ ! -e "$test_dir/modules/hosts/selected-host/facter.json" ]

# Existing facter.json is reused during build/switch without re-scanning.
[ "$(DOTFILES_TEST_PLATFORM=Linux DOTFILES_TEST_FACTER_STATUS=1 "$dotfiles" build --host=selected-host -- --dry)" = "nh os build path:$local_flake -H selected-host --override-input dotfiles . --dry" ]

# Linux update pulls main, refreshes the local flake dotfiles input, switches, and updates stale launcher symlink.
ln -sfn "$test_dir/stale-dotfiles" "$launcher"
[ "$(DOTFILES_TEST_PLATFORM=Linux "$dotfiles" update --host selected-host)" = "git pull --ff-only
nix flake update dotfiles --flake path:$local_flake
nh os switch path:$local_flake -H selected-host --override-input dotfiles ." ]
[ "$(readlink "$launcher")" = "$dotfiles" ]

# Both overrides work, including a path relative to the caller.
xdg_flake="$test_dir/xdg/selected-host-nixos"
mkdir -p "$xdg_flake"
printf '%s\n' '{ }' >"$xdg_flake/flake.nix"
[ "$(XDG_CONFIG_HOME="$test_dir/xdg" DOTFILES_TEST_PLATFORM=Linux "$dotfiles" build -H selected-host)" = "nh os build path:$xdg_flake -H selected-host --override-input dotfiles ." ]
output=$(
	cd "$test_dir/xdg"
	DOTFILES_LOCAL_FLAKE="selected-host-nixos/" DOTFILES_TEST_PLATFORM=Linux "$dotfiles" build -H selected-host
)
[ "$output" = "nh os build path:$xdg_flake -H selected-host --override-input dotfiles ." ]

# Linux facter writes atomically into the local flake using --inputs-from . and never runs git add.
rm "$stub_dir/nixos-facter"
export DOTFILES_TEST_FACTER_COMMAND='nix --extra-experimental-features nix-command flakes run --inputs-from . nixpkgs#nixos-facter'
output=$(DOTFILES_TEST_PLATFORM=Linux DOTFILES_TEST_REPORT='{"new":true}' "$dotfiles" facter --host selected-host)
[ -z "$output" ]
[ "$(cat "$report")" = '{"new":true}' ]
[ ! -e "$test_dir/modules/hosts/selected-host/facter.json" ]

if output=$(DOTFILES_TEST_PLATFORM=Linux DOTFILES_TEST_REPORT='partial' DOTFILES_TEST_FACTER_STATUS=1 "$dotfiles" facter --host selected-host) || [ -n "$output" ]; then
	printf '%s\n' 'A failed scan must fail without modifying the existing report.' >&2
	exit 1
fi
[ "$(cat "$report")" = '{"new":true}' ]
set -- "$report".*
[ ! -e "$1" ]

# SIGTERM during facter must clean up the temp report without modifying the existing report.
signal_pid="$test_dir/signal.pid"
rc=0
DOTFILES_TEST_PLATFORM=Linux DOTFILES_TEST_SIGNAL_PID_FILE="$signal_pid" \
	"$shell_bin" "$test_dir/run_signal.sh" "$signal_pid" "$dotfiles" facter --host selected-host >"$test_dir/stdout" 2>"$test_dir/stderr" || rc=$?
rm -f "$signal_pid"
[ "$rc" -eq 143 ]
[ ! -s "$test_dir/stdout" ]
[ "$(cat "$report")" = '{"new":true}' ]
set -- "$report".*
[ ! -e "$1" ]

# A readable report is sufficient for building in a read-only directory.
chmod 0555 "$xdg_flake"
[ "$(DOTFILES_LOCAL_FLAKE="$xdg_flake" DOTFILES_TEST_PLATFORM=Linux "$dotfiles" build -H selected-host)" = "nh os build path:$xdg_flake -H selected-host --override-input dotfiles ." ]
for action in facter update; do
	DOTFILES_LOCAL_FLAKE="$xdg_flake" DOTFILES_TEST_PLATFORM=Linux expect_error "not writable" "$action" -H selected-host
done
chmod 0755 "$xdg_flake"

expect_error "facter is only supported on Linux" facter
DOTFILES_TEST_PLATFORM=Linux expect_error "install-nix is only supported on macOS" install-nix

# install-nix on Darwin reports already installed when nix is present, or downloads and verifies the signed Determinate .pkg.
[ "$("$dotfiles" install-nix)" = "Nix is already installed." ]

rm "$stub_dir/nix"
install_tmp="$test_dir/install-tmp"
mkdir -p "$install_tmp"
output=$(TMPDIR="$install_tmp/" "$dotfiles" install-nix)
printf '%s\n' "$output" | grep -qF "Installing Determinate Nix (required by MacBook-Air nix.enable = false)..."
printf '%s\n' "$output" | grep -qF "curl --proto =https --tlsv1.2 -sSfL https://install.determinate.systems/determinate-pkg/stable/Universal -o $install_tmp/determinate-nix."
printf '%s\n' "$output" | grep -qE "^sudo installer -pkg $install_tmp/determinate-nix\\.[^/]+/Determinate\\.pkg -target /\$"
set -- "$install_tmp"/determinate-nix.*
[ ! -e "$1" ]

# Each signature check must independently prevent installation.
for signature in wrong-signer unsigned error; do
	if output=$(TMPDIR="$install_tmp" DOTFILES_TEST_SIGNATURE="$signature" "$dotfiles" install-nix 2>&1) ||
		printf '%s\n' "$output" | grep -qF 'sudo installer'; then
		printf '%s\n' "Installer accepted $signature package." >&2
		exit 1
	fi
	set -- "$install_tmp"/determinate-nix.*
	[ ! -e "$1" ]
done

# SIGTERM during install-nix must clean up the temp directory and never run the installer.
rc=0
TMPDIR="$install_tmp" DOTFILES_TEST_SIGNAL_PID_FILE="$signal_pid" \
	"$shell_bin" "$test_dir/run_signal.sh" "$signal_pid" "$dotfiles" install-nix >"$test_dir/stdout" 2>"$test_dir/stderr" || rc=$?
rm -f "$signal_pid"
[ "$rc" -eq 143 ]
if grep -qF 'sudo installer' "$test_dir/stdout"; then
	printf '%s\n' 'Installer ran after SIGTERM during download.' >&2
	exit 1
fi
set -- "$install_tmp"/determinate-nix.*
[ ! -e "$1" ]
ln -s stub "$stub_dir/nix"

DOTFILES_TEST_BRANCH=feature expect_error "Refusing to update from 'feature'" update
DOTFILES_TEST_BRANCH="" expect_error "Refusing to update from 'detached HEAD'" update
DOTFILES_TEST_GIT_STATUS=" M dotfiles" expect_error "Working tree is not clean" update

for flag in -H --host; do
	expect_error "$flag requires a hostname." update "$flag"
done
for bad in --host= --host=-bad; do
	expect_error "--host requires a hostname." build "$bad"
done

for platform in Darwin Linux; do
	for action in build switch update facter; do
		for host in missing-host ../hosts/selected-host; do
			DOTFILES_TEST_PLATFORM="$platform" expect_error "Unknown host '$host'." "$action" --host "$host"
		done
	done
done

# Let Nix select the current system and build the complete check set.
[ "$("$dotfiles" check)" = 'nix build --no-link --no-write-lock-file --option allow-import-from-derivation false .#dotfiles-checks' ]

[ "$("$dotfiles" fmt)" = 'nix fmt --no-write-lock-file' ]
[ "$("$dotfiles" fmt -- --fail-on-change)" = 'nix fmt --no-write-lock-file -- --fail-on-change' ]
[ "$("$dotfiles" fmt --fail-on-change)" = 'nix fmt --no-write-lock-file -- --fail-on-change' ]

# Mole runs only after successful Nix cleanup on macOS.
clean_cmd='nh clean all --keep 5 --keep-since 7d --keep-one'
[ "$("$dotfiles" clean)" = "$clean_cmd
mo clean
mo optimize" ]
[ "$("$dotfiles" clean --keep 3)" = "$clean_cmd --keep 3
mo clean
mo optimize" ]
for flag in --dry -n -vn; do
	[ "$("$dotfiles" clean "$flag")" = "$clean_cmd $flag
mo clean --dry-run
mo optimize --dry-run" ]
done
[ "$("$dotfiles" clean -- --dry)" = "$clean_cmd --dry
mo clean --dry-run
mo optimize --dry-run" ]
[ "$("$dotfiles" clean --help)" = "$clean_cmd --help" ]
[ "$("$dotfiles" clean -h)" = "$clean_cmd -h" ]
[ "$(DOTFILES_TEST_PLATFORM=Linux "$dotfiles" clean)" = "$clean_cmd" ]
if output=$(DOTFILES_TEST_NH_FAIL=1 "$dotfiles" clean); then
	exit 1
fi
[ -z "$output" ]
expect_error "Usage:" gc

[ "$("$dotfiles" write-flake)" = 'nix run .#write-flake' ]
for action in write-flake check install-nix; do
	expect_error "Usage:" "$action" --extra
done
expect_error "Usage:" facter -H selected-host -- --extra

rm "$launcher"
printf '%s\n' 'existing launcher' >"$launcher"
output=$("$dotfiles" switch 2>"$test_dir/stderr")
[ "$output" = 'nh darwin switch . -H local-host' ]
[ "$(cat "$launcher")" = 'existing launcher' ]
grep -qF "Skipping launcher symlink because $launcher already exists." "$test_dir/stderr"

rm "$launcher"
mkdir "$launcher"
output=$("$dotfiles" switch 2>"$test_dir/stderr")
[ "$output" = 'nh darwin switch . -H local-host' ]
[ -d "$launcher" ]
[ ! -L "$launcher" ]
grep -qF "Skipping launcher symlink because $launcher already exists." "$test_dir/stderr"
