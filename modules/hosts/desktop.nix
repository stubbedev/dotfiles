{ config, ... }:
{
  configurations.nixos.desktop = {
    system = "x86_64-linux";
    module =
      { pkgs, ... }:
      {
        imports = builtins.attrValues config.flake.modules.nixos;

        networking.hostName = "stubbe-nixos";
        system.stateVersion = "26.05";

        host = {
          installed = true;
          # The phone is the only aarch64 machine, and it cannot compile its own
          # closure in any useful time. Emulating aarch64 here registers it with
          # binfmt_misc and adds it to the daemon's extra-platforms, which is what
          # lets the phone build remotely (modules/hosts/stubbe-phone.nix) when
          # CI has not cached its closure yet.
          emulatedSystems = [ "aarch64-linux" ];
        };

        hardware.amdgpu = {
          overdrive.enable = true;
          opencl.enable = true;
        };
        services.lact.enable = true;

        environment.systemPackages = [ pkgs.eden ];
      };
  };
}
