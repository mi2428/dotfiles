-- Use Omarchy's input-language switcher instead of its terminal-prefix pass-through.
o.rebind("CTRL + SPACE", "Toggle Japanese input", "omarchy-input-method cycle")

-- Walker launcher on Super+Space; the full Omarchy menu stays on Super+Alt+Space.
o.rebind("SUPER + SPACE", "Launcher", "walker")
o.rebind("SUPER + ALT + SPACE", "Omarchy menu", { menu = "root" })

-- Hyprland 0.57.2 claims a modifier press that only partially matches a
-- modifier-only chord, so a lone Shift never reaches the client and shifted
-- typing can swallow the next key. auto_consuming keeps each chord working
-- while letting the partial match (Shift alone) through.
o.rebind("SHIFT + XF86MonBrightnessUp", "Brightness maximum", "omarchy-brightness-display 100%", { locked = true, repeating = true, auto_consuming = true })
o.rebind("SHIFT + XF86MonBrightnessDown", "Brightness minimum", "omarchy-brightness-display 1%", { locked = true, repeating = true, auto_consuming = true })
o.rebind("SHIFT + XF86AudioMute", "Switch audio output", "omarchy-audio-output-switch", { locked = true, auto_consuming = true })
o.rebind("SHIFT + XF86AudioPause", "Switch media source", "omarchy-audio-source-switch", { locked = true, auto_consuming = true })
o.rebind("SHIFT + XF86AudioPlay", "Switch media source", "omarchy-audio-source-switch", { locked = true, auto_consuming = true })

-- Skip the compositor's layer fade: Walker should appear and disappear instantly.
hl.layer_rule({ match = { namespace = "walker" }, no_anim = true, animation = "none" })

-- Disable launch shortcuts for the removed HEY web app.
hl.unbind("SUPER + SHIFT + C")
hl.unbind("SUPER + SHIFT + E")
hl.unbind("SUPER + SHIFT + ALT + E")

-- Keep screenshot shortcuts away from the number keys used for workspaces.
o.bind("SUPER + SHIFT + code:34", "Save full-screen screenshot", "omarchy-capture-screenshot fullscreen save")
o.bind("SUPER + SHIFT + code:35", "Save region screenshot", "omarchy-capture-screenshot region save")
o.bind("SUPER + CTRL + SHIFT + code:34", "Copy full-screen screenshot", "omarchy-capture-screenshot fullscreen copy")
o.bind("SUPER + CTRL + SHIFT + code:35", "Copy region screenshot", "omarchy-capture-screenshot region copy")

-- Use Omarchy's down/up pattern to avoid stuck synthetic keys.
local function send_key(mods, key)
  hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "down" }))
  hl.timer(function()
    hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "up" }))
  end, { timeout = 50, type = "oneshot" })
end

-- The semicolon/colon swap lives in the keyboard keymap (hypr/input.lua
-- input:kb_file, built from xkb/symbols/usquote). Doing it with synthetic keys
-- made Hyprland 0.57.2 drop the key typed right after the synthetic colon.

-- Preserve Omarchy's left Command actions; only right Command sends arrows.
-- Modified Command chords keep Omarchy's defaults.
local arrows = { H = "Left", J = "Down", K = "Up", L = "Right" }
local left_command = {
  H = function() send_key("SUPER", "H") end,
  J = hl.dsp.layout("togglesplit"),
  K = hl.dsp.exec_cmd("omarchy-menu-keybindings"),
  L = hl.dsp.exec_cmd("omarchy-hyprland-workspace-layout-toggle"),
}
local left_fired = {}
local keycodes = { [43] = "H", [44] = "J", [45] = "K", [46] = "L" }
hl.on("input.keyboard.key", function(code, _, state)
  if state == 0 and keycodes[code] then left_fired[keycodes[code]] = nil end
end)
for key, arrow in pairs(arrows) do
  o.rebind("SUPER + " .. key, "Right Command + " .. key .. " arrow", function()
    if hl.is_key_down("Super_R") then
      send_key("", arrow)
    elseif key == "H" or not left_fired[key] then
      -- Omarchy's actions must stay single-shot while arrows support key repeat.
      left_fired[key] = true
      hl.dispatch(left_command[key])
    end
  end, { repeating = true })
end
