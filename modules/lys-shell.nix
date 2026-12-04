{ inputs, ... }:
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
    {
      # Nesting this in lib.mkIf makes the upstream modules and their options vanish.
      imports = [
        inputs.lys.nixosModules.lys-shell
        inputs.lys.nixosModules.lys-login
      ];

      config =
        let
          enabled = config.stubbe.userFeatures.lysShell && config.stubbe.userFeatures.lysWm;
        in
        lib.mkIf enabled {
          programs.lys-shell = {
            enable = true;
            package = pkgs.lys-shell;
            systemd.enable = false;
            settingsApp.package = pkgs.lys-settings;
            portal.enable = true;
          };
          programs.lys-login = {
            enable = true;
            package = pkgs.lys-login;
            lock.enable = true;
            greeter.settings =
              loginScreen pkgs.stubbe.withHash.mauve
                config.home-manager.users.${config.host.primaryUser}.stubbe.paths.wallpaper;
          };
        };
    };

  flake.modules.homeManager.lysShell =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      enabled = config.features.lysShell && config.features.lysWm;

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
    {
      imports = [
        inputs.lys.homeModules.lys-shell
        inputs.lys.homeModules.lys-polkit
      ];

      config = lib.mkIf enabled {
        services.lys-polkit = {
          enable = true;
          package = pkgs.lys-polkit;
        };

        stubbe.zshCompletions._lys-shell = "${lib.getExe config.programs.lys-shell.package} completions zsh";

        xdg.configFile."autostart/nm-applet.desktop".text = ''
          [Desktop Entry]
          Type=Application
          Name=NetworkManager Applet
          Hidden=true
        '';

        xdg.configFile."lys-shell/config.yaml".force = true;

        programs.lys-shell = {
          enable = true;
          systemd.target = config.wayland.systemd.target;
          settings = lib.recursiveUpdate loginScreenSettings {
            # The upstream default pam-service `system-auth` does not exist on
            # NixOS, so a dedicated /etc/pam.d/lys-shell is provisioned instead.
            login.lock.pam-service = "lys-shell";

            idle.suspend-action = config.host.sleepVerb;

            bar = {
              inset-edge = "0px";
              inset-ends = "0px";
              rounding = "none";
              border-location = "none";
              padding = "2px";
              padding-ends = "4px";
              module-gap = "2px";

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

              notifications.label-show = false;

              # label-show is all-or-nothing: showing a connected device name
              # would also show "Disconnected".
              bluetooth.label-show = false;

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

              power.suspend-command = "systemctl ${config.host.sleepVerb}";

              keybind-mode = {
                auto-hide = true;
                label-show = false;
              };
            };
          };
        };

        xdg.dataFile."dbus-1/services/org.freedesktop.Notifications.service".source =
          (pkgs.formats.ini { }).generate "org.freedesktop.Notifications.service"
            {
              "D-BUS Service" = {
                Name = "org.freedesktop.Notifications";
                Exec = "${lib.getExe' pkgs.coreutils "false"}";
                SystemdService = "lys-shell.service";
              };
            };

      };
    };
}
