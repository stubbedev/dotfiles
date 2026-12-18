_: {
  flake.modules.nixos.graphics = {
    hardware.graphics = {
      enable = true;
      enable32Bit = true;
    };

    boot = {
      initrd.kernelModules = [
        "i915"
        "xe"
        "amdgpu"
      ];

      # The boot splash attaches to simpledrm's framebuffer, which is freed when the real
      # GPU driver loads, and then paints into nothing. simpledrm is CONFIG=y here,
      # so blacklistedKernelModules and module_blacklist= are both no-ops.
      kernelParams = [ "initcall_blacklist=simpledrm_platform_driver_init" ];
    };
  };
}
