# Dotfiles

One Nix flake configures the `MacBook-Air` (Apple Silicon macOS) and `lg-gram` (x86_64 NixOS).

## Where to make changes

| Change | Location |
| --- | --- |
| Register a machine or edit its system settings | [`modules/hosts/`](modules/hosts/) |
| Change a user’s login shell, default editor, or host-specific desktop aspects | [`modules/users/`](modules/users/) |
| Change the shared multiplexer, CLI, or cross-platform desktop presets | [`modules/presets/`](modules/presets/) |
| Configure a browser, editor, app, shell, or CLI | [`modules/aspects/`](modules/aspects/) |
| Change flake wiring, shared defaults, or formatting | [`modules/core/`](modules/core/) |

Each host directory has a `host.nix` entry point. The [`MacBook-Air`](modules/hosts/MacBook-Air/) entry point imports its Homebrew and macOS preferences separately. Both users include the shared [`tui`](modules/presets/tui.nix) and [`desktop`](modules/presets/desktop.nix) presets, and select `shell.default.fish` and `editor.default.lazyvim` in their profiles. The default editor sets `EDITOR` and `VISUAL`. Configure individual CLI programs in [`modules/aspects/cli/`](modules/aspects/cli/).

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
- Copy the entire example directory to `modules/hosts/<hostname>/`, using [`MacBook-Air`](modules/hosts/MacBook-Air/) for macOS or [`lg-gram`](modules/hosts/lg-gram/) for Linux. Update the host and user names throughout the copied files. The macOS `host.nix` imports `./_homebrew.nix` and `./_system-defaults.nix`, so both files are required. Keep `(facter ./facter.json)` in the Linux host module.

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

Build the configuration without activating it and inspect the package diff. Pass `-H <hostname>` (or `--host=<hostname>`) if the short hostname differs from the flake output name, and `-- <args>` to forward extra flags to `nh`.

```sh
dotfiles build
```

Apply the configuration for the current host.

```sh
dotfiles switch
```

Fast-forward `main` from GitHub and apply the configuration.

```sh
dotfiles update
```

Run launcher tests, formatting/linting checks, and flake validation.

```sh
dotfiles check
```

Format and lint repository files (`nixfmt`, `deadnix`, `statix`, `shfmt`, `shellcheck`, `actionlint`).

```sh
dotfiles fmt
```

Clean old generations and store paths (defaults to `--keep 5 --keep-since 7d --keep-one`).

```sh
dotfiles gc
```

Regenerate `flake.nix` and `flake.lock` after enabling or disabling aspects or editing `flake-file.inputs`.

```sh
dotfiles write-flake
```

On Linux, generate `facter.json` for the current host.

```sh
dotfiles facter
```

## Screenshots

![macos](https://github.com/user-attachments/assets/8399116d-52ee-459c-babe-5082771559be)
