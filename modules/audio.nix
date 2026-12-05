_: {
  flake.modules.nixos.audio = _: {
    services.pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
    };

    security.rtkit.enable = true;
  };

  flake.modules.homeManager.audio =
    {
      config,
      lib,
      ...
    }:
    lib.mkIf config.features.desktop {
      home.activation.reloadPipewire = lib.mkForce (
        lib.hm.dag.entryAfter [ "onFilesChange" ] ''
          if [[ -v PIPEWIRE_RELOAD ]]; then
            noteEcho "PipeWire config changed; it applies on the next login or after: systemctl --user restart pipewire"
            unset PIPEWIRE_RELOAD
          fi
        ''
      );

      # HM's pipewire module deploys these as SPA-JSON drop-ins under
      # pipewire.conf.d/ and wireplumber.conf.d/. Keys are flat and contain
      # dots ("monitor.alsa.rules"), so they must stay quoted: unquoted nix
      # attribute paths would nest them and the daemon would ignore the
      # fragment.
      services.pipewire = {
        enable = true;

        configs."12-default-clock-rate"."context.properties"."default.clock.allowed-rates" = [
          44100
          48000
          88200
          96000
        ];

        wireplumber = {
          enable = true;

          configs = {
            "50-enable-hdmi-audio" = {
              "monitor.alsa.rules" = [
                {
                  matches = [
                    { "node.name" = "~alsa_output.*hdmi*"; }
                    { "node.name" = "~alsa_output.*HDMI*"; }
                    { "node.name" = "~alsa_output.*DisplayPort*"; }
                    { "node.name" = "~alsa_output.*sof_sdw.HiFi__hw_sofsoundwire_[5-7]__sink"; }
                  ];
                  actions.update-props = {
                    "session.suspend-timeout-seconds" = 0;
                    "node.pause-on-idle" = false;
                    "api.alsa.headroom" = 8192;
                    "api.alsa.period-size" = 2048;
                  };
                }
              ];
              "wireplumber.profiles".main."monitor.alsa.reserve-device" = "disabled";
            };

            "51-alsa-usb-dock" = {
              "monitor.alsa.rules" = [
                {
                  matches = [ { "alsa.driver_name" = "snd_usb_audio"; } ];
                  actions.update-props = {
                    "api.alsa.period-size" = 4096;
                    "api.alsa.headroom" = 8192;
                    "api.alsa.disable-batch" = false;
                    "session.suspend-timeout-seconds" = 0;
                    "node.pause-on-idle" = false;
                    "api.alsa.use-chmap" = false;
                  };
                }
              ];
            };

            "52-sof-codec-idle" = {
              "monitor.alsa.rules" = [
                {
                  matches = [
                    { "node.name" = "~alsa_output.*sof_sdw.HiFi__Speaker__sink"; }
                    { "node.name" = "~alsa_output.*sof_sdw.HiFi__Headphones__sink"; }
                    { "node.name" = "~alsa_output.*sof_sdw.HiFi__hw_sofsoundwire_[0-4]__sink"; }
                  ];
                  actions.update-props = {
                    "session.suspend-timeout-seconds" = 600;
                  };
                }
              ];
            };

            "60-disable-bt-autoswitch"."wireplumber.settings"."bluetooth.autoswitch-to-headset-profile" = false;
          };
        };
      };
    };
}
