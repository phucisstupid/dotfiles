lua:
let
  luaFunction = name: source: {
    inherit name;
    _var = lua source;
  };
in
{
  # Keep these in dependency order in the generated config.
  "01_send_shortcut_once" = luaFunction "send_shortcut_once" ''
    function(mods, key)
      return function()
        hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "down" }))

        hl.timer(function()
          hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "up" }))
        end, { timeout = 50, type = "oneshot" })
      end
    end
  '';

  "02_active_window_is_terminal" = luaFunction "active_window_is_terminal" ''
    function()
      local window = hl.get_active_window()
      for _, tag in ipairs(window and window.tags or {}) do
        if tag:gsub("%*$", "") == "terminal" then
          return true
        end
      end

      return false
    end
  '';

  "03_terminal_aware_shortcut" = luaFunction "terminal_aware_shortcut" ''
    function(key)
      return function()
        local mods = active_window_is_terminal() and "CTRL SHIFT" or "CTRL"
        send_shortcut_once(mods, key)()
      end
    end
  '';

  "04_niri_workspace_target" = luaFunction "niri_workspace_target" ''
    function(n)
      local ids = {}
      for _, ws in ipairs(hl.get_workspaces() or {}) do
        if ws.id and ws.id > 0 then
          local wins = hl.get_workspace_windows(ws)
          if wins and #wins > 0 then
            table.insert(ids, ws.id)
          end
        end
      end
      table.sort(ids)
      if n <= #ids then
        return ids[n]
      end
      return (ids[#ids] or 0) + 1
    end
  '';

  "05_focus_niri_workspace" = luaFunction "focus_niri_workspace" ''
    function(n)
      return function()
        hl.dispatch(hl.dsp.focus({ workspace = niri_workspace_target(n) }))
      end
    end
  '';

  "06_move_to_niri_workspace" = luaFunction "move_to_niri_workspace" ''
    function(n)
      return function()
        hl.dispatch(hl.dsp.window.move({ workspace = niri_workspace_target(n), follow = true }))
      end
    end
  '';

  "07_focus_edge_column" = luaFunction "focus_edge_column" ''
    function(direction)
      return function()
        local workspace = hl.get_active_special_workspace() or hl.get_active_workspace()
        if not workspace then
          return
        end

        local target, edge
        for _, window in ipairs(hl.get_workspace_windows(workspace)) do
          local layout = window.layout
          local column = layout and layout.column
          if column and not window.hidden then
            local index = direction * column.index
            if not edge or index > edge or (index == edge and window.active) then
              target, edge = window, index
            end
          end
        end

        if target then
          hl.dispatch(hl.dsp.focus({ window = target }))
        end
      end
    end
  '';
}
