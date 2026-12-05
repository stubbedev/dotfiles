_: {
  flake.modules.nixos.graphics =
    {
      config,
      lib,
      ...
    }:
    let
      hasNvidia = config.host.graphicsNvidia;
    in
    {
      hardware.graphics = {
        enable = true;
        enable32Bit = true;
      };

      boot = {
        # nouveau is omitted deliberately; the kernel only binds whichever of
        # i915/amdgpu matches real hardware.
        initrd.kernelModules =
          if hasNvidia then
            [
              "nvidia"
              "nvidia_modeset"
              "nvidia_uvm"
              "nvidia_drm"
            ]
          else
            [
              "i915"
              "xe"
              "amdgpu"
            ];

        # The boot splash attaches to simpledrm's framebuffer, which is freed when the real
        # GPU driver loads, and then paints into nothing. simpledrm is CONFIG=y here,
        # so blacklistedKernelModules and module_blacklist= are both no-ops.
        kernelParams = [ "initcall_blacklist=simpledrm_platform_driver_init" ];
      };

      services.xserver.videoDrivers = lib.mkIf hasNvidia [ "nvidia" ];

      hardware.nvidia = lib.mkIf hasNvidia {
        open = true;
        package = config.boot.kernelPackages.nvidiaPackages.production;
      };
    };
}
