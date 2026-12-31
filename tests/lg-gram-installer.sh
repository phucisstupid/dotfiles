#!/usr/bin/env bash
set -euo pipefail

# Source the helpers without invoking the installer.
cd "$(dirname "$0")/.."
# shellcheck source=modules/hosts/lg-gram/iso/_install.sh
source modules/hosts/lg-gram/iso/_install.sh

fixture='{"blockdevices":[
  {"path":"/dev/nvme0n1","size":500000000000,"type":"disk","tran":"nvme","rm":false,"ro":false,"mountpoints":[null],
   "children":[{"path":"/dev/nvme0n1p1","type":"part","ro":false,"mountpoints":[null]}]},
  {"path":"/dev/vda","type":"disk","size":50000000000,"rm":false,"ro":false,"mountpoints":[null]}
]}'

lsblk() {
	printf '%s\n' "$fixture"
}

expect_disks() {
	local actual
	actual=$(eligible_disks | jq -r 'map(.path) | join(" ")')
	[[ $actual == "$1" ]] || die "Expected '$1', got '$actual'."
}

expect_disks "/dev/nvme0n1 /dev/vda"
chosen=$(choose_disk <<<2)
[[ $(jq -r .path <<<"$chosen") == /dev/vda ]]
for answer in '' 0 3 -1 01 '1+1' 'a[0]' 99999999999; do
	if (choose_disk) <<<"$answer" &>/dev/null; then
		die "Accepted invalid choice '$answer'."
	fi
done

original=$fixture
for change in \
	'.ro = true' '.rm = true' '.tran = "usb"' '.fstype = "iso9660"' \
	'.path = "/dev/zram0"' '.mountpoints = ["/iso"]' \
	'.children[0].mountpoints = [null, "/home"]' '.children[0].mountpoints = ["[SWAP]"]' \
	'.children[0].children = [{"type":"crypt","ro":false,"mountpoints":[null]}]'; do
	fixture=$(jq ".blockdevices[0] |= ($change)" <<<"$original")
	expect_disks /dev/vda
done

# Disko must never pick an existing partition label on another drive.
fixture=$(jq '.blockdevices[0].children[0].partlabel = "disk-main-luks"' <<<"$original")
expect_disks /dev/nvme0n1
fixture=$(jq '.blockdevices[0].children[0].mountpoints = ["/mnt"]' <<<"$fixture")
expect_disks ""
if (choose_disk) <<<1 &>/dev/null; then
	die "Allowed a selection with no eligible disks."
fi

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
if (disk_id "$work/disk-without-stable-id") &>/dev/null; then
	die "Accepted a disk with no stable ID."
fi
device=/dev/disk/by-id/nvme-Test
loadkeys() { loaded=$1; }
for choice in '' 1 2 3; do
	case "$choice" in
	2) expected=colemak_dh ;;
	3) expected=dvorak ;;
	*) expected='' ;;
	esac
	choose_keyboard <<<"$choice" >/dev/null
	[[ $loaded == "/etc/lg-gram-keymaps/${expected:-qwerty}.map" ]]
	write_flake "$work" path:./dotfiles
	grep -Fq "services.xserver.xkb.variant = \"$expected\";" "$work/flake.nix"
done
if (choose_keyboard) <<<0 &>/dev/null; then
	die "Recovery mode continued with installation."
fi
if (
	loadkeys() { return 1; }
	choose_keyboard
) <<<2 &>/dev/null; then
	die "Allowed installation after the keymap failed to load."
fi
choose_keyboard <<<$'invalid\n1' >/dev/null
[[ $keyboard_variant == '' ]]
write_flake "$work" path:./dotfiles
grep -Fq "device = \"$device\"" "$work/flake.nix"
grep -Fq 'inputs.dotfiles.url = "path:./dotfiles"' "$work/flake.nix"

# Keep the full desktop out of the RAM-backed live store before partitioning.
(
	cfg="$work/config"
	nm-online() { :; }
	git() { :; }
	cp() { :; }
	nixos-facter() { touch "$2"; }
	nix() {
		case "$1" in
		eval) jq -n --arg device "$device" '{main: $device}' ;;
		build) echo "$*" >>"$work/builds" ;;
		*) die "Unexpected nix command." ;;
		esac
	}
	prepare_system
	config="path:$cfg#nixosConfigurations.lg-gram.config"
	[[ $(cat "$work/builds") == "build --dry-run --no-link $config.system.build.toplevel
build --out-link $work/partition $config.system.build.destroyFormatMount" ]]
)

# Use a disposable symlink and a stand-in for Disko. Simulate a replacement
# with the same model, serial and path but a new kernel disk sequence.
fixture=$original
selected=$(jq -c '.blockdevices[0]' <<<"$fixture")
disk="$work/nvme0n1"
device="$work/by-id"
touch "$disk"
ln -s "$disk" "$device"
sequence=12
observed=$sequence
findmnt() { echo /; }
cat() {
	[[ $1 == /sys/class/block/nvme0n1/diskseq ]] || die "Unexpected read."
	echo "$observed"
}
read() {
	builtin read -r "$@" || return 1
	if [[ $replace == yes ]]; then observed=13; fi
}
mkdir -p "$work/partition/bin"
stub="$work/partition/bin/disko-destroy-format-mount"
command cat >"$stub" <<'EOF'
#!/bin/sh
printf "%s\n" "$*" >"$0.called"
EOF
chmod +x "$stub"
replace=no
for answer in '' no YES 'yes '; do
	if (partition_disk) <<<"$answer" &>/dev/null || [[ -e $stub.called ]]; then
		die "Unexpected wipe for '$answer'."
	fi
done
replace=yes
if (partition_disk) <<<yes &>/dev/null || [[ -e $stub.called ]]; then
	die "Accepted a replacement disk during confirmation."
fi
replace=no
partition_disk <<<yes >/dev/null
grep -Fxq -- '--yes-wipe-all-disks' "$stub.called"
echo 'LG Gram installer checks passed.'
