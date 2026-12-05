_: {
  flake.modules.nixos.bluetooth = _: {
    hardware.bluetooth = {
      enable = true;
      settings.General.Experimental = true;
    };
  };
}
