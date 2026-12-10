{ den, ... }: {
  den.aspects.editor.default.helix = {
    includes = [ den.aspects.editor.helix ];
    homeManager.programs.helix.defaultEditor = true;
  };

  den.aspects.editor.helix.homeManager.programs.helix = {
    enable = true;
    settings.editor = {
      line-number = "relative";
      cursor-shape.insert = "bar";
    };
  };
}
