_: {
  flake.modules.homeManager.keyring =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      items = config.stubbe.keyring;

      storeItems = pkgs.stubbe.bashApp {
        name = "keyring-store-secrets";
        runtimeInputs = [ pkgs.libsecret ];
        text = lib.concatMapStrings (item: ''
          secret=$(< ${lib.escapeShellArg config.sops.secrets.${item.secret}.path})
          printf '%s' "$secret" | secret-tool store --label=${lib.escapeShellArg item.label} ${
            lib.escapeShellArgs (
              lib.concatLists (
                lib.mapAttrsToList (name: value: [
                  name
                  value
                ]) item.attributes
              )
            )
          }
        '') items;
      };
    in
    {
      options.stubbe.keyring = lib.mkOption {
        type = lib.types.listOf (
          lib.types.submodule {
            options = {
              secret = lib.mkOption {
                type = lib.types.str;
                description = "The file under secrets/ that holds the value.";
              };
              label = lib.mkOption {
                type = lib.types.str;
                description = "What the keyring shows the item as.";
              };
              attributes = lib.mkOption {
                type = lib.types.attrsOf lib.types.str;
                description = "The attributes its reader looks the item up by.";
              };
            };
          }
        );
        default = [ ];
        description = "Secrets from sops that are stored in the Secret Service when the session starts.";
      };

      config = lib.mkIf (items != [ ]) {
        sops.secrets = lib.genAttrs (lib.unique (map (item: item.secret) items)) (
          name: pkgs.stubbe.secret { inherit name; }
        );

        systemd.user.services.keyring-secrets = {
          Unit = {
            Description = "Store secrets from sops in the Secret Service";
            After = [ "sops-nix.service" ];
            Wants = [ "sops-nix.service" ];
            Before = [
              "lys-accounts.service"
              "lys-mail.service"
              "lys-agentd.service"
            ];
          };
          Service = {
            Type = "oneshot";
            RemainAfterExit = true;
            ExecStart = lib.getExe storeItems;
          };
          Install.WantedBy = [ "graphical-session.target" ];
        };
      };
    };
}
