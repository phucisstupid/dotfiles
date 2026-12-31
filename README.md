# Dotfiles

One Nix flake configures the `MacBook-Air` (Apple Silicon macOS) and `lg-gram` (x86_64 NixOS).

## Where to make changes

| Change | Location |
| --- | --- |
| Machines and system settings | [`modules/hosts/`](modules/hosts/) |
| A user's shell, editor, window manager, or desktop apps | [`modules/users/`](modules/users/) |
| Shared desktop apps, fonts, and theme | [`modules/presets/desktop.nix`](modules/presets/desktop.nix) |
| Shared multiplexer and CLI tools | [`modules/presets/tui.nix`](modules/presets/tui.nix) |
| Individual program settings | [`modules/aspects/`](modules/aspects/) |
| Flake setup, shared defaults, and formatting | [`modules/core/`](modules/core/) |

The [architecture guide](docs/architecture.md) explains how these files fit together and [how to add a host](docs/architecture.md#adding-a-host).

## Installation

Clone the repository.

```sh
git clone https://github.com/phucisstupid/dotfiles.git
cd dotfiles
```

### macOS

If needed, install Determinate Nix. The launcher verifies the package signature, Apple notarization, and Determinate Systems team ID before running the installer.

```sh
./dotfiles install-nix
```

For the existing `MacBook-Air` setup, open a new terminal, return to the checkout, and apply the configuration.

```sh
./dotfiles switch
```

### Linux (NixOS)

For a fresh install, [download the LG Gram ISO](https://github.com/phucisstupid/dotfiles/releases/latest/download/lg-gram.iso) and follow the [setup guide](docs/lg-gram.md). The minimal USB installer sets up the full Hyprland desktop. For an [existing NixOS system](docs/lg-gram.md#existing-nixos-installation), keep the hardware report and mount declarations in a local flake outside this repository.

## Usage

Run `./dotfiles` from the repo, or use `dotfiles` once it’s on your `PATH`.

| Command | What it does |
| --- | --- |
| `dotfiles build` | Show the package diff without activating the new configuration. |
| `dotfiles switch` | Build and apply the configuration for this host. |
| `dotfiles update` | Fast-forward a clean `main` checkout and switch. On Linux, also refresh the local flake’s `dotfiles` input. |
| `dotfiles check` | Run the script tests and formatting checks, then evaluate the host for the current platform with import from derivation disabled. |
| `dotfiles fmt` | Format and lint Nix, shell scripts and GitHub workflows. |
| `dotfiles clean --dry` | Preview cleanup before running `dotfiles clean`. |
| `dotfiles facter` | Generate or refresh the Linux hardware report in the local flake. Keep it out of Git. |

Use `-H <hostname>` to select a different host for `build`, `switch`, `update` or `facter`. On Linux, these commands use `$XDG_CONFIG_HOME/<host>-nixos` (usually `~/.config/<host>-nixos`). Set `DOTFILES_LOCAL_FLAKE` to override that path.

For `build`, `switch`, `update` and `clean`, use `-- <args>` to pass extra flags to `nh`. The `fmt` command passes its arguments to `nix fmt`.

Cleanup uses `--keep 5 --keep-since 7d --keep-one` for Nix generations. On macOS, it also runs `mo clean` and `mo optimize` after Nix cleanup succeeds.
