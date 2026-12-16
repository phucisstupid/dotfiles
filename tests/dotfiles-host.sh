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
cp "$(dirname "$0")/../dotfiles" "$dotfiles"

for flag in help -h --help; do
	PATH="$test_dir/no-tools" "$dotfiles" "$flag" >/dev/null
done

cat >"$stub_dir/stub" <<'EOF'
#!/bin/sh
case "${0##*/}" in
uname)
  case "${1:-}" in
  -m) printf '%s\n' "${DOTFILES_TEST_ARCH:-x86_64}" ;;
  *) printf '%s\n' "${DOTFILES_TEST_PLATFORM:-Darwin}" ;;
  esac
  ;;
hostname) printf '%s\n' local-host ;;
sudo)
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
  if [ "${DOTFILES_TEST_PKGUTIL_STATUS:-0}" -ne 0 ]; then
    exit "${DOTFILES_TEST_PKGUTIL_STATUS}"
  fi
  if [ "${DOTFILES_TEST_PKG_SIGNATURE+set}" = set ]; then
    printf '%s\n' "$DOTFILES_TEST_PKG_SIGNATURE"
  else
    printf '%s\n' \
      '   Status: signed by a developer certificate issued by Apple for distribution' \
      '   Notarization: trusted by the Apple notary service' \
      '    1. Developer ID Installer: Determinate Systems, Inc. (X3JQ4VPJZ6)'
  fi
  ;;
git)
  [ "$PWD" = "$DOTFILES_TEST_REPO" ] || exit 1
  case "${1:-}" in
  symbolic-ref)
    if [ "${DOTFILES_TEST_BRANCH-main}" = "" ]; then
      exit 1
    fi
    printf '%s\n' "${DOTFILES_TEST_BRANCH-main}"
    ;;
  status)
    if [ -n "${DOTFILES_TEST_GIT_STATUS:-}" ]; then
      printf '%s\n' "$DOTFILES_TEST_GIT_STATUS"
    fi
    ;;
  *)
    printf '%s %s\n' "${0##*/}" "$*"
    ;;
  esac
  ;;
nix)
  [ "$PWD" = "$DOTFILES_TEST_REPO" ] || exit 1
  if [ "${1:-}" = eval ] && [ "${2:-}" = --raw ] && [ "${3:-}" = --no-write-lock-file ] &&
    [ "${4:-}" = --option ] && [ "${5:-}" = allow-import-from-derivation ] && [ "${6:-}" = false ] &&
    [ "${8:-}" = --apply ]; then
    if [ "${DOTFILES_TEST_CHECKS+set}" = set ]; then
      printf '%s\n' "$DOTFILES_TEST_CHECKS"
    else
      case "${7:-}" in
      .#checks.aarch64-darwin)
        printf '%s\n' check-flake-file darwin-macbook-air-optin-smoke darwin-macbook-air-smoke dotfiles-launcher treefmt
        ;;
      .#checks.x86_64-linux)
        printf '%s\n' check-flake-file dotfiles-launcher nixos-lg-gram-optin-smoke nixos-lg-gram-smoke treefmt
        ;;
      *) exit 1 ;;
      esac
    fi
  else
    printf '%s %s\n' "${0##*/}" "$*"
  fi
  ;;
curl)
  printf '%s %s\n' "${0##*/}" "$*"
  prev=""
  for arg in "$@"; do
    if [ "$prev" = -o ]; then
      printf '%s\n' 'fake-pkg' >"$arg"
      break
    fi
    prev="$arg"
  done
  ;;
nh | sh)
  [ "$PWD" = "$DOTFILES_TEST_REPO" ] || exit 1
  printf '%s %s\n' "${0##*/}" "$*"
  ;;
esac
EOF
chmod +x "$stub_dir/stub"
for command in uname hostname sudo nixos-facter git nh nix sh curl pkgutil; do
	ln -s stub "$stub_dir/$command"
done
for command in cat chmod dirname grep ln mkdir mktemp mv readlink rm; do
	ln -s "$(command -v "$command")" "$stub_dir/$command"
done
export PATH="$stub_dir"
export DOTFILES_TEST_REPO="$test_dir"

run_dotfiles() {
	HOME="$test_home" XDG_CONFIG_HOME="" DOTFILES_LOCAL_FLAKE="" "$dotfiles" "$@"
}

# Darwin build does not install the launcher symlink.
[ "$(DOTFILES_TEST_PLATFORM=Darwin run_dotfiles build)" = 'nh darwin build . -H local-host' ]
[ ! -e "$launcher" ]
[ "$(DOTFILES_TEST_PLATFORM=Darwin run_dotfiles build --host=selected-host -- --dry)" = 'nh darwin build . -H selected-host --dry' ]

[ "$(DOTFILES_TEST_PLATFORM=Darwin run_dotfiles switch)" = 'nh darwin switch . -H local-host' ]
[ "$(readlink "$launcher")" = "$dotfiles" ]
[ "$(DOTFILES_TEST_PLATFORM=Darwin run_dotfiles switch --host=selected-host -- --dry)" = 'nh darwin switch . -H selected-host --dry' ]

# The installed command resolves the checkout even when called from elsewhere and uses --inputs-from . for nh.
rm "$stub_dir/nh"
output=$(
	cd "$test_home"
	HOME="$test_home" PATH="$test_home/.local/bin:$PATH" DOTFILES_TEST_PLATFORM=Darwin \
		dotfiles switch -H selected-host
)
[ "$output" = 'nix run --inputs-from . nixpkgs#nh -- darwin switch . -H selected-host' ]
[ "$(run_dotfiles gc --dry)" = 'nix run --inputs-from . nixpkgs#nh -- clean all --keep 5 --keep-since 7d --keep-one --dry' ]
ln -s stub "$stub_dir/nh"

# Darwin update requires clean main and switches directly.
[ "$(DOTFILES_TEST_PLATFORM=Darwin run_dotfiles update -H selected-host)" = 'git pull --ff-only
nh darwin switch . -H selected-host' ]

# Linux build/switch/update require a local hardware flake.
for action in build switch update; do
	if output=$(DOTFILES_TEST_PLATFORM=Linux run_dotfiles "$action" --host selected-host 2>&1); then
		printf '%s\n' "Linux $action must fail when the local hardware flake is missing." >&2
		exit 1
	fi
	printf '%s\n' "$output" | grep -qF "Missing local hardware flake at $local_flake/flake.nix."
done

# Create the default local hardware flake and verify Linux build, update, and facter without git add.
mkdir -p "$local_flake"
printf '%s\n' '{ }' >"$local_flake/flake.nix"

[ "$(DOTFILES_TEST_PLATFORM=Linux run_dotfiles build --host=selected-host)" = "nh os build path:$local_flake -H selected-host --override-input dotfiles ." ]
[ "$(cat "$report")" = '{}' ]
[ ! -e "$test_dir/modules/hosts/selected-host/facter.json" ]

# Existing facter.json is reused during build/switch without re-scanning.
[ "$(DOTFILES_TEST_PLATFORM=Linux DOTFILES_TEST_FACTER_STATUS=1 run_dotfiles build --host=selected-host -- --dry)" = "nh os build path:$local_flake -H selected-host --override-input dotfiles . --dry" ]

# Linux update pulls main, refreshes the local flake dotfiles input, switches, and updates stale launcher symlink.
ln -sfn "$test_dir/stale-dotfiles" "$launcher"
[ "$(DOTFILES_TEST_PLATFORM=Linux run_dotfiles update --host selected-host)" = "git pull --ff-only
nix flake update dotfiles --flake path:$local_flake
nh os switch path:$local_flake -H selected-host --override-input dotfiles ." ]
[ "$(readlink "$launcher")" = "$dotfiles" ]

# XDG_CONFIG_HOME and DOTFILES_LOCAL_FLAKE (including relative paths) override the local flake path.
xdg_config="$test_dir/xdg"
xdg_flake="$xdg_config/selected-host-nixos"
mkdir -p "$xdg_flake"
printf '%s\n' '{ }' >"$xdg_flake/flake.nix"
printf '%s\n' '{"xdg":true}' >"$xdg_flake/facter.json"
[ "$(HOME="$test_home" XDG_CONFIG_HOME="$xdg_config" DOTFILES_LOCAL_FLAKE="" DOTFILES_TEST_PLATFORM=Linux "$dotfiles" build -H selected-host)" = "nh os build path:$xdg_flake -H selected-host --override-input dotfiles ." ]

custom_flake="$test_home/custom-flake"
mkdir -p "$custom_flake"
printf '%s\n' '{ }' >"$custom_flake/flake.nix"
printf '%s\n' '{"custom":true}' >"$custom_flake/facter.json"
output=$(
	cd "$test_home"
	HOME="$test_home" DOTFILES_LOCAL_FLAKE="custom-flake/" DOTFILES_TEST_PLATFORM=Linux \
		"$dotfiles" build -H selected-host
)
[ "$output" = "nh os build path:$custom_flake -H selected-host --override-input dotfiles ." ]

# Linux facter writes atomically into the local flake using --inputs-from . and never runs git add.
rm "$stub_dir/nixos-facter"
export DOTFILES_TEST_FACTER_COMMAND='nix --extra-experimental-features nix-command flakes run --inputs-from . nixpkgs#nixos-facter'
output=$(DOTFILES_TEST_PLATFORM=Linux DOTFILES_TEST_REPORT='{"new":true}' run_dotfiles facter --host selected-host)
[ -z "$output" ]
[ "$(cat "$report")" = '{"new":true}' ]
[ ! -e "$test_dir/modules/hosts/selected-host/facter.json" ]

if output=$(DOTFILES_TEST_PLATFORM=Linux DOTFILES_TEST_REPORT='partial' DOTFILES_TEST_FACTER_STATUS=1 run_dotfiles facter --host selected-host) || [ -n "$output" ]; then
	printf '%s\n' 'A failed scan must fail without modifying the existing report.' >&2
	exit 1
fi
[ "$(cat "$report")" = '{"new":true}' ]
set -- "$report".*
[ ! -e "$1" ]

# Read-only local flake fails fast with actionable message on write actions (facter, update, build without report),
# while build still succeeds if facter.json already exists and is readable.
ro_flake="$test_dir/ro-flake"
mkdir -p "$ro_flake"
printf '%s\n' '{ }' >"$ro_flake/flake.nix"
chmod 0555 "$ro_flake"
for action in facter update build; do
	if output=$(HOME="$test_home" DOTFILES_LOCAL_FLAKE="$ro_flake" DOTFILES_TEST_PLATFORM=Linux "$dotfiles" "$action" -H selected-host 2>&1); then
		chmod 0755 "$ro_flake"
		printf '%s\n' "Linux $action must fail when local flake directory is read-only and write is required." >&2
		exit 1
	fi
	printf '%s\n' "$output" | grep -qF "Local hardware flake directory '$ro_flake' is not writable by the current user."
done
chmod 0755 "$ro_flake"
printf '%s\n' '{}' >"$ro_flake/facter.json"
chmod 0555 "$ro_flake"
[ "$(HOME="$test_home" DOTFILES_LOCAL_FLAKE="$ro_flake" DOTFILES_TEST_PLATFORM=Linux "$dotfiles" build -H selected-host)" = "nh os build path:$ro_flake -H selected-host --override-input dotfiles ." ]
chmod 0755 "$ro_flake"

# Unsupported-platform facter (Darwin) and install-nix (Linux) write to stderr and exit non-zero.
if stdout=$(DOTFILES_TEST_PLATFORM=Darwin run_dotfiles facter 2>"$test_dir/stderr") ||
	[ -n "$stdout" ] ||
	[ "$(cat "$test_dir/stderr")" != "facter is only supported on Linux." ]; then
	printf '%s\n' 'facter on Darwin must write to stderr and exit non-zero.' >&2
	exit 1
fi

if stdout=$(DOTFILES_TEST_PLATFORM=Linux run_dotfiles install-nix 2>"$test_dir/stderr") ||
	[ -n "$stdout" ] ||
	[ "$(cat "$test_dir/stderr")" != "install-nix is only supported on macOS." ]; then
	printf '%s\n' 'install-nix on Linux must write to stderr and exit non-zero.' >&2
	exit 1
fi

# install-nix on Darwin reports already installed when nix is present, or downloads and verifies the signed Determinate .pkg.
[ "$(DOTFILES_TEST_PLATFORM=Darwin run_dotfiles install-nix)" = "Nix is already installed." ]

rm "$stub_dir/nix"
install_tmp="$test_dir/install-tmp"
mkdir -p "$install_tmp"
output=$(TMPDIR="$install_tmp/" DOTFILES_TEST_PLATFORM=Darwin run_dotfiles install-nix)
printf '%s\n' "$output" | grep -qF "Installing Determinate Nix (required by MacBook-Air nix.enable = false)..."
printf '%s\n' "$output" | grep -qF "curl --proto =https --tlsv1.2 -sSfL https://install.determinate.systems/determinate-pkg/stable/Universal -o $install_tmp/determinate-nix."
printf '%s\n' "$output" | grep -qE "^sudo installer -pkg $install_tmp/determinate-nix\\.[^/]+/Determinate\\.pkg -target /\$"
set -- "$install_tmp"/determinate-nix.*
[ ! -e "$1" ]

# install-nix must reject invalid/wrong-signer packages and pkgutil failures without calling sudo installer.
if output=$(TMPDIR="$install_tmp/" DOTFILES_TEST_PLATFORM=Darwin DOTFILES_TEST_PKG_SIGNATURE="Developer ID Installer: Untrusted Corp (FAKE123456)" run_dotfiles install-nix 2>&1); then
	printf '%s\n' 'install-nix must reject packages with unexpected signer or missing notarization.' >&2
	exit 1
fi
printf '%s\n' "$output" | grep -qF "Determinate.pkg failed signature/notarization verification."
if printf '%s\n' "$output" | grep -qF "sudo installer"; then
	printf '%s\n' 'install-nix must not run sudo installer when verification fails.' >&2
	exit 1
fi
set -- "$install_tmp"/determinate-nix.*
[ ! -e "$1" ]

if output=$(TMPDIR="$install_tmp/" DOTFILES_TEST_PLATFORM=Darwin DOTFILES_TEST_PKGUTIL_STATUS=1 run_dotfiles install-nix 2>&1); then
	printf '%s\n' 'install-nix must fail when pkgutil --check-signature exits non-zero.' >&2
	exit 1
fi
if printf '%s\n' "$output" | grep -qF "sudo installer"; then
	printf '%s\n' 'install-nix must not run sudo installer when pkgutil fails.' >&2
	exit 1
fi
ln -s stub "$stub_dir/nix"

if run_dotfiles install-nix --extra >/dev/null 2>&1; then
	printf '%s\n' 'install-nix must reject extra arguments.' >&2
	exit 1
fi

# update refuses non-main branch, detached HEAD, and dirty working tree.
if output=$(DOTFILES_TEST_PLATFORM=Darwin DOTFILES_TEST_BRANCH=feature run_dotfiles update 2>&1) ||
	[ "$output" != "Refusing to update from 'feature'; switch to 'main' first." ]; then
	printf '%s\n' 'update must refuse non-main branches.' >&2
	exit 1
fi

if output=$(DOTFILES_TEST_PLATFORM=Darwin DOTFILES_TEST_BRANCH="" run_dotfiles update 2>&1) ||
	[ "$output" != "Refusing to update from 'detached HEAD'; switch to 'main' first." ]; then
	printf '%s\n' 'update must refuse detached HEAD.' >&2
	exit 1
fi

if output=$(DOTFILES_TEST_PLATFORM=Darwin DOTFILES_TEST_GIT_STATUS=" M dotfiles" run_dotfiles update 2>&1) ||
	[ "$output" != "Working tree is not clean; commit or stash changes before running update." ]; then
	printf '%s\n' 'update must refuse a dirty working tree.' >&2
	exit 1
fi

for flag in -H --host; do
	if output=$(run_dotfiles update "$flag" 2>&1) || [ "$output" != "$flag requires a hostname." ]; then
		printf '%s\n' 'update with a missing host must fail before running Git or nh.' >&2
		exit 1
	fi
done

for bad in --host= --host=-bad; do
	if output=$(run_dotfiles build "$bad" 2>&1) || [ "$output" != "--host requires a hostname." ]; then
		printf '%s\n' 'build with an invalid --host= value must fail before running nh.' >&2
		exit 1
	fi
done

if run_dotfiles facter -H selected-host -- --extra >/dev/null 2>&1; then
	printf '%s\n' 'facter must reject extra arguments.' >&2
	exit 1
fi

# Host validation runs on both Darwin and Linux.
for platform in Darwin Linux; do
	for action in build switch update; do
		for host in missing-host ../hosts/selected-host; do
			if output=$(DOTFILES_TEST_PLATFORM="$platform" run_dotfiles "$action" --host "$host" 2>&1) ||
				[ "$output" != "Unknown host '$host'." ]; then
				printf '%s\n' "$platform $action with an unknown host must fail before running sudo, Git, or nh." >&2
				exit 1
			fi
		done
	done
done

for host in missing-host ../hosts/selected-host; do
	if output=$(DOTFILES_TEST_PLATFORM=Linux run_dotfiles facter --host "$host" 2>&1) ||
		[ "$output" != "Unknown host '$host'." ]; then
		printf '%s\n' "facter with an unknown host must fail before running sudo." >&2
		exit 1
	fi
done

# check discovers and builds all flake checks dynamically with IFD disabled (and does not double-run tests/dotfiles-host.sh).
[ "$(DOTFILES_TEST_PLATFORM=Darwin DOTFILES_TEST_ARCH=arm64 run_dotfiles check)" = 'sh -n ./dotfiles
nix build --no-link --no-write-lock-file --option allow-import-from-derivation false .#checks.aarch64-darwin.check-flake-file .#checks.aarch64-darwin.darwin-macbook-air-optin-smoke .#checks.aarch64-darwin.darwin-macbook-air-smoke .#checks.aarch64-darwin.dotfiles-launcher .#checks.aarch64-darwin.treefmt' ]

[ "$(DOTFILES_TEST_PLATFORM=Linux DOTFILES_TEST_ARCH=x86_64 run_dotfiles check)" = 'sh -n ./dotfiles
nix build --no-link --no-write-lock-file --option allow-import-from-derivation false .#checks.x86_64-linux.check-flake-file .#checks.x86_64-linux.dotfiles-launcher .#checks.x86_64-linux.nixos-lg-gram-optin-smoke .#checks.x86_64-linux.nixos-lg-gram-smoke .#checks.x86_64-linux.treefmt' ]

if stdout=$(DOTFILES_TEST_PLATFORM=Darwin DOTFILES_TEST_ARCH=x86_64 run_dotfiles check 2>"$test_dir/stderr") ||
	[ -n "$stdout" ] ||
	[ "$(cat "$test_dir/stderr")" != "Unsupported system 'Darwin/x86_64'; flake checks are defined for aarch64-darwin and x86_64-linux." ]; then
	printf '%s\n' 'check must fail clearly on x86_64-darwin.' >&2
	exit 1
fi

if stdout=$(DOTFILES_TEST_PLATFORM=Linux DOTFILES_TEST_ARCH=aarch64 run_dotfiles check 2>"$test_dir/stderr") ||
	[ -n "$stdout" ] ||
	[ "$(cat "$test_dir/stderr")" != "Unsupported system 'Linux/aarch64'; flake checks are defined for aarch64-darwin and x86_64-linux." ]; then
	printf '%s\n' 'check must fail clearly on aarch64-linux.' >&2
	exit 1
fi

if DOTFILES_TEST_PLATFORM=Linux DOTFILES_TEST_ARCH=x86_64 DOTFILES_TEST_CHECKS="" run_dotfiles check >/dev/null 2>"$test_dir/stderr" ||
	[ "$(cat "$test_dir/stderr")" != "No flake checks defined for 'x86_64-linux'." ]; then
	printf '%s\n' 'check must fail clearly when no flake checks are discovered.' >&2
	exit 1
fi

[ "$(run_dotfiles fmt)" = 'nix fmt --no-write-lock-file' ]
[ "$(run_dotfiles fmt -- --fail-on-change)" = 'nix fmt --no-write-lock-file -- --fail-on-change' ]
[ "$(run_dotfiles fmt --fail-on-change)" = 'nix fmt --no-write-lock-file -- --fail-on-change' ]

[ "$(run_dotfiles gc)" = 'nh clean all --keep 5 --keep-since 7d --keep-one' ]
[ "$(run_dotfiles gc --dry)" = 'nh clean all --keep 5 --keep-since 7d --keep-one --dry' ]
[ "$(run_dotfiles gc -- --dry)" = 'nh clean all --keep 5 --keep-since 7d --keep-one --dry' ]
[ "$(run_dotfiles gc --keep 3)" = 'nh clean all --keep 5 --keep-since 7d --keep-one --keep 3' ]

[ "$(run_dotfiles write-flake)" = 'nix run .#write-flake' ]
if run_dotfiles write-flake --extra >/dev/null 2>&1; then
	printf '%s\n' 'write-flake must reject extra arguments.' >&2
	exit 1
fi
if run_dotfiles check --extra >/dev/null 2>&1; then
	printf '%s\n' 'check must reject extra arguments.' >&2
	exit 1
fi

rm "$launcher"
printf '%s\n' 'existing launcher' >"$launcher"
output=$(run_dotfiles switch 2>"$test_dir/stderr")
[ "$output" = 'nh darwin switch . -H local-host' ]
[ "$(cat "$launcher")" = 'existing launcher' ]
grep -qF "Skipping launcher symlink because $launcher already exists." "$test_dir/stderr"

rm "$launcher"
mkdir "$launcher"
output=$(run_dotfiles switch 2>"$test_dir/stderr")
[ "$output" = 'nh darwin switch . -H local-host' ]
[ -d "$launcher" ]
[ ! -L "$launcher" ]
grep -qF "Skipping launcher symlink because $launcher already exists." "$test_dir/stderr"
