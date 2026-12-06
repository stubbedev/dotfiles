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
      imports = [ inputs.lys.homeModules.lys ];

      programs.lys.enable = config.features.lys;
    };
}
