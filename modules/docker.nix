let
  registryHost = "localhost:5000";

  daemonSettings = {
    features.containerd-snapshotter = true;
    insecure-registries = [ registryHost ];

    # Unrotated json-file logs are unbounded: a single chatty container once
    # left a 21G log behind. Cap them.
    log-driver = "json-file";
    log-opts = {
      max-size = "50m";
      max-file = "3";
    };

    builder.gc = {
      enabled = true;
      defaultMaxUsedSpace = "30GB";
      defaultMinFreeSpace = "50GB";
    };
  };
in
{
  flake.modules.nixos.docker =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    lib.mkIf config.stubbe.userFeatures.docker {
      virtualisation.docker = {
        enable = true;
        daemon.settings = daemonSettings;
        extraPackages = [ pkgs.openssh ];
        autoPrune = {
          enable = true;
          flags = [
            "--all"
            "--filter"
            "until=168h"
          ];
          randomizedDelaySec = "1h";
        };
      };

      networking.networkmanager.unmanaged = [
        "interface-name:docker0"
        "interface-name:br-*"
        "interface-name:veth*"
      ];

      users.users.${config.host.primaryUser}.extraGroups = [ "docker" ];
    };

  flake.modules.homeManager.docker =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      # Gated on the feature, so a host that has no engine (Android: no
      # socket, no systemd) does not get a client that can only talk to a
      # daemon it cannot run.
      home.packages = lib.mkIf config.features.docker [
        pkgs.docker
        pkgs.docker-compose
        pkgs.docker-sbx
        pkgs.lazydocker
      ];
    };
}
