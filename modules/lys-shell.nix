_:
let
  loginScreen = accent: wallpaper: {
    styling.palette.primary = accent;

    login = {
      background-mode = "image";
      background-image = wallpaper;
      date-format = "%A, %d %B %Y";
    };
  };
in
{
  flake.modules.nixos.lysShell =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    lib.mkIf config.stubbe.userFeatures.lys {
      programs.lys-login.greeter.settings =
        loginScreen pkgs.stubbe.withHash.mauve
          config.home-manager.users.${config.host.primaryUser}.stubbe.paths.wallpaper;
    };

  flake.modules.homeManager.lysShell =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      accent = pkgs.stubbe.withHash.mauve;

      loginScreenSettings = loginScreen accent config.stubbe.paths.wallpaper;

      home = {
        name = "Copenhagen";
        latitude = 55.6;
        longitude = 12.5;
      };

      mailProviders = {
        kontainer = "outlook";
        gmail = "gmail";
      };

      mailAccounts =
        map
          (account: {
            name = lib.toSentenceCase account.name;
            query = "folder:${account.name}/${account.folders.inbox} and tag:unread";
            provider = mailProviders.${account.name} or "generic";
          })
          (
            lib.sort (a: b: a.primary || (!b.primary && a.name < b.name)) (
              lib.filter (account: account.notmuch.enable) (lib.attrValues config.accounts.email.accounts)
            )
          );
    in
    lib.mkIf config.features.lys {
      programs.lys-shell.settings = lib.recursiveUpdate loginScreenSettings {
        idle.suspend-action = config.host.sleepVerb;

        bar = {
          inset-edge = "0px";
          inset-ends = "0px";
          rounding = "none";
          border-location = "none";
          padding = "2px";
          padding-ends = "4px";
          group-spacing = "2px";

          layout = [
            {
              monitor = "*";
              left = [
                "workspaces"
                "keybind-mode"
              ];
              center = [
                "clock"
                "mail"
                "idle-inhibit"
              ];
              right = [
                "keyboard-input"
                "recorder"
                "audio"
                "brightness"
              ]
              ++ lib.optional config.host.battery "battery"
              ++ [
                "network"
                "bluetooth"
                "nightlight"
                "power-profiles"
                "systray"
                "notifications"
                "power"
                "treeman"
              ];
            }
          ];
        };

        share-picker.default-page = "outputs";

        launcher = {
          inherit (config.stubbe.paths) terminal;
          matching = "fuzzy";
          sort = true;
          sorting-method = "fzf";
          drun = {
            match-fields = [
              "name"
              "generic"
              "keywords"
            ];
            show-actions = true;
          };
        };

        wallpaper = { inherit (config.stubbe.paths) wallpaper; };

        modules = {
          clock.format = "%Y-%m-%d %H:%M";

          keyboard-input.layout-alias-map = {
            "English (US)" = "EN";
            "Danish" = "DA";
            "Spanish" = "ES";
            "Spanish (Spain)" = "ES";
          };

          notifications.label = "never";

          bluetooth.label = "never";

          audio.right-click = "lys-shell audio input-mute";

          weather = {
            location = home;
            units = "metric";
          };

          recorder = {
            label-show = false;
            microphone = true;
            microphone-device = "alsa_input.usb-Creative_Technology_Ltd_Creative_Live__Cam_Sync_4K_SN0001-02.analog-stereo";
            webcam-device = "/dev/video0";
          };

          mail = {
            notify = true;
            notify-click = "mail-open thread:{{ thread }}";
            middle-click = "mail-open";
            accounts = mailAccounts;
          };

          nightlight = {
            temperature = 4500;
            auto-schedule = true;
            location = home;
            label-show = false;
          };

          keybind-mode = {
            auto-hide = true;
            label-show = false;
          };
        };
      };
    };
}
