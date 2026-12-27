_: {
  flake.modules.homeManager.radicle =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      keys = "${config.home.homeDirectory}/.radicle/keys";
    in
    lib.mkIf config.features.radicle {
      programs.radicle.settings.publicExplorer = "https://radicle.network/nodes/$host/$rid$path";

      services.radicle.node.enable = true;

      sops.secrets =
        lib.mapAttrs
          (
            name: file:
            pkgs.stubbe.secret {
              inherit name;
              path = "${keys}/${file}";
            }
          )
          {
            radicle-key = "radicle";
            radicle-key-pub = "radicle.pub";
          };

      systemd.user.services.radicle-node = {
        Unit = {
          Wants = [ "sops-nix.service" ];
          After = [ "sops-nix.service" ];
        };
        Service = {
          BindReadOnlyPaths = [
            (lib.replaceStrings [ "%r" ] [ "%t" ] config.sops.defaultSecretsMountPoint)
          ];
          Restart = lib.mkForce "on-failure";
        };
      };
    };
}
