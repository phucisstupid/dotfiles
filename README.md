# Dotfiles

One Nix flake configures the `MacBook-Air` (Apple Silicon macOS) and `lg-gram` (x86_64 NixOS).

## Where to make changes

| Change | Location |
| --- | --- |
| Register a machine or edit its system settings | [`modules/hosts/`](modules/hosts/) |
| Change a user’s login shell, default editor, window manager, appearance, or desktop apps | [`modules/users/`](modules/users/) |
| Change the shared multiplexer or CLI selection | [`modules/presets/tui.nix`](modules/presets/tui.nix) |
| Configure a browser, editor, app, shell, or CLI | [`modules/aspects/`](modules/aspects/) |
| Change flake wiring, shared defaults, or formatting | [`modules/core/`](modules/core/) |

Each host directory has a `host.nix` entry point. The [`MacBook-Air`](modules/hosts/MacBook-Air/) entry point imports its Homebrew and macOS preferences separately. Both users include the shared TUI preset and select `shell.default.fish` and `editor.default.lazyvim` in their profiles. The default editor sets `EDITOR` and `VISUAL`. Configure individual CLI programs in [`modules/aspects/cli/`](modules/aspects/cli/).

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

Follow the [lg-gram setup guide](docs/lg-gram.md) for an existing NixOS system or a fresh Disko installation. Keep the hardware report and mount declarations in a local flake outside this repository.

### Adding a new host

- Put your user configuration in `modules/users/<username>.nix` and name the user aspect to match your account. See [`wow.nix`](modules/users/wow.nix) and [`phuclee.nix`](modules/users/phuclee.nix) for examples.
- Copy the entire [`MacBook-Air`](modules/hosts/MacBook-Air/) or [`lg-gram`](modules/hosts/lg-gram/) directory to `modules/hosts/<hostname>/`. Update the host name, account, `fullName`, and `email`. Keep `_homebrew.nix` and `_system-defaults.nix` on macOS. On Linux, rename or remove `flake.nixosModules.lg-gram-disko` so the two hosts have distinct outputs.

Stage the new modules so the Git-backed flake can see them. Keep `facter.json` out of Git.

```sh
user=$(id -un)
host=$(hostname -s)
git add "modules/users/$user.nix" "modules/hosts/$host/"
```

On Linux, follow the [hardware setup guide](docs/lg-gram.md) for the new host. The launcher creates the local directory when you generate its report.

```sh
./dotfiles facter -H "$host"
```

Apply the configuration for the new host.

```sh
./dotfiles switch -H "$host"
```

## Usage

On Linux, `build`, `switch`, `update`, and `facter` use `$XDG_CONFIG_HOME/<host>-nixos` (usually `~/.config/<host>-nixos`). Set `DOTFILES_LOCAL_FLAKE` to override this directory.

Build the configuration without activating it and inspect the package diff. Pass `-H <hostname>` (or `--host=<hostname>`) if the short hostname differs from the flake output name, and `-- <args>` to forward extra flags to `nh`.

```sh
dotfiles build
```

Apply the configuration for the current host.

```sh
dotfiles switch
```

From a clean `main` checkout, fast-forward the branch and apply it. Linux also refreshes the local flake’s `dotfiles` input.

```sh
dotfiles update
```

Run the launcher tests, formatting checks, and host evaluation with import from derivation disabled on `aarch64-darwin` or `x86_64-linux`.

```sh
dotfiles check
```

Format and lint repository files (`nixfmt`, `deadnix`, `statix`, `shfmt`, `shellcheck`, `actionlint`).

```sh
dotfiles fmt
```

Clean old generations and store paths (defaults to `--keep 5 --keep-since 7d --keep-one`). On macOS, this also runs `mo clean` followed by `mo optimize` after Nix cleanup succeeds. Preview all three steps with `dotfiles clean --dry` before deleting files.

```sh
dotfiles clean
```

Regenerate `flake.nix` after editing `flake-file.inputs` in the module that owns the input.

```sh
dotfiles write-flake
```

On Linux, generate or refresh `facter.json` inside the local NixOS flake directory without staging it in Git.

```sh
dotfiles facter
```

## Screenshots

![macos](https://github.com/user-attachments/assets/8399116d-52ee-459c-babe-5082771559be)
