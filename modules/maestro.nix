{ inputs, ... }:
{
  flake.modules.homeManager.maestro =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      maestro = inputs.maestro.packages.${pkgs.stdenv.hostPlatform.system}.maestro;
    in
    lib.mkIf config.features.development {
      stubbe.zshCompletions._composer = "${lib.getExe' maestro "composer"} completion zsh";
    };
}
