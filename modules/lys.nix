{ inputs, ... }:
{
  flake.modules.nixos.lys =
    { config, ... }:
    {
      imports = [ inputs.lys.nixosModules.lys ];

      programs.lys.enable = config.stubbe.userFeatures.lys;
    };

  flake.modules.homeManager.lys =
    { config, ... }:
    {
      imports = [
        inputs.lys.homeModules.lys
        inputs.lys.homeModules.lys-mcp
      ];

      programs.lys.enable = config.features.lys;
      programs.lys-mcp.enable = config.features.lys;
    };
}
