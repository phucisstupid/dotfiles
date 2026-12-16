# Secrets management with sops-nix

`den.aspects.secrets` (`modules/aspects/system/secrets.nix`) is an opt-in Den aspect powered by [`sops-nix`](https://github.com/Mic92/sops-nix) and `age`. It wires `sops-nix` for NixOS, nix-darwin, and Home Manager, installs `sops` and `age`, and requires no encrypted files until you declare secrets.

## 1. Enable the aspect

Add `secrets` to a host's `includes` (to configure system-level and user-level `sops-nix`) or to a user's `includes`:

```nix
# Example in modules/hosts/lg-gram/host.nix or modules/hosts/MacBook-Air/host.nix
includes = with den.aspects; [
  secrets
];
```

Apply the configuration so `sops` and `age` are available on `PATH`.

## 2. Prepare keys and derive age recipients

### Host keys (NixOS and nix-darwin)

For system secrets, derive the machine's `age` public key from its ed25519 SSH host key:

```sh
nix run nixpkgs#ssh-to-age -- -i /etc/ssh/ssh_host_ed25519_key.pub
```

On NixOS, `den.aspects.secrets` sets `services.openssh.generateHostKeys = lib.mkDefault true` so `/etc/ssh/ssh_host_ed25519_key` is generated automatically even when OpenSSH is disabled. On macOS, ensure `/etc/ssh/ssh_host_ed25519_key` exists first (by enabling Remote Login or running `sudo ssh-keygen -A`).

### User private age key (Home Manager and `sops` CLI)

Generate a dedicated user `age` key pair at `~/.config/sops/age/keys.txt` (used by both Home Manager and the `sops` CLI by default, avoiding passphrased-SSH-key failures):

```sh
mkdir -p ~/.config/sops/age
age-keygen -o ~/.config/sops/age/keys.txt
chmod 600 ~/.config/sops/age/keys.txt
age-keygen -y ~/.config/sops/age/keys.txt
```

Alternatively, convert an existing ed25519 SSH private key into `~/.config/sops/age/keys.txt` and print its public recipient:

```sh
mkdir -p ~/.config/sops/age
nix run nixpkgs#ssh-to-age -- -private-key -i ~/.ssh/id_ed25519 > ~/.config/sops/age/keys.txt
chmod 600 ~/.config/sops/age/keys.txt
age-keygen -y ~/.config/sops/age/keys.txt
```

Default key paths configured by `den.aspects.secrets` (all overridable):

- **NixOS**: OpenSSH ed25519 host key (`/etc/ssh/ssh_host_ed25519_key`, via `services.openssh.generateHostKeys`)
- **nix-darwin**: `/etc/ssh/ssh_host_ed25519_key` (upstream `sops-nix` default)
- **Home Manager**: `${config.xdg.configHome}/sops/age/keys.txt` (`~/.config/sops/age/keys.txt`)

## 3. Configure `.sops.yaml`

Create `.sops.yaml` at the repository root listing the `age` public keys derived above:

```yaml
keys:
  - &user_key <your-user-age-public-key>
  - &lg_gram <lg-gram-host-age-public-key>
  - &macbook_air <macbook-air-host-age-public-key>

creation_rules:
  - path_regex: secrets/lg-gram\.yaml$
    key_groups:
      - age:
          - *user_key
          - *lg_gram
  - path_regex: secrets/MacBook-Air\.yaml$
    key_groups:
      - age:
          - *user_key
          - *macbook_air
  - path_regex: secrets/user\.yaml$
    key_groups:
      - age:
          - *user_key
```

## 4. Create and edit encrypted secrets

With your private key at `~/.config/sops/age/keys.txt` (or set via `SOPS_AGE_KEY_FILE`), create an encrypted file:

```sh
sops secrets/lg-gram.yaml
```

Stage encrypted secret files with `git add` before evaluating or building the flake—Nix flakes only read Git-tracked files:

```sh
git add .sops.yaml secrets/lg-gram.yaml
```

Only the SOPS-encrypted YAML/JSON/binary files should ever be committed to Git. Never commit plaintext secrets or private keys (such as `keys.txt`).

## 5. Reference secrets in modules

### NixOS / nix-darwin (from `modules/hosts/<host>/host.nix`)

```nix
{ config, ... }:
{
  sops = {
    defaultSopsFile = ../../../secrets/lg-gram.yaml;
    secrets.api_token = { };
  };

  # Decrypted at activation time to config.sops.secrets.api_token.path
}
```

### Home Manager (from `modules/users/<user>.nix`)

```nix
{ config, ... }:
{
  sops = {
    defaultSopsFile = ../../secrets/user.yaml;
    secrets.api_token = { };
  };

  # Decrypted at activation time to config.sops.secrets.api_token.path
}
```

When adding new host or user keys to `.sops.yaml`, re-encrypt existing secret files with:

```sh
sops updatekeys secrets/lg-gram.yaml
```
