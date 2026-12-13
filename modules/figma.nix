{ inputs, ... }:
{
  flake.modules.homeManager.figma =
    { config, ... }:
    {
      imports = [ inputs.figma-linux.homeModules.default ];

      programs.figma-desktop.enable = config.features.figma;
    };
}
