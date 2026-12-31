#!/usr/bin/env bash
set -euo pipefail

die() {
	printf 'Installation stopped. %s\n' "$*" >&2
	exit 1
}

choose_keyboard() {
	local choice
	echo "Choose a keyboard for installation, disk unlock and the desktop."
	echo "  1) US QWERTY (default)    2) Colemak-DH    3) Dvorak"
	while true; do
		read -rp "Keyboard number (Enter for US QWERTY, 0 for recovery) > " choice || die "Cancelled."
		case "$choice" in
		'' | 1) keyboard_variant='' ;;
		2) keyboard_variant=colemak_dh ;;
		3) keyboard_variant=dvorak ;;
		0) die "Cancelled." ;;
		*)
			echo "Enter 1, 2, 3 or 0."
			continue
			;;
		esac
		loadkeys "/etc/lg-gram-keymaps/${keyboard_variant:-qwerty}.map" || die "Could not set the keyboard."
		return
	done
}

# Include children so a mounted partition, swap, or active device mapper
# disqualifies the entire disk. Disko identifies the new partitions by label.
eligible_disks() {
	lsblk --json --bytes --tree --output NAME,PATH,TYPE,TRAN,SIZE,MODEL,SERIAL,RO,RM,FSTYPE,MOUNTPOINTS,PARTLABEL |
		jq -c '
			[.blockdevices[] | recurse(.children[]?) |
				select(.partlabel == "disk-main-ESP" or .partlabel == "disk-main-luks") | .path] as $labels |
			[.blockdevices[] |
				select(.type == "disk" and .rm == false and .tran != "usb") |
				select(.path | test("^/dev/(nvme[0-9]+n[0-9]+|[sv]d[a-z]+|mmcblk[0-9]+)$")) |
				select(all(recurse(.children[]?);
					.ro == false and .fstype != "iso9660" and
					(.type == "disk" or .type == "part") and all(.mountpoints[]; . == null))) |
				select(($labels - [recurse(.children[]?) | .path]) == [])]'
}

choose_disk() {
	local disks choice
	disks=$(eligible_disks)
	[[ $disks != '[]' ]] || die "No idle internal disks. Check lsblk for mounted partitions or conflicting Disko labels."
	echo "Choose a disk for a clean LG Gram installation. ALL DATA on the selected disk will be erased." >&2
	jq -r 'to_entries[] | [.key+1, .value.path, ((.value.size/1073741824|floor|tostring)+" GiB"),
		.value.model, .value.serial] | @tsv' <<<"$disks" >&2
	read -rp "Disk number (Enter to cancel) > " choice
	[[ $choice =~ ^[1-9][0-9]{0,3}$ ]] || die "No disk selected."
	jq -ce ".[$((choice - 1))] // empty" <<<"$disks" || die "Invalid disk number."
}

disk_id() {
	local link
	for link in /dev/disk/by-id/*; do
		if [[ $link =~ ^/dev/disk/by-id/[a-zA-Z0-9._:+-]+$ && -L $link && $link -ef $1 ]]; then
			printf '%s\n' "$link"
			return
		fi
	done
	die "No stable /dev/disk/by-id link for $1. Refusing to erase it."
}

check_target() {
	local targets
	targets=$(findmnt -rn -o TARGET)
	if [[ -e /dev/mapper/cryptroot ]] || grep -Eq '^/mnt(/|$)' <<<"$targets"; then
		die "A previous install may be mounted. Inspect /mnt and cryptroot before continuing."
	fi
	[[ -L $device && $device -ef $disk && $(cat "/sys/class/block/${disk##*/}/diskseq") == "$sequence" ]] ||
		die "The selected disk was disconnected."
	eligible_disks | jq -e --argjson selected "$selected" 'index($selected) != null' >/dev/null ||
		die "The selected disk changed or is in use."
}

write_flake() {
	cat >"$1/flake.nix" <<EOF
{
  inputs.dotfiles.url = "$2";
  outputs = { dotfiles, ... }: {
    nixosConfigurations.lg-gram = dotfiles.nixosConfigurations.lg-gram.extendModules {
      modules = [
        dotfiles.nixosModules.lg-gram-disko
        {
          disko.devices.disk.main.device = "$device";
          hardware.facter.reportPath = ./facter.json;
          services.xserver.xkb.variant = "$keyboard_variant";
        }
      ];
    };
  };
}
EOF
}

prepare_system() {
	local config="path:$cfg#nixosConfigurations.lg-gram.config"
	echo "Checking network and preparing the system before erasing anything."
	if ! nm-online -q -t 5; then
		nmtui connect
		nm-online -q -t 15 || die "Connect to the internet and try again."
	fi
	GIT_TERMINAL_PROMPT=0 git clone --quiet --branch main https://github.com/phucisstupid/dotfiles.git "$work/checkout"

	# Install exactly the bundled snapshot. The separate main checkout is for future updates.
	mkdir "$cfg"
	cp -R /etc/dotfiles/. "$cfg/dotfiles"
	nixos-facter -o "$cfg/facter.json"
	chmod 600 "$cfg/facter.json"
	write_flake "$cfg" path:./dotfiles
	# The single confirmation below must cover exactly the selected disk.
	nix eval --json "$config.disko.devices.disk" --apply 'builtins.mapAttrs (_: d: d.device)' |
		jq -e --arg device "$device" '. == {main: $device}' >/dev/null ||
		die "Disko does not target the selected disk exclusively."
	# The live store is in RAM. Check the plan here and build the desktop on the SSD.
	nix build --dry-run --no-link "$config.system.build.toplevel"
	nix build --out-link "$work/partition" "$config.system.build.destroyFormatMount"
}

partition_disk() {
	local answer
	check_target
	lsblk -o NAME,SIZE,MODEL,SERIAL,FSTYPE,MOUNTPOINTS "$disk"
	echo "Stay connected to the internet. The desktop downloads after the disk is erased."
	printf 'This will destroy all data on %s. Check the disk before continuing.\n' "$device"
	IFS= read -rp "Type 'yes' to continue, anything else to abort: " answer || die "Cancelled."
	[[ $answer == yes ]] || die "Cancelled."

	# Recheck identity after the last interactive pause and before Disko writes.
	check_target
	"$work/partition/bin/disko-destroy-format-mount" --yes-wipe-all-disks
}

setup_checkout() {
	local home=/mnt/home/phuclee owner local_flake
	local_flake="$home/.config/lg-gram-nixos"
	owner=$(stat -c '%u:%g' "$home")
	[[ $owner != 0:* ]] || die "Unexpected owner of $home."
	cp -R "$work/checkout" "$home/dotfiles"
	mkdir -p "$local_flake" "$home/.local/bin"
	install -m 600 "$cfg/facter.json" "$local_flake/"
	write_flake "$local_flake" git+file:///home/phuclee/dotfiles
	ln -s /home/phuclee/dotfiles/dotfiles "$home/.local/bin/dotfiles"
	chown -R "$owner" "$home/dotfiles" "$home/.config" "$home/.local"
}

main() {
	[[ $# == 0 ]] || die "Run install-lg-gram without arguments."
	[[ -t 0 && -t 1 ]] || die "Use an interactive terminal."
	[[ -d /sys/firmware/efi ]] || die "Boot the USB in UEFI mode."
	[[ -f /etc/dotfiles/modules/hosts/lg-gram/_disko.nix ]] || die "Run this from the lg-gram live ISO."
	if ((EUID != 0)); then
		exec sudo -- "$0"
	fi
	exec 9>/run/install-lg-gram.lock
	flock -n 9 || die "Another installer is running."

	choose_keyboard
	selected=$(choose_disk)
	disk=$(jq -r .path <<<"$selected")
	device=$(disk_id "$disk")
	sequence=$(cat "/sys/class/block/${disk##*/}/diskseq")
	check_target

	work=$(mktemp -d)
	trap 'rm -rf -- "$work"' EXIT
	cfg="$work/config"
	prepare_system
	partition_disk
	for path in /mnt /mnt/boot /mnt/home /mnt/nix /mnt/var/log; do
		mountpoint -q "$path" || die "Disko did not mount $path."
	done
	mkdir -p /mnt/etc
	cp -R "$cfg" /mnt/etc/nixos

	echo "Installing NixOS. Set the root password when prompted."
	nixos-install --flake path:/mnt/etc/nixos#lg-gram
	echo "Set the desktop password for phuclee."
	nixos-enter --root /mnt -c 'passwd phuclee'
	setup_checkout
	sync
	echo "Installation complete. Power off, remove the USB, then boot and log in as phuclee."
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
	main "$@"
fi
