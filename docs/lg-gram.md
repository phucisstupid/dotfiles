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
