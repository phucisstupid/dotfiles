{ inputs, ... }:
{
  flake-file.inputs.preservation.url = "github:nix-community/preservation";

  den.aspects.preservation = {
    nixos =
      { config, lib, ... }:
      let
        sshHostKeyPaths = lib.unique (
          [
            "/etc/ssh/ssh_host_ed25519_key"
            "/etc/ssh/ssh_host_rsa_key"
          ]
          ++ lib.filter (lib.hasPrefix "/etc/ssh/") (map (k: k.path) config.services.openssh.hostKeys)
        );

        sshHostKeyFiles = lib.concatMap (path: [
          {
            file = path;
            how = "symlink";
            inInitrd = true;
            configureParent = true;
          }
          {
            file = "${path}.pub";
            how = "symlink";
            inInitrd = true;
            configureParent = true;
          }
        ]) sshHostKeyPaths;
      in
      {
        imports = [ inputs.preservation.nixosModules.preservation ];

        # NixOS 26.11 always uses systemd stage-1 (boot.initrd.systemd.enable was removed).
        fileSystems."/persist".neededForBoot = lib.mkDefault true;

        # Seed /persist/etc/machine-id with "uninitialized" when missing so systemd
        # triggers ConditionFirstBoot and commits the generated ID into /persist
        # instead of looping on an empty machine-id file on fresh installs.
        boot.initrd.systemd.tmpfiles.settings.preservation."/sysroot/persist/etc/machine-id".f = {
          argument = "uninitialized";
        };

        systemd.services.systemd-machine-id-commit = {
          unitConfig.ConditionPathIsMountPoint = [
            ""
            "/persist/etc/machine-id"
          ];
          serviceConfig.ExecStart = [
            ""
            "systemd-machine-id-setup --commit --root /persist"
          ];
        };

        preservation = {
          enable = true;

          preserveAt."/persist" = {
            files = [
              {
                file = "/etc/machine-id";
                inInitrd = true;
                how = "symlink";
                configureParent = true;
              }
            ]
            ++ sshHostKeyFiles;

            directories = [
              {
                directory = "/var/lib/nixos";
                inInitrd = true;
              }
              "/var/lib/systemd"
              "/var/lib/NetworkManager"
              {
                directory = "/etc/NetworkManager/system-connections";
                mode = "0700";
              }
              {
                directory = "/var/lib/bluetooth";
                mode = "0700";
              }
              {
                directory = "/var/lib/fprint";
                mode = "0700";
              }
              "/var/lib/upower"
            ]
            ++ lib.optional config.services.greetd.enable {
              directory = "/var/cache/tuigreet";
              user = "greeter";
              group = "greeter";
            };
          };
        };
      };

    btrfs-rollback = {
      __functor =
        _:
        {
          device,
          rootSubvolume ? "@",
          oldRootsDir ? "old_roots",
          keepDays ? 30,
        }:
        {
          nixos =
            {
              config,
              lib,
              pkgs,
              utils,
              ...
            }:
            let
              deviceUnit = "${utils.escapeSystemdPath device}.device";
              cryptsetupUnit =
                if lib.hasPrefix "/dev/mapper/" device then
                  "systemd-cryptsetup@${utils.escapeSystemdPath (lib.removePrefix "/dev/mapper/" device)}.service"
                else
                  null;
              normalizeSubpath =
                s: lib.concatStringsSep "/" (builtins.filter (p: p != "") (lib.splitString "/" s));
              isRelativeSubpath =
                s:
                builtins.isString s
                && s != ""
                && !(lib.hasPrefix "/" s)
                && (
                  let
                    segments = lib.splitString "/" s;
                  in
                  !(lib.elem ".." segments) && !(lib.elem "." segments)
                )
                && normalizeSubpath s != "";
              pathsOverlap =
                a: b:
                let
                  na = normalizeSubpath a;
                  nb = normalizeSubpath b;
                in
                na == nb || lib.hasPrefix "${na}/" nb || lib.hasPrefix "${nb}/" na;
              rootSubvolumeNorm = if builtins.isString rootSubvolume then normalizeSubpath rootSubvolume else "";
              oldRootsDirNorm = if builtins.isString oldRootsDir then normalizeSubpath oldRootsDir else "";

              hasDeclarativeCredentials =
                u:
                (u.hashedPassword != null && u.hashedPassword != "!")
                || u.hashedPasswordFile != null
                || (
                  config.services.openssh.enable
                  && (u.openssh.authorizedKeys.keys != [ ] || u.openssh.authorizedKeys.keyFiles != [ ])
                );
              adminUsers = lib.filterAttrs (
                name: u: name == "root" || builtins.elem "wheel" u.extraGroups
              ) config.users.users;
              hasAdminCredentials = lib.any hasDeclarativeCredentials (builtins.attrValues adminUsers);
            in
            {
              assertions = [
                {
                  assertion = builtins.isString device && lib.hasPrefix "/" device;
                  message = ''
                    den.aspects.preservation.btrfs-rollback: `device` must be an absolute block device path (for example "/dev/mapper/cryptroot").
                  '';
                }
                {
                  assertion = builtins.isInt keepDays && keepDays >= 0;
                  message = ''
                    den.aspects.preservation.btrfs-rollback: `keepDays` must be a non-negative integer.
                  '';
                }
                {
                  assertion =
                    isRelativeSubpath rootSubvolume
                    && isRelativeSubpath oldRootsDir
                    && !(pathsOverlap rootSubvolume oldRootsDir);
                  message = ''
                    den.aspects.preservation.btrfs-rollback: `rootSubvolume` and `oldRootsDir` must be distinct, non-overlapping relative paths without "." or "..".
                  '';
                }
                {
                  assertion = hasAdminCredentials;
                  message = ''
                    den.aspects.preservation.btrfs-rollback: rolling back `/` wipes `/etc/shadow`, locking out all accounts unless declarative login credentials are configured. Set `hashedPasswordFile` (for example `/persist/passwords/<user>` or a `sops.secrets.<name>` with `neededForUsers = true`), `hashedPassword`, or OpenSSH `authorizedKeys` (with `services.openssh.enable = true`) for `root` or a `wheel` user, and consider setting `users.mutableUsers = false`. See docs/preservation.md.
                  '';
                }
              ];

              boot.initrd.supportedFilesystems.btrfs = true;

              boot.initrd.systemd.services.btrfs-rollback = {
                description = "Rollback Btrfs root subvolume";
                wantedBy = [ "initrd-root-fs.target" ];
                before = [
                  "sysroot.mount"
                  "shutdown.target"
                ];
                conflicts = [ "shutdown.target" ];
                requires = [ deviceUnit ];
                after = [
                  deviceUnit
                  "systemd-hibernate-resume.service"
                ]
                ++ lib.optional (cryptsetupUnit != null) cryptsetupUnit;
                unitConfig.DefaultDependencies = "no";
                serviceConfig = {
                  Type = "oneshot";
                  RemainAfterExit = true;
                };
                path = [
                  pkgs.btrfs-progs
                  pkgs.coreutils
                  pkgs.findutils
                  pkgs.util-linux
                ];
                script = ''
                  set -euo pipefail

                  mnt=/btrfs_tmp
                  prune_list=""
                  mkdir -p "$mnt"
                  cleanup() {
                    if [[ -n "$prune_list" ]]; then
                      rm -f "$prune_list"
                    fi
                    if mountpoint -q "$mnt"; then
                      umount "$mnt"
                    fi
                    rmdir "$mnt" 2>/dev/null || true
                  }
                  trap cleanup EXIT

                  mount -t btrfs -o subvol=/ ${lib.escapeShellArg device} "$mnt"

                  root_subvol="$mnt/"${lib.escapeShellArg rootSubvolumeNorm}
                  old_roots="$mnt/"${lib.escapeShellArg oldRootsDirNorm}

                  # Archive the previous root subvolume and immediately create a fresh
                  # root subvolume before attempting any cleanup, so boot is never
                  # stranded without a mountable root.
                  archive_path=""
                  if btrfs subvolume show "$root_subvol" >/dev/null 2>&1; then
                    mkdir -p "$old_roots"
                    mtime=$(stat -c %Y "$root_subvol")
                    timestamp=$(date --date="@$mtime" "+%Y-%m-%d_%H:%M:%S")
                    archive_path="$old_roots/$timestamp"
                    if [[ -e "$archive_path" ]]; then
                      suffix=1
                      while [[ -e "''${archive_path}_''${suffix}" ]]; do
                        suffix=$((suffix + 1))
                      done
                      archive_path="''${archive_path}_''${suffix}"
                    fi
                    mv "$root_subvol" "$archive_path"
                  elif [[ -e "$root_subvol" ]]; then
                    echo "btrfs-rollback: $root_subvol exists but is not a Btrfs subvolume; refusing to overwrite" >&2
                    exit 1
                  fi

                  root_parent=$(dirname "$root_subvol")
                  mkdir -p "$root_parent"
                  btrfs subvolume create "$root_subvol"

                  if [[ -n "$archive_path" ]]; then
                    touch "$archive_path" || echo "btrfs-rollback: warning: failed to update mtime on $archive_path" >&2
                  fi

                  # Best-effort pruning of expired archived roots; warn on errors and
                  # never abort boot once the new root subvolume is in place.
                  delete_subvolume_recursively() {
                    local subvol="$1"
                    local children child
                    if ! btrfs subvolume show "$subvol" >/dev/null 2>&1; then
                      return 0
                    fi
                    btrfs property set -ts "$subvol" ro false 2>/dev/null || true
                    if ! children=$(btrfs subvolume list -o "$subvol" | cut -f 9- -d ' '); then
                      echo "btrfs-rollback: warning: failed to list nested subvolumes under $subvol" >&2
                      return 0
                    fi
                    while IFS= read -r child; do
                      [[ -n "$child" ]] || continue
                      delete_subvolume_recursively "$mnt/$child"
                    done <<< "$children"
                    if ! btrfs subvolume delete "$subvol"; then
                      echo "btrfs-rollback: warning: failed to delete archived subvolume $subvol" >&2
                    fi
                  }

                  if [[ -d "$old_roots" ]]; then
                    if prune_list=$(mktemp -p /run btrfs-rollback.XXXXXX); then
                      if find "$old_roots" -mindepth 1 -maxdepth 1 -mtime +${toString keepDays} -print0 >"$prune_list"; then
                        while IFS= read -r -d "" old_root; do
                          delete_subvolume_recursively "$old_root"
                        done <"$prune_list"
                      else
                        echo "btrfs-rollback: warning: failed to scan $old_roots for expired roots" >&2
                      fi
                    else
                      echo "btrfs-rollback: warning: failed to allocate temp file for pruning $old_roots" >&2
                    fi
                  fi
                '';
              };
            };
        };
    };
  };
}
