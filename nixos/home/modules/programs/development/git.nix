{
  config,
  lib,
  ...
}:
{
  options.custom.git = {
    defaultUser.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Configure default git user name, email, and GPG signing key.";
    };

    signingKey = lib.mkOption {
      type = lib.types.str;
      default = "A105BF23339D1DE6";
      description = "GPG signing key ID for git commits.";
    };
  };

  config = {
    programs.git = {
      enable = true;
      lfs.enable = true;
      settings = {
        user = lib.mkMerge [
          { useConfigOnly = true; }
          (lib.mkIf config.custom.git.defaultUser.enable {
            name = "Amirsalar Safaei";
            email = "amirs.s.g.o@gmail.com";
            signingkey = config.custom.git.signingKey;
          })
        ];
        commit.gpgsign = true;
        tag.gpgsign = true;
      };
    };

    programs.delta = {
      enable = true;
      options = {
        navigate = true;
        line-numbers = true;
        hyperlinks = true;
        tabs = 2;
      };
    };
  };
}
