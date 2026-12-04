{ inputs, ... }:
{
  flake.modules.nixos.lysWm =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      imports = [ inputs.lys.nixosModules.lys-wm ];

      config = lib.mkIf config.stubbe.userFeatures.lysWm {
        programs.lys-wm = {
          enable = true;
          package = pkgs.lys-wm;
        };

        programs.lys-login.greeter = {
          enable = true;
          displayManager = "lys-login";
          compositorPackage = config.programs.lys-wm.package;
        };
      };
    };

  flake.modules.homeManager.lysWm =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      wireplumberHotplug = pkgs.stubbe.bashApp {
        name = "wireplumber-hotplug";
        runtimeInputs = with pkgs; [
          coreutils
          systemd
        ];
        text = builtins.readFile ../src/lys-wm/scripts/wireplumber.hotplug.sh;
      };

      bind = chord: action: { inherit chord action; };
      exec = command: "exec ${command}";
      launch = command: exec "app2unit -- ${command}";
      locked = chord: action: bind chord action // { flags = [ "locked" ]; };
      repeating = chord: action: bind chord action // { flags = [ "repeating" ]; };

      arrows = {
        Left = "left";
        Right = "right";
        Up = "up";
        Down = "down";
      };
      resizeStep = step: {
        Left = "-${toString step} 0";
        Right = "${toString step} 0";
        Up = "0 -${toString step}";
        Down = "0 ${toString step}";
      };

      workspaceBinds = lib.concatMap (
        i:
        let
          key = toString (lib.mod i 10);
        in
        [
          (bind "SUPER + ${key}" "workspace ${toString i}")
          (bind "SUPER + SHIFT + ${key}" "movetoworkspace ${toString i}")
        ]
      ) (lib.range 1 10);

      arrowBinds = lib.concatLists (
        lib.mapAttrsToList (key: dir: [
          (bind "SUPER + ${key}" "focus ${dir}")
          (bind "SUPER + SHIFT + ${key}" "move ${dir}")
          (repeating "SUPER + CTRL + ${key}" "resizeactive ${(resizeStep 50).${key}}")
        ]) arrows
      );

      mediaBinds = lib.mapAttrsToList (key: command: locked key (exec command)) {
        XF86AudioPlay = "lys-shell media play-pause";
        XF86AudioPrev = "lys-shell media previous";
        XF86AudioNext = "lys-shell media next";
        XF86AudioRaiseVolume = "lys-shell audio output-volume +5";
        XF86AudioLowerVolume = "lys-shell audio output-volume -5";
        XF86AudioMute = "lys-shell audio output-mute";
        XF86AudioMicMute = "lys-shell audio input-mute";
        XF86MonBrightnessUp = "lys-shell brightness +10";
        XF86MonBrightnessDown = "lys-shell brightness -10";
      };

      resizeSubmap = "resize_mode";

      outputDefaults = {
        vrr = "off";
      };

      settings = {
        env = {
          XDG_SESSION_DESKTOP = "lys-wm";
          GDK_BACKEND = "wayland";
          GTK_USE_PORTAL = "0";
          COLOR_SCHEME = "prefer-dark";
          ELECTRON_OZONE_PLATFORM_HINT = "auto";
          MOZ_ENABLE_WAYLAND = "1";
          TERMINAL = "ghostty";
          XCURSOR_THEME = pkgs.stubbe.theme.cursor;
          XCURSOR_SIZE = toString pkgs.stubbe.theme.cursorSize;
        }
        // lib.optionalAttrs config.host.graphicsNvidia {
          __GLX_VENDOR_LIBRARY_NAME = "nvidia";
          LIBVA_DRIVER_NAME = "nvidia";
          MOZ_DISABLE_RDD_SANDBOX = "1";
          NVD_BACKEND = "direct";
        };

        borders.active = "mauve";

        tearing = true;

        outputs = map (rule: outputDefaults // rule) [
          {
            match = "eDP-1";
            scale = 1.5;
          }
          {
            match = "desc:LG Electronics LG HDR WQHD 207NTXRAJ498";
            scale = 1;
          }
          {
            match = "desc:LG Electronics LG HDR 4K 0x00016261";
            scale = 1.5;
          }
          {
            match = "*";
            mode = "highres";
          }
        ];

        input = {
          keyboard = {
            layout = "us,dk,es";
            options = "grp:toggle";
          };
          touchpad = {
            accel_profile = "flat";
            tap = true;
            drag_lock = true;
            natural_scroll = false;
            disable_while_typing = false;
            middle_emulation = true;
            click_method = "clickfinger";
            scroll_method = "two_finger";
            scroll_factor = 1;
          };
        };

        gestures.pinch = [
          {
            fingers = 2;
            modifiers = "SUPER";
            direction = "both";
            drive = "zoom";
          }
        ];

        binds = [
          (bind "SUPER + Return" (launch "ghostty"))
          (bind "SUPER + SHIFT + E" (launch "lys-files"))
          (bind "SUPER + space" "global dev.stubbe.lys.shell:launcher")
          (bind "SUPER + SHIFT + space" (exec "lys-shell launcher -show run"))
          (bind "SUPER + CTRL + space" (exec "lys-shell launcher -show window"))
          (bind "SHIFT + Print" (exec "lys-shell screenshot output"))
          (bind "Print" (exec "lys-shell screenshot region"))
          (bind "SUPER + Print" (exec "lys-shell screenshot window"))
          (bind "SUPER + SHIFT + R" (exec "lys-shell recorder toggle"))
          (bind "SUPER + V" (
            exec ''lys-shell launcher -show clipboard && wtype -M ctrl v -m ctrl && notify-send "Pasted selection"''
          ))
          (bind "SUPER + C" (exec ''wl-copy "$(wl-paste -p)" && notify-send "Copied selection"''))
          (bind "SUPER + M" (launch "mail-open"))
          (bind "SUPER + SHIFT + Q" "kill")
          (bind "SUPER + F" "fullscreen")
          (bind "SUPER + T" "togglefloating")
          (bind "SUPER + Escape" (exec "lys-lock"))
          (bind "SUPER + mouse:272" "movewindow")
          (bind "SUPER + mouse:273" "resizewindow")
          (bind "SUPER + Delete" "exit")
          (bind "SUPER + mouse_down" "focus right")
          (bind "SUPER + bracketright" "focus right")
          (bind "SUPER + mouse_up" "focus left")
          (bind "SUPER + bracketleft" "focus left")
          (bind "SUPER + SHIFT + mouse_down" "workspace e+1")
          (bind "SUPER + SHIFT + bracketright" "workspace e+1")
          (bind "SUPER + Tab" "overview toggle")
          (bind "SUPER + SHIFT + mouse_up" "workspace e-1")
          (bind "SUPER + SHIFT + bracketleft" "workspace e-1")
          (bind "SUPER + SHIFT + Tab" "workspace e-1")
          (bind "SUPER + equal" "zoom in")
          (bind "SUPER + minus" "zoom out")
          (bind "SUPER + BackSpace" "zoom reset")
          (bind "SUPER + CTRL + mouse_up" "zoom in 1.1")
          (bind "SUPER + CTRL + mouse_down" "zoom out 1.1")
          (bind "SUPER + R" "submap ${resizeSubmap}")
        ]
        ++ arrowBinds
        ++ workspaceBinds
        ++ mediaBinds;

        submaps.${resizeSubmap} =
          lib.mapAttrsToList (key: step: repeating key "resizeactive ${step}") (resizeStep 10)
          ++ [
            (bind "Return" "submap reset")
            (bind "Escape" "submap reset")
          ];

        rules = [
          {
            app_id = "^steam$";
            float = true;
          }
          {
            app_id = "^steam$";
            title = "^Steam$";
            tile = true;
          }
          {
            app_id = "^steam$";
            title = "^Friends List$";
            tile = true;
            size = "400x900";
          }
          {
            app_id = "^steam_app_";
            tearing = true;
          }
        ];

        autostart = [
          "wl-clip-persist --clipboard regular"
        ];
      };

      sessionTarget = [ config.wayland.systemd.target ];
    in
    {
      imports = [ inputs.lys.homeModules.lys-wm ];

      config = lib.mkIf config.features.lysWm {
        programs.lys-wm = {
          enable = true;
          package = pkgs.lys-wm;
        };

        home.packages = with pkgs; [
          app2unit
          wl-clipboard
          wl-clip-persist
          wtype
          libnotify
        ];

        xdg.configFile."lys-wm/config.yaml".source = pkgs.stubbe.gen.yaml "lys-wm-config.yaml" settings;

        home.file.".profile" = lib.mkIf (config.host.platform == "nixos") {
          text = ". ${config.home.sessionVariablesPackage}/etc/profile.d/hm-session-vars.sh\n";
        };

        wayland.systemd.target = "lys-wm-session.target";

        services.hypridle = {
          enable = true;
          settings = {
            general = {
              lock_cmd = "lys-lock";
              # Lock before logind suspends (hypridle holds a sleep
              # delay-inhibitor), so wake lands on the lock screen instead of
              # flashing the session.
              before_sleep_cmd = "loginctl lock-session";
              # s2idle resume can leave DPMS off; force displays back on.
              after_sleep_cmd = "lys-wmctl dispatch dpms on";
            };
            listener = [
              {
                timeout = 300;
                on-timeout = "loginctl lock-session";
              }
              # Screens off shortly after the lock lands — a locked but lit panel
              # is pure battery drain. on-resume covers wiggle-the-mouse wakeups.
              {
                timeout = 330;
                on-timeout = "lys-wmctl dispatch dpms off";
                on-resume = "lys-wmctl dispatch dpms on";
              }
              # macOS-style idle sleep, battery only. On AC (docked included) the
              # machine stays up so SSH and long builds survive.
              {
                timeout = 900;
                on-timeout = "sh -c 'grep -qx 1 /sys/class/power_supply/AC/online || systemctl ${config.host.sleepVerb}'";
              }
            ];
          };
        };

        systemd.user.services = {
          wireplumber-hotplug = {
            Unit = {
              Description = "Restart WirePlumber when a display is plugged in, for its HDMI and DisplayPort audio";
              After = sessionTarget;
              PartOf = sessionTarget;
            };
            Install.WantedBy = sessionTarget;
            Service = {
              Type = "simple";
              ExecStart = lib.getExe wireplumberHotplug;
              Restart = "on-failure";
              RestartSec = "2s";
            };
          };

          hypridle = {
            Unit.Description = lib.mkForce "Hypridle idle daemon (lock, dpms, idle sleep)";
            Service = {
              Environment = [ "PATH=${config.stubbe.paths.nixBin}:${config.stubbe.paths.hostPath}" ];
              Restart = lib.mkForce "on-failure";
              RestartSec = lib.mkForce "2s";
            };
          };
        };

        stubbe.setup = {
          lysWmReload.script = lib.getExe (
            pkgs.stubbe.bashApp {
              name = "lys-wm-reload";
              text = ''
                shopt -s nullglob
                for sock in "/run/user/$(id -u)/lys-wm/"*.sock; do
                  if ! ${lib.getExe' pkgs.lys-wm "lys-wmctl"} --socket "$sock" reload; then
                    echo "lys-wm-reload: lys-wm at $sock kept its running config" >&2
                  fi
                done
              '';
            }
          );

        };
      };
    };
}
