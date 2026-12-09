let
  selfAuthorizedKey = "%h/.ssh/id_ed25519.pub";
in
{
  flake.modules.nixos.network =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      networking = {
        networkmanager = {
          enable = true;
          plugins = with pkgs; [ networkmanager-openconnect ];
          wifi.powersave = true;
        };
        firewall = {
          # Stealth: drop ICMP echo from non-LAN. Breaks ping diagnostics but
          # stops trivial host enumeration.
          allowPing = false;
        };
      };

      services.openssh = {
        enable = true;
        # mkDefault so the live ISO can override to "prohibit-password" —
        # root login over SSH is the only way to remote-debug a stuck install.
        settings = lib.mapAttrs (_: lib.mkDefault) pkgs.stubbe.sshdSettings;
        authorizedKeysFiles = lib.mkIf config.stubbe.userFeatures.openssh [ selfAuthorizedKey ];
      };

      # NM-wait-online blocks boot until any connection is up; on a desktop with
      # offline-friendly services that just adds 20s to every boot. Services
      # that genuinely need network use NetworkManager-online.target instead.
      systemd.services.NetworkManager-wait-online.enable = lib.mkForce false;
    };

  flake.modules.homeManager.network =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      onAndroid = config.host.platform == "android";

      sshHosts = lib.mapAttrs (
        name: host:
        {
          inherit (host) user;
          HostName = "${name}.${pkgs.stubbe.peerZone}";
          Port = host.port;
        }
        // lib.optionalAttrs onAndroid {
          ProxyCommand = "${lib.getExe' pkgs.srv "srv"} peer dial %h %p";
        }
      ) pkgs.stubbe.lanHosts;

      sshdDir = "${config.xdg.stateHome}/sshd";
      sshdHostKey = "${sshdDir}/ssh_host_ed25519_key";
      sshdConfig = pkgs.writeText "sshd_config" (
        lib.generators.toKeyValue
          {
            mkKeyValue =
              key: value: "${key} ${if lib.isBool value then lib.boolToYesNo value else toString value}";
          }
          (
            pkgs.stubbe.sshdSettings
            // {
              Port = pkgs.stubbe.lanHosts.${config.host.flakeAttr}.port;
              HostKey = sshdHostKey;
              PidFile = "none";
              AuthorizedKeysFile = ".ssh/authorized_keys ${selfAuthorizedKey}";
            }
          )
      );
      phoneSshd = onAndroid && config.features.openssh;

      inherit (pkgs.stubbe) wanSsh;
    in
    {
      sops.secrets.home-address = pkgs.stubbe.secret { name = "home-address"; };
      sops.templates."ssh-wan" = {
        content = ''
          Host ${wanSsh.alias}
            HostName ${config.sops.placeholder.home-address}
            Port ${toString wanSsh.port}
            User ${pkgs.stubbe.lanHosts.${wanSsh.host}.user}
        '';
        path = "${config.home.homeDirectory}/.ssh/wan";
      };

      # HM owns the file from here on: a hand-written ~/.ssh/config would
      # otherwise make activation refuse to clobber it.
      programs.ssh = {
        enable = true;
        # HM's legacy default block pins ControlMaster/ControlPath values that
        # nothing here uses; ssh's own defaults are what we run with.
        enableDefaultConfig = false;
        includes = [ config.sops.templates."ssh-wan".path ];
        settings = sshHosts // {
          "*".WarnWeakCrypto = "no-pq-kex";
        };
      };

      home = {
        file.".ssh/config".force = true;
        packages = lib.mkIf onAndroid [ pkgs.openssh ];
      };

      # The phone's sshd, which phix runs from this user unit as it runs every
      # other one; NixOS hosts get the system openssh above instead.
      systemd.user.services.sshd = lib.mkIf phoneSshd {
        Unit.Description = "OpenSSH server for the LAN hosts";
        Service = {
          ExecStartPre = lib.getExe (
            pkgs.stubbe.bashApp {
              name = "sshd-host-key";
              runtimeInputs = [
                pkgs.coreutils
                pkgs.openssh
              ];
              text = ''
                if [ ! -f ${lib.escapeShellArg sshdHostKey} ]; then
                  install -d -m 0700 ${lib.escapeShellArg sshdDir}
                  ssh-keygen -q -t ed25519 -N "" -f ${lib.escapeShellArg sshdHostKey}
                fi
              '';
            }
          );
          ExecStart = "${lib.getExe' pkgs.openssh "sshd"} -D -e -f ${sshdConfig}";
          Restart = "on-failure";
        };
        Install.WantedBy = [ "default.target" ];
      };

    };
}
