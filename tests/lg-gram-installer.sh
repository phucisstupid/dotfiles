#!/usr/bin/env bash
set -euo pipefail

# Only source the pure selection and flake helpers. Never invoke the installer.
cd "$(dirname "$0")/.."
# shellcheck source=modules/hosts/lg-gram/_install.sh
source modules/hosts/lg-gram/_install.sh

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
device=/dev/disk/by-id/nvme-Test
write_flake "$work" path:./dotfiles
grep -Fq "device = \"$device\"" "$work/flake.nix"
grep -Fq 'inputs.dotfiles.url = "path:./dotfiles"' "$work/flake.nix"
echo 'LG Gram installer checks passed.'
