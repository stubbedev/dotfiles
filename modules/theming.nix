_:
let
  fontPackages =
    pkgs: with pkgs; [
      nerd-fonts.jetbrains-mono
      inter
      ubuntu-sans
      ubuntu-classic
      font-awesome
      adwaita-fonts
      dejavu_fonts
      liberation_ttf
      corefonts
      noto-fonts
      noto-fonts-cjk-sans
      noto-fonts-color-emoji
    ];
in
{
  flake.modules.nixos.theming =
    { pkgs, ... }:
    {
      # The HM dconf module writes dconf keys (color-scheme). On NixOS
      # the dconf service must be enabled system-wide for those to apply —
      # otherwise activation errors with "dconf is not enabled".
      programs.dconf.enable = true;

      environment.sessionVariables = {
        XCURSOR_THEME = pkgs.stubbe.theme.cursor;
        XCURSOR_SIZE = toString pkgs.stubbe.theme.cursorSize;
      };

      fonts = {
        enableDefaultPackages = false;
        packages = fontPackages pkgs;
        fontconfig.enable = true;
      };

      environment.systemPackages = [ pkgs.vimix-cursors ];
    };

  flake.modules.homeManager.theming =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      theme = pkgs.stubbe.theme;
      sansFont = "Inter";
      monoFont = "JetBrainsMono Nerd Font";
      macFontStandIns = {
        ${sansFont} = [
          "-apple-system"
          "BlinkMacSystemFont"
          ".AppleSystemUIFont"
          "system-ui"
          "San Francisco"
          "SF Pro"
          "SF Pro Display"
          "SF Pro Text"
          "Helvetica Neue"
        ];
        ${monoFont} = [
          "ui-monospace"
          "SF Mono"
          "SFMono-Regular"
          "Menlo"
          "Monaco"
        ];
      };
      qtCtSettings = {
        Appearance = {
          color_scheme_path = "";
          custom_palette = false;
          icon_theme = theme.icon;
          standard_dialogs = "default";
          style = config.qt.style.name;
        };
        Interface = {
          activate_item_on_single_click = 1;
          buttonbox_layout = 0;
          cursor_flash_time = 1000;
          dialog_buttons_have_icons = 1;
          double_click_interval = 400;
          gui_effects = "@Invalid()";
          keyboard_scheme = 2;
          menus_have_icons = true;
          show_shortcuts_in_context_menus = true;
          stylesheets = "@Invalid()";
          toolbutton_style = 4;
          underline_shortcut = 1;
          wheel_scroll_lines = 3;
        };
      };
    in
    lib.mkIf config.features.theming {
      home.pointerCursor = {
        enable = true;
        name = theme.cursor;
        package = pkgs.vimix-cursors;
        size = theme.cursorSize;
      };

      gtk = {
        enable = true;

        font = {
          name = sansFont;
          size = 11;
          package = pkgs.inter;
        };

        theme = {
          name = theme.gtk;
          package = pkgs.catppuccin-gtk.override {
            variant = "mocha";
            accents = [ "mauve" ];
            size = "standard";
          };
        };

        iconTheme = {
          name = theme.icon;
          package = pkgs.tela-circle-icon-theme.override { colorVariants = [ "purple" ]; };
        };

        gtk3.extraConfig.gtk-application-prefer-dark-theme = 1;
        gtk4 = {
          theme = null;
          extraConfig.gtk-application-prefer-dark-theme = 1;
        };
      };

      qt = {
        enable = true;
        platformTheme = {
          name = "qtct";
          package = pkgs.qt6Packages.qt6ct;
        };
        style = {
          name = "kvantum";
          package = pkgs.qt6Packages.qtstyleplugin-kvantum;
        };

        qt6ctSettings = qtCtSettings;

        kvantum = {
          enable = true;
          themes = [ pkgs.catppuccin-kvantum ];
          settings.General.theme = theme.kvantum;
        };
      };

      # gtk-theme/icon-theme/cursor-theme are already written by the gtk module
      # above, which sets the same dconf keys — only what it does not cover
      # belongs here, or the definitions conflict.
      dconf.settings = {
        "org/gnome/desktop/interface".color-scheme = "prefer-dark";
      };

      fonts.fontconfig = {
        enable = true;
        defaultFonts = {
          sansSerif = [ sansFont ];
          monospace = [ monoFont ];
        };
        configFile.mac-font-stand-ins = {
          enable = true;
          text = ''
            <?xml version="1.0"?>
            <!DOCTYPE fontconfig SYSTEM "fonts.dtd">
            <fontconfig>
            ${
              lib.concatStrings (
                lib.mapAttrsToList (
                  standIn:
                  lib.concatMapStrings (macFamily: ''
                    <alias binding="strong">
                      <family>${lib.escapeXML macFamily}</family>
                      <prefer><family>${lib.escapeXML standIn}</family></prefer>
                    </alias>
                  '')
                ) macFontStandIns
              )
            }</fontconfig>
          '';
        };
      };

      home.packages =
        fontPackages pkgs
        ++ (with pkgs; [
          adwaita-icon-theme
          hicolor-icon-theme
        ]);
    };
}
