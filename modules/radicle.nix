_: {
  flake.modules.homeManager.radicle =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      package = pkgs.radicle-node;
      bin = "${package}/bin";
    in
    lib.mkIf config.features.radicle {
      home = {
        packages = [ package ];

        # PengVIn looks in ~/.radicle/bin before PATH, so keep the curl
        # installer's copies from shadowing the packaged version.
        file = lib.listToAttrs (
          map
            (
              name:
              lib.nameValuePair ".radicle/bin/${name}" {
                source = "${bin}/${name}";
                force = true;
              }
            )
            [
              "rad"
              "git-remote-rad"
              "radicle-node"
            ]
        );
      };

      systemd.user.services.radicle-node = {
        Unit.Description = "Radicle node";
        Service = {
          Type = "simple";
          ExecStartPre = "-${lib.getExe' package "rad"} node stop";
          ExecStart = "${lib.getExe' package "radicle-node"} --force";
          Restart = "on-failure";
          RestartSec = 5;
        };
        Install.WantedBy = [ "default.target" ];
      };
    };
}
