_:
let
  home = {
    name = "Copenhagen";
    latitude = 55.6;
    longitude = 12.5;
  };

  loginScreen = accent: wallpaper: {
    styling.palette.primary = accent;

    modules.nightlight = {
      temperature = 4500;
      auto-schedule = true;
      location = home;
    };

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

      mailProviders = {
        kontainer = "outlook";
        gmail = "gmail";
      };

      mailAccounts = map (account: {
        inherit (account) id;
        provider = mailProviders.${account.id} or "generic";
      }) config.services.lys-mail.accounts;

      aiProvider = "opencode-go";
      aiTokenSecret = "opencode-api-token";

      storeAIKey = pkgs.stubbe.bashApp {
        name = "lys-shell-store-ai-key";
        runtimeInputs = [ pkgs.libsecret ];
        text = ''
          token=$(< ${lib.escapeShellArg config.sops.secrets.${aiTokenSecret}.path})
          printf '%s' "$token" | secret-tool store \
            --label=${lib.escapeShellArg "lys-shell AI: ${aiProvider}"} \
            xdg:schema dev.stubbe.lys.Launcher.AI \
            provider ${lib.escapeShellArg aiProvider}
        '';
      };
    in
    lib.mkIf config.features.lys {
      sops.secrets.${aiTokenSecret} = pkgs.stubbe.secret { name = aiTokenSecret; };

      systemd.user.services.lys-shell-ai-key = {
        Unit = {
          Description = "Store the launcher AI key from sops in the Secret Service for lys-shell";
          After = [ "sops-nix.service" ];
          Wants = [ "sops-nix.service" ];
          Before = [ "lys-shell.service" ];
        };
        Service = {
          Type = "oneshot";
          RemainAfterExit = true;
          ExecStart = lib.getExe storeAIKey;
        };
        Install.WantedBy = [ "lys-shell.service" ];
      };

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
          search.ai = {
            provider = aiProvider;
            providers.${aiProvider} = {
              type = "openai-compat";
              base-url = "https://opencode.ai/inference/go/openai/v1";
              default-model = "deepseek-v4.1-flash";
              models = [
                {
                  id = "deepseek-v4.1-flash";
                  context-limit = 1000000;
                  capabilities = [
                    "tools"
                    "vision"
                  ];
                }
              ];
            };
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
            middle-click = "lys-mail-client";
            accounts = mailAccounts;
          };

          nightlight.label-show = false;

          keybind-mode = {
            auto-hide = true;
            label-show = false;
          };
        };
      };
    };
}
