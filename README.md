## Usage

For `lg-gram` installs and updates, use the [local hardware setup](#lg-gram-local-hardware-setup).

For other hosts, apply this flake from the repo folder using [nh](https://github.com/nix-community/nh) after cloning or moving the repo:

```sh
./dotfiles switch
```

A successful switch updates `~/.local/bin/dotfiles`. Open a new shell to use `dotfiles switch` from any directory.

Pull latest changes, then run `dotfiles switch`:

```sh
dotfiles update
```

Regenerate `flake.nix`:

```sh
dotfiles write-flake
```

Generate `facter.json` for the current host (Linux only):

```sh
dotfiles facter
```

Install Nix with flakes enabled (macOS only):

```sh
dotfiles install-nix
```

## lg-gram local hardware setup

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

Create `flake.nix` in the local directory. Replace `/absolute/path/to/dotfiles` with the value of `dotfiles_checkout` above. If your EFI system partition is mounted somewhere other than `/boot`, uncomment `boot.loader.efi.efiSysMountPoint` and set it to the actual mount path so Limine installs to the right partition.

```nix
{
  inputs.dotfiles.url = "git+file:///absolute/path/to/dotfiles";

  outputs = { dotfiles, ... }: {
    nixosConfigurations.lg-gram = dotfiles.nixosConfigurations.lg-gram.extendModules {
      modules = [
        ./hardware-configuration.nix
        ({ lib, ... }: {
          hardware.facter.reportPath = lib.mkForce ./facter.json;
          # boot.loader.efi.efiSysMountPoint = "/boot/efi";
        })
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

For updates, pull the latest changes in the dotfiles checkout, then refresh the local flake's input:

```sh
local_flake="$HOME/.config/lg-gram-nixos"
nix --extra-experimental-features 'nix-command flakes' flake update dotfiles --flake "path:$local_flake"
```

Rerun the same local build and switch commands. Both hardware files stay in the local flake directory.

## Screenshots

![macos](https://github.com/user-attachments/assets/8399116d-52ee-459c-babe-5082771559be)
