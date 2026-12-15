# Repository Guidelines

## Project Structure

This Nix flake manages an Apple Silicon Mac (`MacBook-Air`) and an x86_64 NixOS host (`lg-gram`). The root `dotfiles` script is the local entry point.

- Register each machine in `modules/hosts/<hostname>/host.nix` and keep its system settings alongside it. The Linux launcher looks for the hardware report at `modules/hosts/<hostname>/facter.json`.
- Select each account's login shell, default editor, and desktop aspects in `modules/users/`. Use `shell.default.<name>` for the login shell and `editor.default.<name>` for the default editor. Both accounts use the shared multiplexer and CLI selection in `modules/presets/tui.nix`. Keep reusable Den aspects under `modules/aspects/`. Look under `desktop/` for window managers, appearance, bars, and screen locks, and under `terminal/` for shells, multiplexers, and terminal emulators. `cli/programs.nix` holds CLI aspects that only enable a program.
- Keep flake wiring, shared defaults, and formatter setup in `modules/core/`. The flake imports Nix modules under `modules/` recursively. Prefix a helper or data file with `_` and import it from its owning module to keep it out of automatic discovery.

## Configuration Philosophy

Follow KISS. Omit or remove settings such as `enable = true` after verifying the default gives the intended behavior on every affected host.

Follow DRY (Don't Repeat Yourself). When multiple hosts intentionally share a custom setting, define it once in a shared Den aspect and include that aspect where needed.

Follow the Boy Scout Rule. Make small cleanups in modules you already touch while preserving their behavior. Put larger refactors in separate commits.

## Development Commands

Run these from the repository root with Nix flakes enabled.

- `nix fmt` runs treefmt with nixfmt, deadnix, statix, and shfmt. Review its changes before committing.
- `./dotfiles write-flake` regenerates `flake.nix` and updates `flake.lock` to match enabled modules and aspects. Declare aspect-specific `flake-file.inputs` inside the owning aspect so disabled modules do not pull their inputs, and commit the resulting flake and lockfile changes.
- `nh darwin build . -H MacBook-Air` builds the Mac configuration without activating it. Build `lg-gram` on NixOS with the [local hardware configuration](docs/lg-gram.md).
- `./dotfiles switch` applies the configuration for the current short hostname. `./dotfiles update` checks out `main`, pulls, and then applies it.

## Coding Style

Use two-space indentation and descriptive lowercase Nix filenames such as `obs-studio.nix`. Keep platform-specific settings in the appropriate `darwin` or `nixos` branch and guard shared `homeManager` settings that depend on the platform. Write POSIX `sh` in `dotfiles` and let `nix fmt` handle layout.

## Validation

Build each affected host configuration before opening a PR. For changes to `dotfiles`, run `sh -n ./dotfiles`, `./dotfiles --help`, and `sh tests/dotfiles-host.sh`. CI runs the launcher tests and formatting, refreshes `flake.lock`, and scans for secrets. Keep credentials out of tracked files.

## Commits and Pull Requests

Use short, imperative subjects that follow recent history, such as `fix(style): scope font defaults to configured apps` or `chore: update flake.lock`. In the PR, describe what changed, name the affected hosts, and report the checks you ran. Link related issues and include screenshots for visible desktop changes when applicable.
