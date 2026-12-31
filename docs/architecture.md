# Architecture

The [flake](../flake.nix) imports Nix modules under [`modules/`](../modules/)
recursively. These modules define Den aspects, reusable groups of settings that
a host or user can select through `includes`.

## Hosts and accounts

Each `host.nix` registers a machine and its accounts under
`den.hosts.<system>.<hostname>`. Den matches each account to a user aspect by
name.

| Host | System | User profile |
| --- | --- | --- |
| [`MacBook-Air`](../modules/hosts/MacBook-Air/host.nix) | `aarch64-darwin` | [`wow`](../modules/users/wow.nix) |
| [`lg-gram`](../modules/hosts/lg-gram/host.nix) | `x86_64-linux` | [`phuclee`](../modules/users/phuclee.nix) |

[`identity.nix`](../modules/users/identity.nix) sets shared `fullName` and
`email` defaults through `den.users`. Each host can override them on its own
user entry.

[`defaults.nix`](../modules/core/defaults.nix) connects the user profiles to
Home Manager. Aspects can contribute shared system settings through `os`,
platform-specific settings through `darwin` or `nixos`, and per-account settings
through `homeManager`.

## User profiles and presets

Both profiles select `shell.default.fish` for the login shell and
`editor.default.lazyvim` to set `EDITOR` and `VISUAL` to Neovim. They share two
presets.

- [`tui`](../modules/presets/tui.nix) selects tmux and the command-line tools.
- [`desktop`](../modules/presets/desktop.nix) selects Ghostty, Helium,
  [`appearance.catppuccin`](../modules/desktop/appearance/themes/themes.nix),
  and [`appearance.font`](../modules/desktop/appearance/fonts.nix).

The theme and font modules each define their own defaults. Set per-account
overrides under `den.users`. This example changes the font size for `wow` and the
theme flavor for `phuclee`.

```nix
{
  den.users.wow.desktopFont.size = 15;
  den.users.phuclee.catppuccin.flavor = "latte";
}
```

## Status bar and clocks

Each profile selects `status-bar` separately from the desktop preset. The aspect
enables [SketchyBar](../modules/desktop/status-bars/sketchybar.nix) on
macOS and [Ashell](../modules/desktop/status-bars/ashell.nix) on Linux.

[tmux](../modules/terminal/multiplexers/multiplexers.nix) shows the
remote hostname over SSH. In local sessions, profiles without `status-bar` show
the date and time, followed by the battery icon and percentage when available.
Apply the configuration and reload tmux after changing this setting.
[LazyVim](../modules/editors/lazyvim.nix) always hides the lualine
clock.

## Adding a host

1. Copy the [MacBook-Air](../modules/hosts/MacBook-Air/) or
   [lg-gram](../modules/hosts/lg-gram/) directory to
   `modules/hosts/<hostname>/`. Update the system, hostname, account, and host
   aspect name in `host.nix`.
2. Create `modules/users/<username>.nix` if the account needs a new profile.
   Name its aspect `den.aspects.<username>` and set `fullName` and `email` under
   `den.users.<username>` or on the host's user entry.
3. Update the platform-specific settings.
   - **macOS** — Rename the host aspect in `homebrew.nix` and `system-defaults.nix`.
   - **Linux** — Rename or remove the `lg-gram-disko` aspect and its export. For
     hosts using
     [greetd](../modules/desktop/display-managers/greetd.nix), set
     `den.hosts.<system>.<hostname>.greetdCommand` to override `start-hyprland`
     or use `null` for the session chooser.

From the checkout on the new host, stage the modules so the Git-backed flake can
see them.

```sh
user=$(id -un)
host=$(hostname -s)
git add "modules/users/$user.nix" "modules/hosts/$host/"
```

On Linux, generate the hardware report and follow the
[hardware setup guide](lg-gram.md) using the new hostname. The launcher creates
the local flake directory outside the checkout. Keep `facter.json` out of Git.

```sh
./dotfiles facter -H "$host"
```

Build and apply the configuration.

```sh
./dotfiles build -H "$host"
./dotfiles switch -H "$host"
```
