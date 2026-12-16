# Opt-in root-only impermanence (`preservation`)

`modules/aspects/system/preservation.nix` provides opt-in root-only impermanence on NixOS using [`nix-community/preservation`](https://github.com/nix-community/preservation) together with an optional Btrfs root rollback initrd service. Neither aspect is enabled by default on `lg-gram`, so existing installations remain untouched until you opt in.

## Root-only vs `/home` philosophy

This setup resets only the root filesystem (`/`) on boot while keeping `/home` persistent on its own `@home` subvolume (alongside `@nix` for `/nix`, `@log` for `/var/log`, and `@persist` for `/persist`):

- System state stays declarative: stray files in `/etc`, `/var`, and `/root` disappear on the next boot unless explicitly preserved under `/persist`.
- User data, browser profiles, editor caches, and git checkouts in `/home` never break or require maintaining a fragile per-application whitelist.

`preservation` uses static `systemd-tmpfiles` rules and systemd `.mount` units (no activation-time shell loops). NixOS 26.11 runs systemd stage-1 unconditionally (`boot.initrd.systemd.enable` has been removed).

## What `den.aspects.preservation` preserves

Under `/persist` (`fileSystems."/persist".neededForBoot = lib.mkDefault true`):

- **Early initrd files (`inInitrd = true`)**:
  - `/etc/machine-id` (symlink with `configureParent = true`, seeded with `uninitialized` via initrd `tmpfiles` when missing so `ConditionFirstBoot` and `systemd-machine-id-commit.service` persist a generated machine ID to `/persist/etc/machine-id` on fresh installs without overwriting existing IDs)
  - `/etc/ssh/ssh_host_{ed25519,rsa}_key` (plus any other `/etc/ssh/*` keys configured in `services.openssh.hostKeys`, and their `.pub` counterparts) via symlinks with `configureParent = true` (relying on `preservation`'s default `createLinkTarget = false`), so missing keys never cause boot errors and existing keys are available before activation
- **System directories**:
  - `/var/lib/nixos` (`inInitrd = true`, UID/GID maps)
  - `/var/lib/systemd` (timers, rfkill, backlight, coredumps, linger, random-seed)
  - `/var/lib/NetworkManager`
  - `/etc/NetworkManager/system-connections` (`0700`)
  - `/var/lib/bluetooth` (`0700`)
  - `/var/lib/fprint` (`0700`)
  - `/var/lib/upower`
  - `/var/cache/tuigreet` (when `services.greetd.enable` is true; owned by `greeter:greeter`, for `tuigreet --remember` / `--remember-session`)

## Preparing the `@persist` Btrfs subvolume

Before enabling `preservation`, create a `@persist` subvolume on your Btrfs root device and declare its mount.

### Existing Btrfs install (`hardware-configuration.nix`)

Mount the Btrfs top-level volume (`subvol=/`), create `@persist`, and seed existing state before switching:

```sh
sudo mount -t btrfs -o subvol=/ /dev/mapper/cryptroot /mnt
sudo btrfs subvolume create /mnt/@persist
sudo umount /mnt
```

Add the mount entry to your local `hardware-configuration.nix` (see [docs/lg-gram.md](lg-gram.md)):

```nix
fileSystems."/persist" = {
  device = "/dev/mapper/cryptroot";
  fsType = "btrfs";
  options = [
    "subvol=@persist"
    "compress=zstd"
    "noatime"
  ];
  neededForBoot = true;
};
```

Copy existing system state into `/persist` before enabling rollback so UID/GID maps, Wi-Fi profiles, Bluetooth pairings, fingerprints, machine ID, and SSH host keys survive the first reset:

```sh
sudo mkdir -p /persist/etc/ssh /persist/etc/NetworkManager /persist/var/lib /persist/var/cache
sudo cp -a /etc/machine-id /persist/etc/machine-id
sudo cp -a /etc/NetworkManager/system-connections /persist/etc/NetworkManager/
for dir in nixos systemd NetworkManager bluetooth fprint upower; do
  [ -d "/var/lib/$dir" ] && sudo cp -a "/var/lib/$dir" /persist/var/lib/
done
[ -d /var/cache/tuigreet ] && sudo cp -a /var/cache/tuigreet /persist/var/cache/
for key in /etc/ssh/ssh_host_*; do
  [ -e "$key" ] && sudo cp -a "$key" /persist/etc/ssh/
done
```

### Pairing with Disko

If you format a machine with Disko's Btrfs layout (`@`, `@home`, `@nix`, `@log`), add an `@persist` subvolume entry in the Btrfs `subvolumes` attrset:

```nix
"@persist" = {
  mountpoint = "/persist";
  mountOptions = [
    "compress=zstd"
    "noatime"
  ];
};
```

`den.aspects.preservation` sets `fileSystems."/persist".neededForBoot = lib.mkDefault true`, so `/persist` is automatically mounted in the initrd alongside `/`.

On a fresh Disko install, you can pre-seed `/mnt/persist/etc/machine-id` before running `nixos-install` (if omitted, the `ConditionFirstBoot` symlink and `systemd-machine-id-commit` configuration will automatically generate and commit it on first boot):

```sh
sudo systemd-machine-id-setup --root=/mnt/persist
```

## Declarative login credentials (required before rollback)

Rolling back `/` wipes `/etc/shadow` on every boot. Without declarative credentials, NixOS regenerates locked (`!`) accounts for both `phuclee` and `root`, locking you out of TTY, display manager login, and `sudo`. `den.aspects.preservation.btrfs-rollback` enforces an evaluation-time assertion requiring `root` or a `wheel` user to declare `hashedPasswordFile`, `hashedPassword`, or OpenSSH `authorizedKeys` (with `services.openssh.enable = true`).

Set `users.mutableUsers = false;` alongside one of the options below before enabling `btrfs-rollback`:

### Option A: Persisted password hash file in `/persist`

Generate a `yescrypt` password hash under `/persist/passwords/phuclee` with strict `0600` permissions:

```sh
sudo install -d -m 0700 /persist/passwords
nix run nixpkgs#mkpasswd -- -m yescrypt | sudo tee /persist/passwords/phuclee >/dev/null
sudo chmod 0600 /persist/passwords/phuclee
```

Then configure your user in NixOS (for example in `modules/hosts/lg-gram/host.nix` or your local hardware flake):

```nix
users = {
  mutableUsers = false;
  users.phuclee.hashedPasswordFile = "/persist/passwords/phuclee";
};
```

### Option B: Encrypted password hash with `sops-nix`

Store the `mkpasswd -m yescrypt` output in your SOPS secrets file (see [docs/secrets.md](secrets.md)) with `neededForUsers = true`:

```nix
sops.secrets.phuclee_password.neededForUsers = true;

users = {
  mutableUsers = false;
  users.phuclee.hashedPasswordFile = config.sops.secrets.phuclee_password.path;
};
```

## Enabling on `lg-gram`

Enable `preservation` first, rebuild, and reboot once to verify all mounts and `/persist` files before turning on automatic Btrfs rollback.

In `modules/hosts/lg-gram/host.nix`:

```nix
includes = with den.aspects; [
  display-manager.greetd
  dns.cloudflare
  (facter ./facter.json)
  keyboard.colemak-dh
  keyboard.caps2esc
  nix-caches
  preservation
  # Enable after confirming /persist is mounted and populated:
  # (preservation.btrfs-rollback { device = "/dev/mapper/cryptroot"; })
];
```

`preservation.btrfs-rollback` accepts:

| Option | Default | Description |
| --- | --- | --- |
| `device` | *(required)* | Absolute block device path backing the Btrfs filesystem (for example `"/dev/mapper/cryptroot"`). |
| `rootSubvolume` | `"@"` | Root subvolume name to archive and recreate on every boot. |
| `oldRootsDir` | `"old_roots"` | Top-level directory on the Btrfs volume where archived roots are stored. |
| `keepDays` | `30` | Maximum age in days before archived roots under `oldRootsDir` are recursively deleted. |

On every boot, `btrfs-rollback.service` runs in initrd after the block device, `systemd-hibernate-resume.service`, and `systemd-cryptsetup@<name>.service` (when `device` is under `/dev/mapper/`) and strictly before `sysroot.mount`. It verifies `@` is a Btrfs subvolume, moves `@` to `old_roots/<timestamp>`, immediately creates a fresh `@`, and then performs best-effort recursive pruning of entries in `old_roots/` older than `keepDays` (clearing read-only flags first and logging warnings without aborting boot if pruning fails).

## Pairing with `sops-nix`

`sops-nix` decrypts host secrets during NixOS activation (`initrd-nixos-activation`), which runs before stage-2 systemd services. Because `den.aspects.preservation` symlinks `/etc/ssh/ssh_host_ed25519_key` (and `rsa` / any other `/etc/ssh/*` host keys) in initrd (`inInitrd = true`), `sops-nix` can read `/etc/ssh/ssh_host_ed25519_key` from `/persist/etc/ssh/` immediately on a freshly rolled-back root.

If `services.openssh.enable` is `false` on a laptop, either enable `services.openssh.generateHostKeys = true;` to generate host keys automatically without running `sshd`, or generate one manually into `/persist/etc/ssh/ssh_host_ed25519_key`:

```sh
sudo mkdir -p /persist/etc/ssh
sudo ssh-keygen -t ed25519 -f /persist/etc/ssh/ssh_host_ed25519_key -N ""
```

## Recovering files from `old_roots`

Previous root subvolumes remain accessible on the top-level Btrfs volume (`subvol=/`) for `keepDays` days (30 days by default).

### Copy a forgotten file from a running system

```sh
sudo mkdir -p /mnt/btrfs-top
sudo mount -t btrfs -o subvol=/ /dev/mapper/cryptroot /mnt/btrfs-top
ls -la /mnt/btrfs-top/old_roots
# Inspect or copy files into /persist, e.g.:
# sudo cp -a /mnt/btrfs-top/old_roots/2026-12-15_10:00:00/etc/some-file /persist/etc/
sudo umount /mnt/btrfs-top
sudo rmdir /mnt/btrfs-top
```

### Restore an archived root subvolume

From a live ISO or initrd emergency shell (with `/dev/mapper/cryptroot` unlocked and `/` not mounted):

```sh
mount -t btrfs -o subvol=/ /dev/mapper/cryptroot /mnt
btrfs subvolume delete /mnt/@
mv /mnt/old_roots/<timestamp> /mnt/@
umount /mnt
```
