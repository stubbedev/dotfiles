_: {
  flake.modules.homeManager.obscura =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    lib.mkIf config.features.browsers {
      home.packages = [ pkgs.obscura ];

      programs.mcp.servers.obscura = {
        command = lib.getExe pkgs.obscura;
        args = [ "mcp" ];
      };
    };
}
