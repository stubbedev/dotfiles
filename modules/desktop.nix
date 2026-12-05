{ inputs, lib, ... }:
let
  browserDesktopIds = {
    firefox = "firefox.desktop";
    chrome = "com.google.Chrome.desktop";
  };
  videoPlayer = "mpv.desktop";
  imageViewer = "imv.desktop";
  fileManager = "dev.stubbe.lys.files.desktop";

  browserHandlers =
    browser:
    lib.genAttrs [
      "x-scheme-handler/http"
      "x-scheme-handler/https"
      "x-scheme-handler/about"
      "x-scheme-handler/unknown"
      "text/html"
      "application/xhtml+xml"
    ] (_: browser);

  mimeDefaults =
    browser:
    let
      videoTypes = [
        "video/mp4"
        "video/x-matroska"
        "video/webm"
        "video/quicktime"
        "video/x-msvideo"
        "video/mpeg"
        "video/x-flv"
        "video/ogg"
        "video/3gpp"
        "video/3gpp2"
        "video/x-ms-wmv"
        "video/x-ms-asf"
        "video/x-m4v"
        "video/mp2t"
        "video/dv"
        "video/avi"
        "application/x-matroska"
      ];
      imageTypes = [
        "image/jpeg"
        "image/png"
        "image/gif"
        "image/webp"
        "image/avif"
        "image/tiff"
        "image/bmp"
        "image/heif"
        "image/heic"
        "image/jxl"
        "image/x-icon"
        "image/x-portable-pixmap"
        "image/x-portable-anymap"
      ];
    in
    browserHandlers browser
    // lib.genAttrs videoTypes (_: videoPlayer)
    // lib.genAttrs imageTypes (_: imageViewer);
in
{
  flake.modules.nixos.desktop =
    { config, ... }:
    {
      imports = [ inputs.lys.nixosModules.lys-files ];

      services.dbus.implementation = "broker";

      documentation.nixos.enable = false;

      xdg.mime.defaultApplications = mimeDefaults browserDesktopIds.${config.host.browser};

      programs.lys-files.enable = config.stubbe.userFeatures.desktop;
    };

  flake.modules.homeManager.desktop =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      imports = [
        inputs.lys.homeModules.lys-files
        inputs.lys.homeModules.lys-viewer
      ];

      config = lib.mkIf config.features.desktop {
        home.packages =
          with pkgs;
          [
            networkmanager-openconnect

            solaar

            ddcutil

            util-linux
            xdg-utils
          ]
          ++ lib.optionals config.features.slack [
            (pkgs.stubbe.wrapPackage {
              pkg = pkgs.slack;
              flags = [ "--disable-setuid-sandbox" ];
            })
          ];

        xdg.mimeApps = {
          enable = true;
          defaultApplications = browserHandlers browserDesktopIds.${config.host.browser} // {
            "x-scheme-handler/file" = fileManager;
          };
        };

        programs = {
          lys-files = {
            enable = true;
            defaultApplication = true;
          };
          lys-viewer = {
            enable = true;
            defaultApplication = true;
          };
        };
      };
    };
}
