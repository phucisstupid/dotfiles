{
  inputs,
  lib,
}:
rec {
  # Evaluate synthetic test hosts in a private flake-parts/Den instance
  # (excluding checks.nix to prevent recursion) so zero test fixtures ever
  # pollute the production `den.hosts`, `den.users`, or `den.aspects`
  # namespaces, while still exercising Den's real host/user, schema,
  # batteries, and `provides.to-users` resolution pipeline.
  evalIsolatedFlake =
    fixtureModule:
    let
      # import-tree passes paths relative to the supplied root directory (`../.`),
      # so compute the exact root-relative path of `./checks.nix` ("/core/checks.nix").
      checksPath = lib.removePrefix (toString ../.) (toString ./checks.nix);
      eval = inputs.flake-parts.lib.evalFlakeModule { inherit inputs; } {
        imports = [
          (inputs.import-tree.filterNot (p: p == checksPath) ../.)
          fixtureModule
        ];
      };
    in
    eval.config.flake // { inherit (eval.config) den; };

  mkSmokeCheck =
    pkgs:
    {
      name,
      assertions,
      drvPath,
      summary,
    }:
    let
      failedAssertions = map (a: a.message) (builtins.filter (a: !a.assertion) assertions);
    in
    assert lib.assertMsg (
      failedAssertions == [ ]
    ) "${name} assertions failed:\n${builtins.concatStringsSep "\n" failedAssertions}";
    builtins.seq drvPath (
      pkgs.runCommand name { } ''
        cat > "$out" <<'EOF'
        ${summary}
        EOF
      ''
    );

  hasPackage = name: packages: builtins.elem name (map (p: p.pname or p.name) packages);

  tuiUserFixture =
    { den, ... }:
    {
      den = {
        users.tui-user = import ../users/_identity.nix { inherit lib; };
        aspects.tui-user.includes = with den.aspects; [
          tui
          shell.default.nushell
          editor.default.lazyvim
          cli.jujutsu
          cli.bottom
        ];
      };
    };

  mkUnthemedTuiAssertions =
    {
      label,
      hm,
      user,
    }:
    [
      {
        assertion = !hm.catppuccin.enable;
        message = "${label} should have catppuccin disabled by default";
      }
      {
        assertion =
          hm.programs.neovim.enable
          && hasPackage "tree-sitter" hm.programs.neovim.extraPackages
          && !(lib.hasInfix ''{ import = "plugins" }'' hm.xdg.configFile."nvim/lua/config/lazy.lua".text)
          && !(hm.xdg.configFile ? "nvim/lua/plugins/colorscheme.lua");
        message = "${label} LazyVim must omit lua/plugins import and colorscheme.lua when unthemed";
      }
      {
        assertion =
          hm.programs.starship.settings.character.vimcmd_symbol == "[❮](white)"
          && hm.programs.starship.settings.directory.style == "bold blue"
          && hm.programs.starship.settings.git_branch.style == "bold purple";
        message = "${label} Starship must fall back to ANSI colors when unthemed";
      }
      {
        assertion =
          hm.programs.git.settings.user.name == user.fullName
          && hm.programs.git.settings.user.email == user.email
          && hm.programs.jujutsu.enable
          && hm.programs.jujutsu.settings.user.name == user.fullName
          && hm.programs.jujutsu.settings.user.email == user.email;
        message = "${label} missing VCS identity propagation to git/jujutsu";
      }
      {
        assertion = lib.hasSuffix "/sops/age/keys.txt" hm.sops.age.keyFile;
        message = "${label} missing Home Manager sops-nix via secrets.provides.to-users";
      }
      {
        assertion = hm.programs.bottom.enable;
        message = "${label} missing cli.bottom (verifies zero-IFD with global catppuccin module disabled)";
      }
    ];
}
