# lg-gram local hardware setup

Run these commands on the laptop from a running NixOS installation. NixOS Facter detects hardware and drivers. NixOS also needs the mount declarations for `/` and the boot partition from the laptop's hardware configuration.

From the dotfiles checkout, generate both files in a separate local directory:

```sh
dotfiles_checkout=$(pwd -P)
local_flake="$HOME/.config/lg-gram-nixos"
mkdir -p "$local_flake"
sudo nix --extra-experimental-features 'nix-command flakes' run nixpkgs#nixos-facter -- -o "$local_flake/facter.json"
sudo nixos-generate-config --show-hardware-config > "$local_flake/hardware-configuration.nix"
```

Check that `hardware-configuration.nix` describes the laptop's intended mounts. If your installation keeps its mount settings in another module, copy the relevant declarations into the local hardware module.

Create `flake.nix` in the local directory. Replace `/absolute/path/to/dotfiles` with the value of `dotfiles_checkout` above. Direct NixOS builds without a staged `facter.json` fail fast via an assertion while keeping `nix flake show` working; this local flake supplies both hardware files cleanly. If your EFI system partition is mounted somewhere other than `/boot`, uncomment `boot.loader.efi.efiSysMountPoint` and set it to the actual mount path so Limine installs to the right partition.

```nix
{
  inputs.dotfiles.url = "git+file:///absolute/path/to/dotfiles";

  outputs = { dotfiles, ... }: {
    nixosConfigurations.lg-gram = dotfiles.nixosConfigurations.lg-gram.extendModules {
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

Build the local configuration, then switch when the build succeeds. These commands run `nh` through Nix so they also work before `nh` is installed on the laptop:

```sh
nix --extra-experimental-features 'nix-command flakes' run nixpkgs#nh -- os build "path:$local_flake" -H lg-gram
nix --extra-experimental-features 'nix-command flakes' run nixpkgs#nh -- os switch "path:$local_flake" -H lg-gram
```

## Updates

For updates, pull the latest changes in the dotfiles checkout, then refresh the local flake's input:

```sh
local_flake="$HOME/.config/lg-gram-nixos"
nix --extra-experimental-features 'nix-command flakes' flake update dotfiles --flake "path:$local_flake"
```

Rerun the same local build and switch commands. Both hardware files stay in the local flake directory.

## Fresh install with Disko

For a clean install, `modules/hosts/lg-gram/_disko.nix` defines a GPT disk layout for Limine with a 1 GiB EFI system partition mounted at `/boot` and a LUKS2-encrypted Btrfs container (`cryptroot`) containing `@` (`/`), `@home` (`/home`), `@nix` (`/nix`), and `@log` (`/var/log`) subvolumes with `compress=zstd,noatime`.

From a NixOS live ISO, confirm the target block device with `lsblk` (default is `/dev/nvme0n1`) and partition, format, and mount the disk (this erases the target disk). Pass `--argstr device` if your target disk is not `/dev/nvme0n1`:

```sh
sudo nix --extra-experimental-features 'nix-command flakes' run github:nix-community/disko -- \
  --mode destroy,format,mount ./modules/hosts/lg-gram/_disko.nix \
  --argstr device /dev/disk/by-id/...
```

Generate only the hardware report in `/mnt/etc/nixos` (Disko supplies the filesystem declarations, and keeping the install flake out of `/mnt/home/phuclee/.config` avoids leaving a root-owned `.config` directory on first boot):

```sh
local_flake="/mnt/etc/nixos"
sudo mkdir -p "$local_flake"
sudo nix --extra-experimental-features 'nix-command flakes' run nixpkgs#nixos-facter -- -o "$local_flake/facter.json"
```

Create `$local_flake/flake.nix` importing `dotfiles.nixosModules.lg-gram-disko` instead of `hardware-configuration.nix` (set `disko.devices.disk.main.device` to the same `/dev/disk/by-id/...` path if you overrode `device` above):

```nix
{
  # Use github:phucisstupid/dotfiles or your live-ISO checkout path during
  # install, then point this at your post-install checkout (for example
  # git+file:///home/phuclee/dotfiles) after first boot.
  inputs.dotfiles.url = "github:phucisstupid/dotfiles";

  outputs = { dotfiles, ... }: {
    nixosConfigurations.lg-gram = dotfiles.nixosConfigurations.lg-gram.extendModules {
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
```

After booting into the installed system, clone this repository to a permanent location (such as `~/dotfiles`) and point `inputs.dotfiles.url` in `/etc/nixos/flake.nix` at that checkout (or copy `/etc/nixos/{flake.nix,flake.lock,facter.json}` into `$HOME/.config/lg-gram-nixos` as `phuclee` to match the Updates workflow above).

## Fingerprint authentication

`services.fprintd` is enabled on `lg-gram` with `enablePam = false` so PAM fingerprint prompts are opt-in per service rather than global. `sudo` and `polkit-1` opt in via `security.pam.services.{sudo,polkit-1}.fprintAuth = true` with password fallback when no fingerprints are enrolled or verification times out, while `hyprlock` stays off so `pam_fprintd` does not block password unlock (use Hyprlock's native `auth.fingerprint.enabled` setting if you want fingerprint unlock there). After booting into the system, enroll a finger with:

```sh
fprintd-enroll
```
