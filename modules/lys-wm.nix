_: {
  flake.modules.homeManager.lysWm =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      bind = chord: action: { inherit chord action; };
      exec = command: "exec ${command}";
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
        XF86AudioPlay = "lysctl media toggle";
        XF86AudioPrev = "lysctl media previous";
        XF86AudioNext = "lysctl media next";
        XF86AudioRaiseVolume = "lysctl audio volume +5";
        XF86AudioLowerVolume = "lysctl audio volume -5";
        XF86AudioMute = "lysctl audio mute toggle";
        XF86AudioMicMute = "lysctl audio mute toggle --input";
        XF86MonBrightnessUp = "lysctl output brightness +10";
        XF86MonBrightnessDown = "lysctl output brightness -10";
      };

      resizeSubmap = "resize_mode";

      outputDefaults = {
        vrr = "fullscreen";
      };

      settings = {
        env = {
          GDK_BACKEND = "wayland";
          ELECTRON_OZONE_PLATFORM_HINT = "auto";
          TERMINAL = "ghostty";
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
          (bind "SUPER + Return" (exec "ghostty"))
          (bind "SUPER + SHIFT + E" (exec "lys-files"))
          (bind "SUPER + space" "global dev.stubbe.lys.shell:launcher")
          (bind "SUPER + SHIFT + space" (exec "lysctl launcher -show run"))
          (bind "SUPER + CTRL + space" (exec "lysctl launcher -show window"))
          (bind "SHIFT + Print" (exec "lysctl capture output"))
          (bind "Print" (exec "lysctl capture region"))
          (bind "SUPER + Print" (exec "lysctl capture window"))
          (bind "SUPER + SHIFT + R" (exec "lysctl capture toggle"))
          (bind "SUPER + V" (exec "lysctl launcher -show clipboard"))
          (bind "SUPER + C" "copyprimary")
          (bind "SUPER + M" (exec "lys-mail-client"))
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
      };
    in
    lib.mkIf config.features.lys {
      programs.lys-wm.settings = settings;

      home.packages = [ pkgs.wl-clipboard ];
    };
}
