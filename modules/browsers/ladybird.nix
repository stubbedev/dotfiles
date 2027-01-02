_: {
  flake.modules.nixos.ladybird =
    { config, lib, ... }:
    lib.mkIf config.stubbe.userFeatures.browsers {
      programs.ladybird.enable = true;
    };
}
