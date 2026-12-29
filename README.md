# Dotfiles

One Nix flake configures the `MacBook-Air` (Apple Silicon macOS) and `lg-gram` (x86_64 NixOS).

## Where to make changes

| Change | Location |
| --- | --- |
| Register a machine or edit its system settings | [`modules/hosts/`](modules/hosts/) |
| Change a user’s login shell, default editor, window manager, appearance, or desktop apps | [`modules/users/`](modules/users/) |
| Change the shared desktop apps, font, or Catppuccin defaults | [`modules/presets/desktop.nix`](modules/presets/desktop.nix) |
| Change the shared multiplexer or CLI selection | [`modules/presets/tui.nix`](modules/presets/tui.nix) |
| Configure a browser, editor, app, shell, or CLI | [`modules/aspects/`](modules/aspects/) |
| Change flake wiring, shared defaults, or formatting | [`modules/core/`](modules/core/) |

Each host's `host.nix` lists its accounts. [`identity.nix`](modules/users/identity.nix) supplies their shared name and email through `den.users`. Both accounts select `shell.default.fish`, `editor.default.lazyvim`, `tui`, and `desktop`. The default editor sets `EDITOR` and `VISUAL`.

The `status-bar` aspect selects SketchyBar on macOS and Ashell on Linux. Remove it from a user's profile to restore the date and time in tmux. LazyVim keeps its clock hidden either way.

Use `user.hasAspect den.aspects.status-bar` inside a Home Manager module to check a user's selection. Read module options for specific settings such as whether the user disabled Catppuccin for tmux. To customize the desktop for one account, set fields such as `den.users.wow.desktopFont.size` or `den.users.phuclee.catppuccin.flavor`.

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
- Set `fullName` and `email` under `den.users.<username>` or directly on the host's user entry.
- Copy the [`MacBook-Air`](modules/hosts/MacBook-Air/) or [`lg-gram`](modules/hosts/lg-gram/) directory to `modules/hosts/<hostname>/`. Update the account and every host aspect name, including those in `homebrew.nix` and `system-defaults.nix` on macOS. On Linux, rename or remove the `lg-gram-disko` aspect and its export. Set `den.hosts.<system>.<hostname>.greetdCommand` to override the default session command or use `null` for the session chooser.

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
