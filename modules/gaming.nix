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

      environment.systemPackages = [
        pkgs.winetricks
        pkgs.pkgsCross.mingw-msvcrt-x86_64.stdenv.cc
      ];

      # PengVIn builds its FSR multi-frame generation shim against a hardcoded /usr/include.
      systemd.tmpfiles.rules =
        map (dir: "L+ /usr/include/${dir} - - - - ${pkgs.vulkan-headers}/include/${dir}")
          [
            "vulkan"
            "vk_video"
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
    in
    lib.mkIf (config.host.flakeAttr == "desktop") {
      home.packages = [ pengvin ];

      xdg.dataFile."PengVIn/pengvin-launch" = {
        source = "${pengvin}/bin/pengvin";
        force = true;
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
