_:
let
  providers = {
    konform.protocol = "gp";
  };

  secretName = provider: field: "vpn-${provider}-${field}";
in
{
  flake.modules.nixos.vpn =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    lib.mkIf config.stubbe.userFeatures.vpn {
      sops.secrets = lib.listToAttrs (
        lib.concatMap (
          provider:
          map
            (
              field:
              let
                name = secretName provider field;
              in
              lib.nameValuePair name (pkgs.stubbe.secret { inherit name; })
            )
            [
              "gateway"
              "username"
            ]
        ) (lib.attrNames providers)
      );

      programs.lys-shell.vpn.profiles = lib.mapAttrs (provider: profile: {
        inherit (profile) protocol;
        gatewayFile = config.sops.secrets.${secretName provider "gateway"}.path;
        usernameFile = config.sops.secrets.${secretName provider "username"}.path;
      }) providers;
    };
}
