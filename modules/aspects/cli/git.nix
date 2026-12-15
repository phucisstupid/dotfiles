{
  den.aspects.cli.git = {
    includes = [
      (
        { user, ... }:
        {
          homeManager.programs.git = {
            enable = true;
            settings = {
              user = {
                name = user.fullName;
                inherit (user) email;
              };
              init.defaultBranch = "main";
              core.untrackedCache = true;
            };
          };
        }
      )
    ];

    # Opt-in: enable Git commit and tag signing via SSH keys.
    signing =
      {
        key ? "~/.ssh/id_ed25519.pub",
        allowedSigners ? "",
        allowedSignersFile ? null,
        signByDefault ? true,
      }:
      {
        homeManager =
          { lib, ... }:
          {
            assertions = [
              {
                assertion = (allowedSigners == "") || (allowedSignersFile == null);
                message = "den.aspects.cli.git.signing: set either `allowedSigners` or `allowedSignersFile`, not both.";
              }
            ];

            programs.git = {
              signing = {
                format = "ssh";
                inherit key signByDefault;
              }
              // lib.optionalAttrs (allowedSigners != "") {
                inherit allowedSigners;
              };
              settings = lib.optionalAttrs (allowedSignersFile != null) {
                gpg.ssh.allowedSignersFile = allowedSignersFile;
              };
            };
          };
      };
  };
}
