#!/bin/sh
set -eu

test_dir=$(mktemp -d)
test_dir=$(cd "$test_dir" && pwd -P)
trap 'rm -rf "$test_dir"' EXIT
dotfiles="$test_dir/dotfiles"
stub_dir="$test_dir/stubs"
test_home="$test_dir/home"
launcher="$test_home/.local/bin/dotfiles"
report="$test_dir/modules/hosts/selected-host/facter.json"
mkdir -p "$stub_dir" "$(dirname "$report")"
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
  [ "$*" = "${DOTFILES_TEST_FACTER_COMMAND:-nixos-facter}" ] || exit 1
  default_report='{}'
  printf '%s\n' "${DOTFILES_TEST_REPORT:-$default_report}"
  exit "${DOTFILES_TEST_FACTER_STATUS:-0}"
  ;;
git | nh | nix | sh)
  [ "$PWD" = "$DOTFILES_TEST_REPO" ] || exit 1
  printf '%s %s\n' "${0##*/}" "$*"
  ;;
esac
EOF
chmod +x "$stub_dir/stub"
for command in uname hostname sudo nixos-facter git nh nix sh; do
	ln -s stub "$stub_dir/$command"
done
for command in cat dirname grep ln mkdir mktemp mv readlink rm; do
	ln -s "$(command -v "$command")" "$stub_dir/$command"
done
export PATH="$stub_dir"
export DOTFILES_TEST_REPO="$test_dir"

run_dotfiles() {
	HOME="$test_home" "$dotfiles" "$@"
}

# build does not install the launcher symlink.
[ "$(DOTFILES_TEST_PLATFORM=Darwin run_dotfiles build)" = 'nh darwin build . -H local-host' ]
[ ! -e "$launcher" ]
[ "$(DOTFILES_TEST_PLATFORM=Darwin run_dotfiles build --host=selected-host -- --dry)" = 'nh darwin build . -H selected-host --dry' ]

[ "$(DOTFILES_TEST_PLATFORM=Darwin run_dotfiles switch)" = 'nh darwin switch . -H local-host' ]
[ "$(readlink "$launcher")" = "$dotfiles" ]
[ "$(DOTFILES_TEST_PLATFORM=Darwin run_dotfiles switch --host=selected-host -- --dry)" = 'nh darwin switch . -H selected-host --dry' ]

# The installed command resolves the checkout even when called from elsewhere.
rm "$stub_dir/nh"
output=$(
	cd "$test_home"
	HOME="$test_home" PATH="$test_home/.local/bin:$PATH" DOTFILES_TEST_PLATFORM=Darwin \
		dotfiles switch -H selected-host
)
[ "$output" = 'nix run nixpkgs#nh -- darwin switch . -H selected-host' ]
ln -s stub "$stub_dir/nh"

ln -sfn "$test_dir/stale-dotfiles" "$launcher"
[ "$(DOTFILES_TEST_PLATFORM=Linux run_dotfiles update --host selected-host)" = 'git checkout main
git pull --ff-only
git add modules/hosts/selected-host/facter.json
nh os switch . -H selected-host' ]
[ "$(readlink "$launcher")" = "$dotfiles" ]
[ "$(cat "$report")" = '{}' ]

[ "$(DOTFILES_TEST_PLATFORM=Linux run_dotfiles build --host=selected-host)" = 'git add modules/hosts/selected-host/facter.json
nh os build . -H selected-host' ]

rm "$stub_dir/nixos-facter"
export DOTFILES_TEST_FACTER_COMMAND='nix --extra-experimental-features nix-command flakes run nixpkgs#nixos-facter'
[ "$(DOTFILES_TEST_PLATFORM=Linux DOTFILES_TEST_REPORT='{"new":true}' run_dotfiles facter --host selected-host)" = 'git add modules/hosts/selected-host/facter.json' ]
[ "$(cat "$report")" = '{"new":true}' ]

if output=$(DOTFILES_TEST_PLATFORM=Linux DOTFILES_TEST_REPORT='partial' DOTFILES_TEST_FACTER_STATUS=1 run_dotfiles facter --host selected-host) || [ -n "$output" ]; then
	printf '%s\n' 'A failed scan must fail before staging the report.' >&2
	exit 1
fi
[ "$(cat "$report")" = '{"new":true}' ]
set -- "$report".*
[ ! -e "$1" ]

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

for action in build facter switch; do
	for host in missing-host ../hosts/selected-host; do
		if output=$(DOTFILES_TEST_PLATFORM=Linux run_dotfiles "$action" --host "$host" 2>&1) ||
			[ "$output" != "Unknown host '$host'." ]; then
			printf '%s\n' "$action with an unknown host must fail before running sudo, Git, or nh." >&2
			exit 1
		fi
	done
done

# check, fmt, gc, and write-flake subcommands.
[ "$(DOTFILES_TEST_PLATFORM=Darwin DOTFILES_TEST_ARCH=arm64 run_dotfiles check)" = 'sh -n ./dotfiles
sh tests/dotfiles-host.sh
nix build --no-link --no-write-lock-file .#checks.aarch64-darwin.treefmt .#checks.aarch64-darwin.check-flake-file
nix eval --no-write-lock-file .#darwinConfigurations.MacBook-Air.system.drvPath' ]

[ "$(DOTFILES_TEST_PLATFORM=Darwin DOTFILES_TEST_ARCH=x86_64 run_dotfiles check)" = 'sh -n ./dotfiles
sh tests/dotfiles-host.sh
nix build --no-link --no-write-lock-file .#checks.x86_64-darwin.treefmt .#checks.x86_64-darwin.check-flake-file
nix eval --no-write-lock-file .#darwinConfigurations.MacBook-Air.system.drvPath' ]

[ "$(DOTFILES_TEST_PLATFORM=Linux DOTFILES_TEST_ARCH=x86_64 run_dotfiles check)" = 'sh -n ./dotfiles
sh tests/dotfiles-host.sh
nix build --no-link --no-write-lock-file .#checks.x86_64-linux.treefmt .#checks.x86_64-linux.check-flake-file' ]

[ "$(DOTFILES_TEST_PLATFORM=Linux DOTFILES_TEST_ARCH=aarch64 run_dotfiles check)" = 'sh -n ./dotfiles
sh tests/dotfiles-host.sh
nix build --no-link --no-write-lock-file .#checks.aarch64-linux.treefmt .#checks.aarch64-linux.check-flake-file' ]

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
