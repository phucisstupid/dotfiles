{ den, ... }: {
  den.aspects.editor.default.zed-editor = {
    includes = [ den.aspects.editor.zed-editor ];
    homeManager.programs.zed-editor.defaultEditor = true;
  };

  den.aspects.editor.zed-editor.homeManager.programs.zed-editor = {
    enable = true;
    userSettings.telemetry = {
      diagnostics = false;
      metrics = false;
    };
  };
}
