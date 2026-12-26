_: {
  flake.modules.nixos.users =
    { config, ... }:
    {
      users.users.${config.host.primaryUser} = {
        isNormalUser = true;
        extraGroups = [
          "wheel"
          "video"
          "audio"
          "networkmanager"
          "i2c"
          "dialout"
          "input"
        ];
      };
    };

  flake.modules.nixos.userDirs =
    { config, pkgs, ... }:
    let
      user = config.host.primaryUser;
      inherit (config.users.users.${user}) home group;
    in
    {
      systemd.tmpfiles.rules = map (dir: "d ${home}/${dir} 0755 ${user} ${group} - -") (
        [ "git" ] ++ pkgs.stubbe.repoDirs ++ [ "docs" ]
      );
    };

  flake.modules.nixos.locale = _: {
    services.geoclue2.enable = true;
    environment.etc."xdg/autostart/geoclue-demo-agent.desktop".text = ''
      [Desktop Entry]
      Hidden=true
    '';
    services.automatic-timezoned.enable = true;

    i18n = {
      extraLocaleSettings = {
        LC_TIME = "en_GB.UTF-8";
      };
      supportedLocales = [ "all" ];
    };
  };
}
