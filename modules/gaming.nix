_: {
  flake.modules.nixos.gaming =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    lib.mkIf config.host.installed {
      programs.steam = {
        enable = true;
        remotePlay.openFirewall = true;
        dedicatedServer.openFirewall = true;
      };

      programs.gamemode.enable = true;

      environment.systemPackages = with pkgs; [
        mangohud
        winetricks
        r2modman
      ];
    };

  flake.modules.homeManager.gaming =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      home = config.home.homeDirectory;
      source = "${home}/git/work/Pengvin";
      installed = "${home}/.local/share/PengVIn/current/pengvin";
      launch = "${home}/.local/share/PengVIn/pengvin-launch";

      pengvin = pkgs.stubbe.bashApp {
        name = "pengvin";
        runtimeInputs = [ pkgs.rustup ];
        text = ''
          export RUSTUP_AUTO_INSTALL=0
          exec /run/current-system/sw/bin/nix develop '${source}' -c '${installed}' "$@"
        '';
      };

      desktopEntry = pkgs.writeText "pengvin.desktop" ''
        [Desktop Entry]
        Type=Application
        Name=PengVIn Launcher
        Comment=Set up and run the title
        Exec="${launch}" gui
        Icon=pengvin
        Categories=Game;
        StartupWMClass=pengvin
        Terminal=false
      '';

      titleEntry = pkgs.writeText "pengvin-title.desktop" ''
        [Desktop Entry]
        Type=Application
        Name=PengVIn Title
        Exec="${launch}" run
        Icon=pengvin-title
        NoDisplay=true
        StartupWMClass=pengvin-title
        Terminal=false
      '';

      shortcuts = pkgs.stubbe.bashApp {
        name = "pengvin-shortcuts";
        runtimeInputs = [ pkgs.coreutils ];
        text = ''
          applications="''${XDG_DATA_HOME:-$HOME/.local/share}/applications"

          install_entry() {
            local source=$1
            local target=$2
            if [[ ! -f $target ]] || ! cmp -s "$source" "$target"; then
              install -D -m 0644 "$source" "$target"
            fi
          }

          install_entry "${desktopEntry}" "$applications/pengvin.desktop"
          install_entry "${titleEntry}" "$applications/pengvin-title.desktop"
        '';
      };

      configFile = (pkgs.formats.toml { }).generate "pengvin-config.toml" {
        game = "${home}/Games/Grand Theft Auto VI/game";
        title = {
          console = "series-x";
          first_person = true;
        };
        graphics.preset = "series_x";
        display = {
          output = "2560x1440";
          fullscreen = true;
          refresh_slots = true;
          upscaler = "fsr4";
          upscaler_quality = "balanced";
          fsr4_model = "auto";
          fsr_sharpness = 0.1;
          frame_generation = "fsr";
          frame_generation_frames = 2;
          frame_generation_guard = true;
          fsr_paced = true;
          advanced_graphics = true;
          fast_shaders = true;
          perf_hud = "mini";
          load_ray_tracing = true;
          ray_tracing = "on";
          radiance_cache = true;
        };
        run = {
          precompile = "all";
          warm_objects = true;
        };
      };
    in
    lib.mkIf (config.host.flakeAttr == "desktop") {
      home.packages = [ pengvin ];

      xdg.dataFile."PengVIn/pengvin-launch" = {
        source = "${pengvin}/bin/pengvin";
        force = true;
      };

      stubbe.mutable.".config/PengVIn/config.toml" = {
        method = "copy";
        source = configFile;
      };

      stubbe.setup.pengvin-shortcuts.script = lib.getExe shortcuts;

      systemd.user.services.pengvin-shortcuts = {
        Unit = {
          Description = "Point PengVIn's desktop entries at the NixOS launcher wrapper";
          After = [ "graphical-session.target" ];
        };
        Service = {
          Type = "oneshot";
          ExecStart = lib.getExe shortcuts;
        };
      };

      systemd.user.paths.pengvin-shortcuts = {
        Unit.Description = "Watch PengVIn's desktop entries for rewrites by updates";
        Path.PathModified = [
          "${config.xdg.dataHome}/applications/pengvin.desktop"
          "${config.xdg.dataHome}/applications/pengvin-title.desktop"
        ];
        Install.WantedBy = [ "default.target" ];
      };
    };
}
