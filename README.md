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

Install Determinate Nix if needed (matches `nix.enable = false` in [`MacBook-Air/host.nix`](modules/hosts/MacBook-Air/host.nix)). You can run the launcher command below or use the signed macOS `.pkg` from [Determinate Systems](https://docs.determinate.systems/).

```sh
./dotfiles install-nix
```

After installing Nix, open a new terminal, return to the checkout, and apply the configuration:

```sh
./dotfiles switch
```

### Linux (NixOS)

Start from an existing NixOS installation (or a live ISO for a fresh Disko install). Linux hosts deploy through an out-of-repo local hardware flake so machine-specific `facter.json` and filesystem mounts never enter this repository (`modules/hosts/*/facter.json` is gitignored).

For `lg-gram`, follow [docs/lg-gram.md](docs/lg-gram.md) to create the local hardware flake at `~/.config/lg-gram-nixos` (or set `DOTFILES_LOCAL_FLAKE`), then run `./dotfiles switch`.

### Adding a new host

- Put your user configuration in `modules/users/<username>.nix` and set the user aspect name to match your account. See [`wow.nix`](modules/users/wow.nix) and [`phuclee.nix`](modules/users/phuclee.nix) for examples.
- Copy the example host directory to `modules/hosts/<hostname>/`, using [`MacBook-Air`](modules/hosts/MacBook-Air/) for macOS or [`lg-gram`](modules/hosts/lg-gram/) for Linux. Update the host and user names throughout the copied files. The macOS `host.nix` imports `./_homebrew.nix` and `./_system-defaults.nix`, so both files are required. On Linux, rename or remove `flake.nixosModules.lg-gram-disko` if you copied `lg-gram/` so module output names do not collide.
- Stage the new modules so the Git-backed flake can see them (never commit `facter.json`).

```sh
user=$(id -un)
host=$(hostname -s)
git add "modules/users/$user.nix" "modules/hosts/$host/"
```

- On Linux, create your out-of-repo local hardware flake at `${DOTFILES_LOCAL_FLAKE:-${XDG_CONFIG_HOME:-$HOME/.config}/$host-nixos}` following [docs/lg-gram.md](docs/lg-gram.md) and generate its hardware report:

```sh
./dotfiles facter -H "$host"
```

- Apply the configuration for the new host:

```sh
./dotfiles switch -H "$host"
```

## Usage

On Linux, `build`, `switch`, `update`, and `facter` target the out-of-repo local hardware flake at `${DOTFILES_LOCAL_FLAKE:-${XDG_CONFIG_HOME:-$HOME/.config}/<host>-nixos}` (see [docs/lg-gram.md](docs/lg-gram.md)) and override its `dotfiles` input with this checkout.

Build the configuration without activating it and inspect the package diff. Pass `-H <hostname>` (or `--host=<hostname>`) if the short hostname differs from the flake output name, and `-- <args>` to forward extra flags to `nh`.

```sh
dotfiles build
```

Apply the configuration for the current host.

```sh
dotfiles switch
```

Require a clean working tree on `main`, fast-forward `main` from GitHub, refresh the local flake's `dotfiles` input on Linux, and apply the configuration.

```sh
dotfiles update
```

Run launcher syntax/unit tests and build all `.#checks.<system>.*` flake checks for the current supported system (`aarch64-darwin` or `x86_64-linux`).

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
