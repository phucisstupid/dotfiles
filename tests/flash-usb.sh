#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
source ./flash-usb.sh

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
checksum=$(printf 'firstsecond' | shasum -a 256)

# Supply JSON fixtures to Apple's plutil. Emulate its two operations on Linux CI.
if [[ $(uname -s) != Darwin ]]; then
	uname() { echo Darwin; }
	plutil() {
		case "$1" in
		-extract) jq '.WholeDisks' ;;
		-convert) cat ;;
		esac
	}
fi

curl() {
	local url=${!#}
	case "$url" in
	https://api.github.com/repos/phucisstupid/dotfiles/releases/latest)
		if [[ $scenario == single ]]; then
			echo '{"tag_name":"lg-gram-release","assets":[{"name":"lg-gram-new.iso","state":"uploaded"}]}'
			return
		fi
		echo '{"tag_name":"lg-gram-release","assets":[
			{"name":"lg-gram-new.iso.part02","state":"uploaded"},
			{"name":"lg-gram-new.iso.part01","state":"uploaded"}]}'
		;;
	https://github.com/phucisstupid/dotfiles/releases/download/lg-gram-release/SHA256SUMS)
		echo "${checksum%% *}  lg-gram-new.iso"
		;;
	*/lg-gram-new.iso) printf firstsecond ;;
	*/lg-gram-new.iso.part01)
		[[ $scenario != cached* ]] || die "Downloaded an already verified ISO."
		printf first
		;;
	*/lg-gram-new.iso.part02)
		[[ $scenario != interrupted ]] || return 22
		if [[ $scenario == corrupt ]]; then printf bad; else printf second; fi
		;;
	*) die "Unexpected URL $url" ;;
	esac
}

diskutil() {
	local model=Test size=8000000000 protocol=USB
	case "$*" in
	'list -plist external physical') echo '{"WholeDisks":["disk4"]}' ;;
	'info -plist disk4')
		[[ $scenario != small ]] || size=1
		[[ $scenario != sata ]] || protocol=SATA
		[[ ! -e "$HOME/swapped" ]] || model=Replacement
		echo "{\"DeviceIdentifier\":\"disk4\",\"MediaName\":\"$model\",\"WritableMedia\":true,
			\"Internal\":false,\"WholeDisk\":true,\"BusProtocol\":\"$protocol\",\"TotalSize\":$size}"
		;;
	'list disk4') echo "Test disk4" ;;
	'unmountDisk disk4')
		[[ $scenario != busy ]] || return 1
		[[ $scenario != swap ]] || touch "$HOME/swapped"
		;;
	'eject disk4') touch "$HOME/ejected" ;;
	*) die "Unexpected diskutil call: $*" ;;
	esac
}

sudo() {
	case "$*" in
	-v) touch "$HOME/authorized" ;;
	'-n /bin/dd of=/dev/rdisk4 bs=4m status=progress') cat >"$HOME/written" ;;
	*) die "Unexpected sudo call: $*" ;;
	esac
}
sync() { :; }

run_case() {
	local scenario=$1 choice=${2:-disk4} answer=${3:-ERASE disk4} status
	HOME="$work/$scenario"
	mkdir -p "$HOME/Downloads"
	case "$scenario" in
	cached) printf firstsecond >"$HOME/Downloads/lg-gram-new.iso" ;;
	cached-alternate) printf firstsecond >"$HOME/Downloads/lg-gram-release.iso" ;;
	collision) printf previous >"$HOME/Downloads/lg-gram-new.iso" ;;
	esac
	set +e
	(
		set -e
		main
	) <<<"$choice
$answer" >"$HOME/log" 2>&1
	status=$?
	set -e
	if [[ $scenario == success || $scenario == single || $scenario == cached* || $scenario == collision ]]; then
		[[ $status == 0 && -f $HOME/ejected && $(cat "$HOME/written") == firstsecond ]] || {
			cat "$HOME/log" >&2
			die "Expected a complete write and eject."
		}
	else
		[[ $status != 0 && ! -e $HOME/written && ! -e $HOME/ejected ]] || die "Unsafe result for $scenario"
		[[ $scenario == swap || $scenario == busy || ! -e $HOME/authorized ]] || die "Early sudo for $scenario"
	fi
}

run_case success
run_case single
run_case cached
run_case cached-alternate
[[ ! -e $HOME/Downloads/lg-gram-new.iso ]]
run_case collision
[[ $(cat "$HOME/Downloads/lg-gram-new.iso") == previous ]]
[[ $(cat "$HOME/Downloads/lg-gram-release.iso") == firstsecond ]]
run_case internal disk0
run_case partition disk4s1
run_case cancel disk4 'ERASE disk5'
for reason in sata small corrupt interrupted busy swap; do run_case "$reason"; done
echo "USB flash checks passed."
