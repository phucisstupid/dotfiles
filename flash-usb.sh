#!/bin/bash
# Download the latest LG Gram release and flash a USB drive from macOS.
set -euo pipefail
# Prefer Apple's disk tools even when GNU coreutils are installed.
PATH=/usr/bin:/bin:/usr/sbin:/sbin:$PATH

die() {
	printf '%s\n' "$*" >&2
	exit 1
}

latest_iso() {
	local repo=phucisstupid/dotfiles release sums pattern
	release=$(curl -q -fsSL --retry 2 "https://api.github.com/repos/$repo/releases/latest")
	tag=$(jq -er '.tag_name | select(test("^lg-gram-[a-zA-Z0-9._-]+$"))' <<<"$release") ||
		die "The latest release is not an LG Gram ISO."

	# Pin all downloads to the same release, even if another is published mid-run.
	base="https://github.com/$repo/releases/download/$tag"
	sums=$(curl -q -fsSL --retry 2 "$base/SHA256SUMS")
	pattern='^([a-f0-9]{64})  (lg-gram[A-Za-z0-9._-]*\.iso)$'
	[[ $sums =~ $pattern ]] || die "Unexpected SHA256SUMS for $tag."
	digest=${BASH_REMATCH[1]}
	iso=${BASH_REMATCH[2]}
	assets=$(jq -er --arg iso "$iso" '
		[.assets[] | select(.state == "uploaded") | .name] |
		if index($iso) then $iso else map(select(startswith($iso + ".part"))) | sort[] end
	' <<<"$release") || die "Missing ISO assets for $tag."
	printf 'Latest release: %s\n' "$tag"
}

verified() {
	local result
	result=$(shasum -a 256 <"$1") || return 1
	[[ ${result%% *} == "$digest" ]]
}

download_iso() {
	local asset candidate expected number=1
	# Remember the first free path, but prefer a verified copy at either name.
	image=
	for candidate in "$HOME/Downloads/$iso" "$HOME/Downloads/$tag.iso"; do
		if [[ -f $candidate && ! -L $candidate ]] && verified "$candidate"; then
			image=$candidate
			return
		fi
		if [[ -z $image && ! -e $candidate && ! -L $candidate ]]; then
			image=$candidate
		fi
	done
	[[ -n $image ]] || die "Both ISO paths are occupied. Move $HOME/Downloads/$iso aside and retry."

	partial=$(mktemp "$HOME/Downloads/.lg-gram.XXXXXX")
	trap 'rm -f "$partial"' EXIT
	while IFS= read -r asset; do
		printf -v expected '%s.part%02d' "$iso" "$number"
		[[ $asset == "$iso" || $asset == "$expected" ]] || die "Expected $expected, got $asset."
		printf 'Downloading %s\n' "$asset"
		curl -q -fL --progress-bar "$base/$asset" >>"$partial"
		number=$((number + 1))
	done <<<"$assets"
	verified "$partial" || die "ISO checksum failed. No USB was written."
	mv -n "$partial" "$image"
	[[ ! -e $partial ]] || die "Could not save $image."
	trap - EXIT
}

usb_disks() {
	local ids id
	ids=$(diskutil list -plist external physical | plutil -extract WholeDisks json -o - - | jq -r '.[]') || return 1
	while IFS= read -r id; do
		[[ $id =~ ^disk[0-9]+$ ]] || continue
		diskutil info -plist "$id" | plutil -convert json -o - - | jq -c --arg id "$id" '
			select(.DeviceIdentifier == $id and .WholeDisk and .Internal == false and
				.BusProtocol == "USB" and .WritableMedia and .TotalSize > 0) |
			{DeviceIdentifier, MediaName, TotalSize, DeviceTreePath, DiskUUID}'
	done <<<"$ids"
}

check_disk() {
	local current
	current=$(usb_disks | jq -c --arg disk "$disk" 'select(.DeviceIdentifier == $disk)')
	[[ $current == "$selected" ]] || die "USB disconnected or changed. Stopping."
}

write_usb() {
	sudo -v
	check_disk
	diskutil unmountDisk "$disk"
	check_disk
	sudo -n /bin/dd of="/dev/r$disk" bs=4m status=progress
	sync
	diskutil eject "$disk"
	echo "USB ready. Boot the LG Gram from the USB in UEFI mode."
}

main() {
	local disks selected disk answer bytes
	[[ $(uname -s) == Darwin ]] || die "Run this on macOS."
	command -v jq >/dev/null || die "This Mac needs jq. Install it with brew install jq."
	latest_iso
	disks=$(usb_disks)
	[[ -n $disks ]] || die "No writable external USB disk found. Connect one and try again."
	jq -r '"\(.DeviceIdentifier)  \(.MediaName)  \((.TotalSize / 100000000 | floor) / 10) GB"' <<<"$disks"
	read -rp 'USB disk identifier (Enter to cancel): ' disk
	selected=$(jq -ce --arg disk "$disk" 'select(.DeviceIdentifier == $disk)' <<<"$disks") ||
		die "No listed USB disk selected."

	download_iso
	printf 'SHA-256 verified: %s\n' "$image"
	bytes=$(wc -c <"$image")
	jq -e --argjson bytes "$bytes" '.TotalSize >= $bytes' <<<"$selected" >/dev/null || die "USB drive is too small."
	check_disk
	diskutil list "$disk"
	read -rp "All data on $disk will be lost. Type ERASE $disk to continue: " answer
	[[ $answer == "ERASE $disk" ]] || die "Cancelled."

	# Open the ISO as the current user. Only the raw USB write needs root.
	write_usb <"$image"
}

if [[ ${BASH_SOURCE[0]:-$0} == "$0" ]]; then
	# curl supplies the script on stdin. Always read confirmations from the terminal.
	main </dev/tty
fi
