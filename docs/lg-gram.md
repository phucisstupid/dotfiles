# lg-gram setup

## Live ISO

### Download and flash the ISO

Download [lg-gram.iso](https://github.com/phucisstupid/dotfiles/releases/latest/download/lg-gram.iso)
and [SHA256SUMS](https://github.com/phucisstupid/dotfiles/releases/latest/download/SHA256SUMS)
from the [latest release](https://github.com/phucisstupid/dotfiles/releases/latest).
The ISO boots into a text installer with networking and a recovery shell.
The installed system includes Hyprland and your desktop apps.

On macOS or Linux, run this in an empty directory to download and verify the
image.

```sh
base=https://github.com/phucisstupid/dotfiles/releases/latest/download
curl -fL --fail-early -O "$base/lg-gram.iso" -O "$base/SHA256SUMS" &&
  shasum -a 256 -c SHA256SUMS
```

On Linux you can also use `sha256sum -c SHA256SUMS`. On Windows, run
`Get-FileHash .\lg-gram.iso -Algorithm SHA256` in PowerShell and compare the
result with `SHA256SUMS`.

Use [Etcher](https://etcher.balena.io/) to write the verified image to a spare
USB drive. **Flashing erases the selected USB drive.** Check the drive name and
capacity before writing.

### Boot the USB

Boot the USB in UEFI mode to start the installer on the first console. Press
Enter for **US QWERTY**, type `2` for Colemak-DH or `3` for Dvorak. The layout
applies immediately, including for Wi-Fi and password prompts. The installer
saves it in both generated flakes for disk unlock, login and Hyprland.

For a recovery shell, enter `0` at the keyboard menu or leave the disk number
blank and press Enter. Legacy BIOS boots go directly to the shell. The live
user is `nixos` with passwordless sudo. SSH is disabled.

The [Build lg-gram ISO workflow](../.github/workflows/iso.yml) runs on pushes
to `iso/lg-gram` or manually from GitHub Actions. Successful builds from
`iso/lg-gram` or `main` under 2 GB publish a single ISO and checksum as a
GitHub release.

### Guided installation

**Back up the target disk first. This is a whole-disk installation and erases
all partitions on the selected drive.** The original `lg-gram-2026-12-29`
release only supports the [manual installation](#fresh-install-with-disko).

1. At the disk menu, choose the internal drive by number. USB, read-only and
   mounted disks are excluded. The installer stops if the drive has no stable
   `/dev/disk/by-id` link.
2. Internet access is required. If no connection is active, select your Wi-Fi
   network, enter its password and exit the connection menu.
3. The installer detects hardware with Facter, checks the bundled configuration
   and prepares Disko before modifying any disk. Check the model, size and
   serial at the erase prompt. Type `yes` only if you want to erase this drive.
   The installer rechecks the disk identity after confirmation and stops if it
   changed.
4. Enter a LUKS disk passphrase. **Stay online after the erase.** NixOS
   downloads and builds the full desktop on the target drive.
5. Set the root password and a password for `phuclee` when prompted. Wait for
   **Installation complete**, press Enter to power off, remove the USB and
   boot from the internal drive.

**Ctrl+Alt+F1** returns to the installer and **Ctrl+Alt+F2** opens a separate
console. If you cancelled before erasing the disk, run `install-lg-gram` from
the recovery shell to try again. Run `nmtui` to set up Wi-Fi manually.

Unlock the disk with the LUKS passphrase, then sign in as `phuclee`. The
installed system uses the ISO snapshot stored under `/etc/nixos`. The installer
also prepares a separate checkout of `main` in `~/dotfiles`, the local flake in
`~/.config/lg-gram-nixos` and the `dotfiles` command. Review changes with
`dotfiles build` before switching to the checkout. Keep the hardware report out
of Git.

If an installation fails after partitioning, leave the mounts in place. Do not
run the erase step again. If `/mnt/etc/nixos/flake.nix` is present and all five
filesystems are mounted, you can retry with
`sudo nixos-install --flake path:/mnt/etc/nixos#lg-gram`, then set the user
password and follow the manual post-install steps below.

## Existing NixOS installation

Run these commands on the laptop from a running NixOS installation. NixOS Facter
detects hardware and drivers. NixOS also needs the mount declarations for `/`
and the boot partition from the laptop's hardware configuration.

Keep both files outside the repository in a local flake. Set
`DOTFILES_LOCAL_FLAKE` to use a custom directory.

From the dotfiles checkout, generate the report and hardware configuration.

```sh
dotfiles_checkout=$(pwd -P)
local_flake="${DOTFILES_LOCAL_FLAKE:-${XDG_CONFIG_HOME:-$HOME/.config}/lg-gram-nixos}"
./dotfiles facter -H lg-gram
sudo nixos-generate-config --show-hardware-config > "$local_flake/hardware-configuration.nix"
```

Check that `hardware-configuration.nix` describes the laptop's intended mounts.
If your installation keeps its mount settings in another module, copy the
relevant declarations into the local hardware module.

Create `$local_flake/flake.nix` and replace `/absolute/path/to/dotfiles` with
the value of `dotfiles_checkout`. If the EFI partition is mounted outside
`/boot`, uncomment `boot.loader.efi.efiSysMountPoint` and set it to the actual
mount path.

```nix
{
  inputs.dotfiles.url = "git+file:///absolute/path/to/dotfiles";

  outputs = { dotfiles, ... }: {
    nixosConfigurations.lg-gram =
      dotfiles.nixosConfigurations.lg-gram.extendModules {
        modules = [
          ./hardware-configuration.nix
          {
            hardware.facter.reportPath = ./facter.json;
            # boot.loader.efi.efiSysMountPoint = "/boot/efi";
          }
        ];
      };
  };
}
```

Build the configuration, then switch when the build succeeds. Both commands use
this checkout for the `dotfiles` input. The launcher can run `nh` through Nix if
needed.

```sh
./dotfiles build -H lg-gram
./dotfiles switch -H lg-gram
```

## Updates

From a clean `main` checkout, run the update command.

```sh
dotfiles update -H lg-gram
```

The launcher fast-forwards `main`, refreshes the local flake’s `dotfiles` input,
and switches to the new configuration.

To refresh the hardware report after hardware or firmware changes, run
`dotfiles facter -H lg-gram`.

## Fresh install with Disko

For a clean install, `modules/hosts/lg-gram/_disko.nix` defines a GPT disk
layout for Limine with a 1 GiB EFI system partition mounted at `/boot` and a
LUKS2-encrypted Btrfs container (`cryptroot`) containing `@` (`/`), `@home`
(`/home`), `@nix` (`/nix`), and `@log` (`/var/log`) subvolumes with
`compress=zstd,noatime`.

From a NixOS live ISO, confirm the target block device with `lsblk` (default is
`/dev/nvme0n1`) and partition, format, and mount the disk (this erases the
target disk). Pass `--argstr device` if your target disk is not `/dev/nvme0n1`:

```sh
sudo nix --extra-experimental-features 'nix-command flakes' run \
  github:nix-community/disko -- \
  --mode destroy,format,mount ./modules/hosts/lg-gram/_disko.nix \
  --argstr device /dev/disk/by-id/...
```

Generate only the hardware report in `/mnt/etc/nixos` (Disko supplies the
filesystem declarations, and keeping the install flake out of
`/mnt/home/phuclee/.config` avoids leaving a root-owned `.config` directory on
first boot):

```sh
local_flake="/mnt/etc/nixos"
sudo mkdir -p "$local_flake"
sudo nix --extra-experimental-features 'nix-command flakes' run \
  --inputs-from . nixpkgs#nixos-facter -- -o "$local_flake/facter.json"
```

Create `$local_flake/flake.nix` importing `dotfiles.nixosModules.lg-gram-disko`
instead of `hardware-configuration.nix` (set `disko.devices.disk.main.device` to
the same `/dev/disk/by-id/...` path if you overrode `device` above):

```nix
{
  # Use github:phucisstupid/dotfiles or your live-ISO checkout path during
  # install, then point this at your post-install checkout (for example
  # git+file:///home/phuclee/dotfiles) after first boot.
  inputs.dotfiles.url = "github:phucisstupid/dotfiles";

  outputs = { dotfiles, ... }: {
    nixosConfigurations.lg-gram =
      dotfiles.nixosConfigurations.lg-gram.extendModules {
        modules = [
          dotfiles.nixosModules.lg-gram-disko
          {
            # disko.devices.disk.main.device = "/dev/disk/by-id/...";
            hardware.facter.reportPath = ./facter.json;
          }
        ];
      };
  };
}
```

Then install NixOS to `/mnt`:

```sh
sudo nixos-install --flake "path:$local_flake#lg-gram"
sudo nixos-enter --root /mnt -c 'passwd phuclee'
```

After the first boot, clone this repository to a permanent location such as
`~/dotfiles`. Copy the hardware flake to a directory you own so the launcher can
update it.

```sh
local_flake="${DOTFILES_LOCAL_FLAKE:-${XDG_CONFIG_HOME:-$HOME/.config}/lg-gram-nixos}"
mkdir -p "$local_flake"
sudo install -m 600 -o "$(id -un)" -g "$(id -gn)" \
  /etc/nixos/flake.nix /etc/nixos/facter.json "$local_flake/"
```

Set `inputs.dotfiles.url` in `$local_flake/flake.nix` to your checkout (for
example `git+file:///home/phuclee/dotfiles`). Run `./dotfiles build -H lg-gram`
in that checkout to verify the local setup.

## Fingerprint authentication

`services.fprintd` is enabled on `lg-gram` with `enablePam = false` so PAM
fingerprint prompts are opt-in per service rather than global. `sudo` and
`polkit-1` opt in via `security.pam.services.{sudo,polkit-1}.fprintAuth = true`
with password fallback when no fingerprints are enrolled or verification times
out, while `hyprlock` stays off so `pam_fprintd` does not block password unlock
(use Hyprlock's native `auth.fingerprint.enabled` setting if you want
fingerprint unlock there). After booting into the system, enroll a finger with:

```sh
fprintd-enroll
```
