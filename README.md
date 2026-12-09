# Dotfiles

One Nix flake configures the `MacBook-Air` (Apple Silicon macOS) and `lg-gram` (x86_64 NixOS).

## Where to make changes

| Change | Location |
| --- | --- |
| Register a machine or edit its system settings | [`modules/hosts/`](modules/hosts/) |
| Choose a user’s desktop preset or add a user-specific aspect | [`modules/users/`](modules/users/) |
| Change the shared desktop or command-line selection | [`modules/presets/`](modules/presets/) |
| Configure a browser, editor, app, shell, or CLI | [`modules/aspects/`](modules/aspects/) |
| Change flake wiring, shared defaults, or formatting | [`modules/core/`](modules/core/) |

Each host directory has a `host.nix` entry point. The [`MacBook-Air`](modules/hosts/MacBook-Air/) entry point imports its Homebrew and macOS preferences separately. Desktop presets select reusable Den aspects, and each user selects a window manager in their own module. Add or remove a shared CLI in [`command-line.nix`](modules/presets/command-line.nix) and configure it in [`modules/aspects/cli/`](modules/aspects/cli/).

## Installation

For the existing `lg-gram` host, follow the [local hardware setup](docs/lg-gram.md).

Clone the repository.

```sh
git clone https://github.com/phucisstupid/dotfiles.git
cd dotfiles
```

On macOS, install Nix if needed.

```sh
./dotfiles install-nix
```

After installing Nix, open a new terminal and return to the checkout.

On Linux, start from an existing NixOS installation.

Create your user and host configurations.

- Put your user configuration in `modules/users/<username>.nix` and set the user aspect name to match your account. See [`wow.nix`](modules/users/wow.nix) and [`phuclee.nix`](modules/users/phuclee.nix) for examples.
- Put your host configuration in `modules/hosts/<hostname>/host.nix`. Update the host and user names throughout the copied modules. Use [`MacBook-Air`](modules/hosts/MacBook-Air/) as the macOS example or [`lg-gram`](modules/hosts/lg-gram/) as the Linux example. Keep `(facter ./facter.json)` in the Linux host module.

Stage the new modules so the Git-backed flake can see them. If your configuration uses different names, set `user` and `host` to match.

```sh
user=$(id -un)
host=$(hostname -s)
git add "modules/users/$user.nix" "modules/hosts/$host/"
```

On Linux, generate and stage the hardware report.

```sh
./dotfiles facter -H "$host"
```

Apply the flake for the new host.

```sh
./dotfiles switch -H "$host"
```

## Usage

For the existing `lg-gram` host, use the [local flake to apply changes and update](docs/lg-gram.md#updates).

Apply the configuration for the current host. Pass `-H <hostname>` if the short hostname differs from the flake output name.

```sh
dotfiles switch
```

Pull the latest changes from GitHub and apply the configuration.

```sh
dotfiles update
```

Regenerate `flake.nix` after editing `flake-file.inputs` in the module that owns the input.

```sh
dotfiles write-flake
```

On Linux, generate `facter.json` for the current host.

```sh
dotfiles facter
```

## Screenshots

![macos](https://github.com/user-attachments/assets/8399116d-52ee-459c-babe-5082771559be)
