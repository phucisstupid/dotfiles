{
  config,
  lib,
  pkgs,
}:
let
  lua = lib.generators.mkLuaInline;
  exec = command: "hl.dsp.exec_cmd(${lib.generators.toLua { } command})";
  terminal = config.home.sessionVariables.TERMINAL or (lib.getExe pkgs.ghostty);
  browser = config.home.sessionVariables.BROWSER or (lib.getExe pkgs.chromium);
  vicinae = lib.getExe config.programs.vicinae.package;
  grimblast = lib.getExe pkgs.grimblast;
  playerctl = lib.getExe pkgs.playerctl;
  brightnessctl = lib.getExe pkgs.brightnessctl;
  wpctl = lib.getExe' pkgs.wireplumber "wpctl";
  modKey = key: lua ''mod .. " + ${key}"'';
  bindArgs = key: action: extraArgs: {
    _args = [
      key
      (lua action)
    ]
    ++ extraArgs;
  };
  bindKey = key: action: bindArgs key action [ ];
  bindMod = key: bindKey (modKey key);
  bindKeyFlags =
    key: action: flags:
    bindArgs key action [ flags ];
  bindModFlags = key: bindKeyFlags (modKey key);
  terminalShortcut = key: bindMod key ''terminal_aware_shortcut("${key}")'';
  locked = {
    locked = true;
  };
  repeating = {
    repeating = true;
  };
  lockedRepeating = locked // repeating;
in
[
  # Applications
  (bindMod "Return" (exec terminal))
  (bindMod "SHIFT + Return" (exec browser))
  (bindMod "Space" (exec "${vicinae} toggle"))

  # Screenshots
  (bindKey "Print" (exec "${grimblast} --notify copy area"))
  (bindKey "SHIFT + Print" (exec "${grimblast} --notify copy output"))

  # Universal Shortcuts (Omarchy)
  (bindMod "A" ''send_shortcut_once("CTRL", "A")'')
  (terminalShortcut "C")
  (terminalShortcut "V")
  (bindMod "X" ''send_shortcut_once("CTRL", "X")'')
  (bindMod "Z" ''send_shortcut_once("CTRL", "Z")'')
  (bindMod "SHIFT + Z" ''send_shortcut_once("CTRL SHIFT", "Z")'')
  (terminalShortcut "T")
  (terminalShortcut "N")
  (bindMod "CTRL + V" (exec "${vicinae} deeplink vicinae://launch/clipboard/history"))

  # Audio & Media Controls
  (bindKeyFlags "XF86AudioRaiseVolume" (exec "${wpctl} set-volume @DEFAULT_AUDIO_SINK@ 5%+ -l 1.0")
    lockedRepeating
  )
  (bindKeyFlags "XF86AudioLowerVolume" (exec "${wpctl} set-volume @DEFAULT_AUDIO_SINK@ 5%-")
    lockedRepeating
  )
  (bindKeyFlags "XF86AudioMute" (exec "${wpctl} set-mute @DEFAULT_AUDIO_SINK@ toggle") locked)
  (bindKeyFlags "XF86AudioMicMute" (exec "${wpctl} set-mute @DEFAULT_AUDIO_SOURCE@ toggle") locked)
  (bindKeyFlags "XF86AudioPlay" (exec "${playerctl} play-pause") locked)
  (bindKeyFlags "XF86AudioStop" (exec "${playerctl} stop") locked)
  (bindKeyFlags "XF86AudioPrev" (exec "${playerctl} previous") locked)
  (bindKeyFlags "XF86AudioNext" (exec "${playerctl} next") locked)
  (bindMod "XF86AudioNext" (exec "${playerctl} position 5+"))

  # Brightness Controls
  (bindKeyFlags "XF86MonBrightnessUp" (exec "${brightnessctl} --class=backlight set +5%")
    lockedRepeating
  )
  (bindKeyFlags "XF86MonBrightnessDown" (exec "${brightnessctl} --class=backlight set 5%-")
    lockedRepeating
  )

  # Close Tab / Quit Window
  (terminalShortcut "W")
  (bindMod "Q" "hl.dsp.window.close()")

  # Column & Window Focus
  (bindMod "H" ''hl.dsp.layout("focus l")'')
  (bindMod "J" ''hl.dsp.layout("focus d")'')
  (bindMod "K" ''hl.dsp.layout("focus u")'')
  (bindMod "L" ''hl.dsp.layout("focus r")'')

  # Column & Window Movement
  (bindMod "SHIFT + H" ''hl.dsp.layout("swapcol l")'')
  (bindMod "SHIFT + J" ''hl.dsp.window.move({ direction = "down" })'')
  (bindMod "SHIFT + K" ''hl.dsp.window.move({ direction = "up" })'')
  (bindMod "SHIFT + L" ''hl.dsp.layout("swapcol r")'')

  # First / Last Column
  (bindMod "Home" "focus_edge_column(-1)")
  (bindMod "End" "focus_edge_column(1)")

  # Monitor Focus
  (bindMod "CTRL + H" ''hl.dsp.focus({ monitor = "l" })'')
  (bindMod "CTRL + J" ''hl.dsp.focus({ monitor = "d" })'')
  (bindMod "CTRL + K" ''hl.dsp.focus({ monitor = "u" })'')
  (bindMod "CTRL + L" ''hl.dsp.focus({ monitor = "r" })'')

  # Move Window to Monitor
  (bindMod "SHIFT + CTRL + H" ''hl.dsp.window.move({ monitor = "l", follow = true })'')
  (bindMod "SHIFT + CTRL + J" ''hl.dsp.window.move({ monitor = "d", follow = true })'')
  (bindMod "SHIFT + CTRL + K" ''hl.dsp.window.move({ monitor = "u", follow = true })'')
  (bindMod "SHIFT + CTRL + L" ''hl.dsp.window.move({ monitor = "r", follow = true })'')

  # Workspace Focus & Movement
  (bindMod "U" ''hl.dsp.focus({ workspace = "e+1" })'')
  (bindMod "I" ''hl.dsp.focus({ workspace = "e-1" })'')
  (bindMod "SHIFT + U" ''hl.dsp.window.move({ workspace = "e+1", follow = true })'')
  (bindMod "SHIFT + I" ''hl.dsp.window.move({ workspace = "e-1", follow = true })'')
  (bindMod "Tab" ''hl.dsp.focus({ workspace = "previous" })'')

  # Column Stack Management (Consume / Expel / Promote)
  (bindMod "BracketLeft" ''hl.dsp.layout("consume_or_expel prev")'')
  (bindMod "BracketRight" ''hl.dsp.layout("consume_or_expel next")'')
  (bindMod "Comma" ''hl.dsp.layout("consume")'')
  (bindMod "Period" ''hl.dsp.layout("promote")'')

  # Sizing, Preset Widths & Centering
  (bindMod "R" ''hl.dsp.layout("colresize +conf")'')
  (bindMod "SHIFT + R" ''hl.dsp.layout("colresize -conf")'')
  (bindMod "F" ''hl.dsp.layout("colresize 1.0")'')
  (bindMod "SHIFT + F" ''hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" })'')
  (bindMod "CTRL + C" ''hl.dsp.layout("fit active")'')
  (bindMod "SHIFT + C" ''hl.dsp.layout("fit visible")'')
  (bindModFlags "Minus" ''hl.dsp.layout("colresize -0.1")'' repeating)
  (bindModFlags "Equal" ''hl.dsp.layout("colresize +0.1")'' repeating)
  (bindModFlags "SHIFT + Minus" "hl.dsp.window.resize({ x = 0, y = -100, relative = true })"
    repeating
  )
  (bindModFlags "SHIFT + Equal" "hl.dsp.window.resize({ x = 0, y = 100, relative = true })" repeating)

  # Session & Power Controls
  (bindMod "SHIFT + E" "hl.dsp.exit()")
  (bindKey "CTRL + ALT + Delete" "hl.dsp.exit()")
  (bindModFlags "SHIFT + P" ''hl.dsp.dpms({ action = "toggle" })'' locked)
]
++ builtins.concatMap (n: [
  (bindMod n "focus_niri_workspace(${n})")
  (bindMod "SHIFT + ${n}" "move_to_niri_workspace(${n})")
]) (map toString (lib.range 1 9))
