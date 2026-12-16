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

After booting into the installed system, clone this repository to a permanent location (such as `~/dotfiles`) and copy the install flake into a user-owned directory so unprivileged `dotfiles update` and `dotfiles facter` can write `flake.lock` and `facter.json` (do not point `DOTFILES_LOCAL_FLAKE` at a root-owned `/etc/nixos`):

```sh
mkdir -p "$HOME/.config/lg-gram-nixos"
sudo cp /etc/nixos/flake.nix /etc/nixos/flake.lock /etc/nixos/facter.json "$HOME/.config/lg-gram-nixos/"
sudo chown -R "$USER:users" "$HOME/.config/lg-gram-nixos"
```

Then update `inputs.dotfiles.url` in `$HOME/.config/lg-gram-nixos/flake.nix` to point at your checkout (for example `git+file:///home/phuclee/dotfiles`). If you prefer keeping the local flake at a custom path (such as `/etc/nixos`), ensure the directory and its files are writable by your user before setting `DOTFILES_LOCAL_FLAKE`.

## DNS-over-TLS and captive portals

`lg-gram` includes `dns.cloudflare`, which enforces strict Cloudflare DNS-over-TLS (`DNSOverTLS = "true"`, `Domains = [ "~." ]`, `FallbackDNS = [ ]`) and keeps NetworkManager out of DNS management (`networking.networkmanager.dns = "none"` and `systemd-resolved = false`) so DHCP-assigned DNS servers cannot leak plaintext queries.

The trade-off is that captive-portal Wi-Fi networks, networks blocking outbound TCP port 853, or corporate/VPN split-DNS configurations pushed by NetworkManager will not resolve until temporarily relaxed:

- **Temporary runtime workaround** (for a captive portal or blocked port 853 on interface `wlan0`, reset automatically on reconnect or reboot):

```sh
# Inspect the DHCP-assigned DNS server on the Wi-Fi connection:
nmcli -g IP4.DNS device show wlan0

# Temporarily allow plaintext/opportunistic DNS on wlan0 to complete portal sign-in:
sudo resolvectl dns wlan0 <gateway-or-dhcp-dns-ip>
sudo resolvectl dnsovertls wlan0 no
sudo resolvectl domain wlan0 '~.'

# Restore strict DoT once signed in (or toggle Wi-Fi):
sudo resolvectl revert wlan0
```

- **Declarative host opt-out** (for networks requiring VPN/corporate split DNS or opportunistic DoT): switch `dns.cloudflare` to `dns.cloudflare.opportunistic` (or `dns.google.opportunistic`) in `modules/hosts/lg-gram/host.nix` to opt out cleanly without override priority boilerplate. If you keep strict `dns.cloudflare` and want to override `networking.networkmanager.dns` directly on a host, use `lib.mkOverride 80` (or `lib.mkForce`) because strict DNS sets priority 90 to beat nixpkgs `resolved.nix`'s priority-100 default (`services.resolved.settings.Resolve.*` and `systemd-resolved` use `lib.mkDefault` and can be overridden directly).

## Fingerprint authentication

`services.fprintd` is enabled on `lg-gram` with `enablePam = false` so PAM fingerprint prompts are opt-in per service rather than global. `sudo` and `polkit-1` opt in via `security.pam.services.{sudo,polkit-1}.fprintAuth = true` with password fallback when no fingerprints are enrolled or verification times out, while `hyprlock` stays off so `pam_fprintd` does not block password unlock (use Hyprlock's native `auth.fingerprint.enabled` setting if you want fingerprint unlock there). After booting into the system, enroll a finger with:

```sh
fprintd-enroll
```
