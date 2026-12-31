# Repository Guidelines

## Project Structure

This Nix flake manages an Apple Silicon Mac (`MacBook-Air`) and an x86_64 NixOS
host (`lg-gram`). The root `dotfiles` script is the local entry point.

- Register each machine in `modules/hosts/<hostname>/host.nix` and keep its
  system settings alongside it. Linux uses a
  [local hardware flake](docs/lg-gram.md) outside the repository. Keep
  `facter.json` out of Git.
- Select each account's login shell, default editor, and desktop aspects in
  `modules/users/`. Use `shell.default.<name>` for the login shell and
  `editor.default.<name>` for the default editor. Both accounts use the shared
  multiplexer and CLI selection in `modules/presets/tui.nix`.
- Group reusable Den aspects by feature directly under `modules/`. Use
  `apps/`, `browsers/`, `cli/`, `desktop/`, `editors/`, `system/`, and `terminal/`.
  Keep window managers, appearance, bars, and screen locks in `desktop/`.
  Keep shells, multiplexers, and terminal emulators in `terminal/`.
  `modules/cli/programs.nix` holds CLI aspects that only enable a program.
- When a module has its own helpers, scripts, or data files, keep them together
  in a directory named after the module. For example, `themes/` contains
  `themes.nix` and `_palette.nix`. Keep shared helpers in the nearest common
  parent directory of the modules that use them.
- Keep flake wiring, shared defaults, and formatter setup in `modules/core/`.
  The flake imports Nix modules under `modules/` recursively. Prefix a helper or
  data file with `_` and import it from its owning module to keep it out of
  automatic discovery.

## Configuration Philosophy

Follow KISS. Omit or remove settings such as `enable = true` after verifying the
default gives the intended behavior on every affected host.

Follow DRY (Don't Repeat Yourself). When multiple hosts intentionally share a
custom setting, define it once in a shared Den aspect and include that aspect
where needed.

Follow the Boy Scout Rule. Make small cleanups in modules you already touch
while preserving their behavior. Put larger refactors in separate commits.

## Development Commands

Run these from the repository root with Nix flakes enabled.

- `nix fmt` (or `./dotfiles fmt`) runs treefmt with `nixfmt`, `deadnix`,
  `statix`, `shfmt`, `shellcheck`, and `actionlint`. Review its changes before
  committing.
- `nix run .#write-flake` regenerates `flake.nix`. Change `flake-file.inputs` in
  the owning module first and commit the resulting flake and any related
  lockfile changes.
- `./dotfiles build` (or `nh darwin build . -H MacBook-Air`) builds the
  configuration without activating it and shows the package diff. Linux commands
  use `DOTFILES_LOCAL_FLAKE` or
  `${XDG_CONFIG_HOME:-$HOME/.config}/<hostname>-nixos`.
- `./dotfiles switch` applies the configuration for the current short hostname.
  `./dotfiles update` requires a clean `main` checkout, fast-forwards it,
  refreshes the Linux hardware flake’s `dotfiles` input when applicable, and
  switches.
- `./dotfiles check` runs the launcher tests, formatting, and host evaluation
  with IFD disabled. `./dotfiles clean` keeps recent generations
  (`--keep 5 --keep-since 7d --keep-one`).

## Coding Style

Use two-space indentation and descriptive lowercase Nix filenames such as
`obs-studio.nix`. Keep platform-specific settings in the appropriate `darwin` or
`nixos` branch and guard shared `homeManager` settings that depend on the
platform. Write POSIX `sh` in `dotfiles` and let `nix fmt` handle layout.

In Home Manager modules, use `user.hasAspect` to check whether a user's profile
includes an aspect, directly or through a preset. For example,
[tmux](modules/terminal/multiplexers/multiplexers.nix) checks
`user.hasAspect den.aspects.status-bar` to decide whether to show the clock.
Read `config` for specific settings such as `config.catppuccin.tmux.enable` so
per-program overrides still work.

## Validation

Build each affected host configuration before opening a PR. For changes to
`dotfiles`, run `sh -n ./dotfiles`, `./dotfiles --help`, and
`sh tests/dotfiles-host.sh` (or `./dotfiles check`). CI runs `./dotfiles check`
on Linux and macOS for PRs and daily lockfile updates. Only verified updates on
`main` can open a PR. Keep credentials out of tracked files.

## Commits and Pull Requests

Use short, imperative subjects that follow recent history, such as
`fix(style): scope font defaults to configured apps` or
`chore: update flake.lock`. In the PR, describe what changed, name the affected
hosts, and report the checks you ran. Link related issues and include
screenshots for visible desktop changes when applicable.
