#!/usr/bin/env bash
set -euo pipefail

die() {
	printf 'Installation stopped. %s\n' "$*" >&2
	exit 1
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
		if [[ $link =~ ^/dev/disk/by-id/[a-zA-Z0-9._:+-]+$ && $link -ef $1 ]]; then
			printf '%s\n' "$link"
			return
		fi
	done
	printf '%s\n' "$1"
}

check_target() {
	local targets
	targets=$(findmnt -rn -o TARGET)
	if [[ -e /dev/mapper/cryptroot ]] || grep -Eq '^/mnt(/|$)' <<<"$targets"; then
		die "A previous install may be mounted. Inspect /mnt and cryptroot before continuing."
	fi
	[[ $device -ef $disk && $(cat "/sys/class/block/${disk##*/}/diskseq") == "$sequence" ]] ||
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
        }
      ];
    };
  };
}
EOF
}

prepare_system() {
	local build="path:$cfg#nixosConfigurations.lg-gram.config.system.build"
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
	nix build --out-link "$work/system" "$build.toplevel"
	nix build --out-link "$work/partition" "$build.destroyFormatMount"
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

	selected=$(choose_disk)
	disk=$(jq -r .path <<<"$selected")
	device=$(disk_id "$disk")
	sequence=$(cat "/sys/class/block/${disk##*/}/diskseq")
	check_target

	work=$(mktemp -d)
	trap 'rm -rf -- "$work"' EXIT
	cfg="$work/config"
	prepare_system
	check_target

	lsblk -o NAME,SIZE,MODEL,SERIAL,FSTYPE,MOUNTPOINTS "$disk"
	echo "Target: $device. Check the disk, then confirm the wipe and choose your LUKS passphrase."
	# Disko prompts for explicit confirmation and handles the passphrase itself.
	"$work/partition/bin/disko-destroy-format-mount"
	for path in /mnt /mnt/boot /mnt/home /mnt/nix /mnt/var/log; do
		mountpoint -q "$path" || die "Disko did not mount $path."
	done
	mkdir -p /mnt/etc
	cp -R "$cfg" /mnt/etc/nixos

	echo "Installing NixOS. Set the root password when prompted."
	nixos-install --system "$(readlink -f "$work/system")"
	echo "Set the desktop password for phuclee."
	nixos-enter --root /mnt -c 'passwd phuclee'
	setup_checkout
	sync
	echo "Installation complete. Power off, remove the USB, then boot and log in as phuclee."
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
	main "$@"
fi
