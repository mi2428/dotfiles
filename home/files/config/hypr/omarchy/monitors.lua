-- Three displays in one row, left to right:
-- eDP-1 (MBP panel) - DP-1 (LG ULTRAWIDE) - HDMI-A-1 (LG 4K, portrait).
-- Home Manager owns this file, so the internal panel's chosen logical width
-- lives in the state file omarchy-resolution-toggle writes.
local state_home = os.getenv("XDG_STATE_HOME")
if state_home == nil or state_home == "" then
  state_home = os.getenv("HOME") .. "/.local/state"
end
local logical_width = 2704
local width_file = io.open(state_home .. "/omarchy/monitors/mbp-width", "r")
if width_file then
  logical_width = tonumber(width_file:read("*a")) or logical_width
  width_file:close()
end
-- This scale needs fractional logical pixels, which Hyprland otherwise rejects.
hl.config({ debug = { disable_scale_checks = true } })
hl.monitor({ output = "eDP-1", mode = "3024x1964@120", position = "0x0", scale = 3024 / logical_width })

-- The ultrawide runs 1:1, and the 4K takes the 270 degree turn on its right.
local ultrawide_width = 5120
local ultrawide_x = logical_width
hl.monitor({ output = "DP-1", mode = "5120x2160@50", position = ultrawide_x .. "x0", scale = 1 })
hl.monitor({ output = "HDMI-A-1", mode = "3840x2160@60", position = (ultrawide_x + ultrawide_width) .. "x0", scale = 1.5, transform = 3 })
-- Restart existing GTK/XWayland apps to pick up this environment change.
hl.env("GDK_SCALE", "1")
