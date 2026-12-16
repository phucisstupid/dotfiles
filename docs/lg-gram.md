# lg-gram local hardware setup

Run these commands on the laptop from a running NixOS installation. NixOS Facter detects hardware and drivers, and NixOS also needs the mount declarations for `/` and the boot partition from the laptop's hardware configuration.

Linux deployments keep machine-specific hardware files in an out-of-repo local flake instead of committing them to this repository (`modules/hosts/*/facter.json` is gitignored). The `dotfiles` launcher targets `${DOTFILES_LOCAL_FLAKE:-${XDG_CONFIG_HOME:-$HOME/.config}/<host>-nixos}` by default (`$HOME/.config/lg-gram-nixos` for `lg-gram`).

From the dotfiles checkout, generate both hardware files in the local flake directory:

```sh
dotfiles_checkout=$(pwd -P)
local_flake="${DOTFILES_LOCAL_FLAKE:-${XDG_CONFIG_HOME:-$HOME/.config}/lg-gram-nixos}"
./dotfiles facter -H lg-gram
sudo nixos-generate-config --show-hardware-config > "$local_flake/hardware-configuration.nix"
```

Check that `hardware-configuration.nix` describes the laptop's intended mounts. If your installation keeps its mount settings in another module, copy the relevant declarations into the local hardware module.

Create `flake.nix` in the local directory. Replace `/absolute/path/to/dotfiles` with the value of `dotfiles_checkout` above. Direct NixOS builds without `hardware.facter.reportPath` and root `fileSystems."/"` fail fast while keeping `nix flake show` working; this local flake supplies both hardware files cleanly. If your EFI system partition is mounted somewhere other than `/boot`, uncomment `boot.loader.efi.efiSysMountPoint` and set it to the actual mount path so Limine installs to the right partition.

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

Build the configuration, then switch when the build succeeds. The launcher automatically targets `path:$local_flake` with `--override-input dotfiles .` and runs `nh` via `--inputs-from .` if `nh` is not yet installed:

```sh
./dotfiles build -H lg-gram
./dotfiles switch -H lg-gram
```

Set `DOTFILES_LOCAL_FLAKE=/path/to/flake` if you store the local flake somewhere other than `${XDG_CONFIG_HOME:-$HOME/.config}/lg-gram-nixos`.

## Updates

From a clean `main` checkout, run:

```sh
dotfiles update -H lg-gram
```

This verifies the repository is clean on `main`, fast-forwards `main`, refreshes the local flake's `dotfiles` input (`nix flake update dotfiles --flake "path:$local_flake"`), and switches while keeping both hardware files in the local flake directory.

To refresh the hardware report after hardware or firmware changes, run `dotfiles facter -H lg-gram`.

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
sudo nix --extra-experimental-features 'nix-command flakes' run --inputs-from . nixpkgs#nixos-facter -- -o "$local_flake/facter.json"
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

After booting into the installed system, clone this repository to a permanent location (such as `~/dotfiles`) and point `inputs.dotfiles.url` in `/etc/nixos/flake.nix` at that checkout. Either copy `/etc/nixos/{flake.nix,flake.lock,facter.json}` into `$HOME/.config/lg-gram-nixos` as `phuclee` (the default `dotfiles` path), or set `DOTFILES_LOCAL_FLAKE=/etc/nixos` when running `dotfiles`.

## Fingerprint authentication

`services.fprintd` is enabled on `lg-gram` with `enablePam = false` so PAM fingerprint prompts are opt-in per service rather than global. `sudo` and `polkit-1` opt in via `security.pam.services.{sudo,polkit-1}.fprintAuth = true` with password fallback when no fingerprints are enrolled or verification times out, while `hyprlock` stays off so `pam_fprintd` does not block password unlock (use Hyprlock's native `auth.fingerprint.enabled` setting if you want fingerprint unlock there). After booting into the system, enroll a finger with:

```sh
fprintd-enroll
```
