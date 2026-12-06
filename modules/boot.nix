{ inputs, ... }:
{
  flake.modules.nixos.boot =
    {
      config,
      lib,
      ...
    }:
    {
      boot = {
        loader = lib.mkIf config.host.installed {
          systemd-boot = {
            enable = true;
            # Disable the boot menu's text editor — anyone with physical access
            # could otherwise append `init=/bin/sh` and get a root shell with
            # no password.
            editor = false;
            configurationLimit = 2;
          };
          efi.canTouchEfiVariables = true;
        };
      };
    };

  flake.modules.nixos.secureBoot =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      imports = [ inputs.lanzaboote.nixosModules.lanzaboote ];

      config = lib.mkIf config.host.secureBoot {
        boot.loader.systemd-boot.enable = lib.mkForce false;

        boot.lanzaboote = {
          enable = true;
          pkiBundle = "/var/lib/sbctl";
        };

        environment.systemPackages = [ pkgs.sbctl ];
      };
    };
}
