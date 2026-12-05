{ inputs, ... }:
{
  flake.modules.homeManager.treeman =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      treemanPkgs = inputs.treeman.packages.${pkgs.stdenv.hostPlatform.system};
    in
    lib.mkIf config.features.treeman {
      home.packages = [ treemanPkgs.treeman ];

      stubbe.zshCompletions._treeman = "${lib.getExe' treemanPkgs.treeman "treeman"} completion zsh";

      xdg.configFile."treeman/config.yaml" = {
        source = pkgs.stubbe.gen.yaml "treeman-config.yaml" {
          notifications.enabled = true;
          snapshots.cap_per_repo = 50;
          auto_fetch.interval_minutes = 30;
        };
      };

      systemd.user.services.treemand = {
        Unit.Description = "Treeman per-worktree DB orchestrator daemon";
        Install.WantedBy = [ "default.target" ];
        Service = {
          Type = "simple";
          ExecStart = "${lib.getExe' treemanPkgs.treeman "treemand"}";
          Restart = "on-failure";
          RestartSec = 2;
        };
      };
    };
}
