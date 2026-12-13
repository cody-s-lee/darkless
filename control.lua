-- Visual-only night lightening.
--
-- Vanilla night darkness is a color-LUT blend driven by surface.darkness. We never
-- touch daytime parameters or min_brightness (those have gameplay effects such as
-- solar power). Instead we write surface.brightness_visual_weights, which only
-- scales the rendered LUT by ((1 - w) + brightness * w). A negative w brightens
-- the night. A fixed w overshoots mid-dusk (the fade and the lift multiply into a
-- hump), so w is recomputed from the current darkness to hold a brightness floor.

local SETTING = "darkless-min-brightness"
-- Rendered brightness at full night relative to full day in vanilla (measured).
local VANILLA_NIGHT = 0.264

local function update(surface)
  local floor = settings.global[SETTING].value
  local d = surface.darkness
  local w = 0
  local dark_amount = d * (1 - surface.min_brightness) -- == 1 - brightness
  if dark_amount > 0.001 then
    local r = 1 - (1 - VANILLA_NIGHT) * d -- vanilla rendered brightness ratio
    if floor > r then
      w = (1 - floor / r) / dark_amount
    end
  end
  local cur = surface.brightness_visual_weights
  if math.abs(cur.r - w) > 0.001 then
    surface.brightness_visual_weights = { w, w, w }
  end
end

local function update_all()
  for _, surface in pairs(game.surfaces) do update(surface) end
end

local function reset_all()
  for _, surface in pairs(game.surfaces) do
    surface.brightness_visual_weights = { 0, 0, 0 }
  end
end

script.on_init(update_all)
script.on_configuration_changed(update_all)
script.on_nth_tick(10, update_all)
script.on_event(defines.events.on_runtime_mod_setting_changed, function(e)
  if e.setting == SETTING then update_all() end
end)

-- Debug: /darkless-sweep [prefix]  -> screenshots across dusk..midnight in
-- script-output/darkless/<prefix>_<daytime>.png, using the real update logic.
local N, START, STEP = 25, 0.2, 0.0125

commands.add_command("darkless-sweep", "[prefix] screenshot sweep of dusk to midnight", function(cmd)
  local player = game.get_player(cmd.player_index)
  if not player then return end
  storage.sweep = {
    prefix = (cmd.parameter and cmd.parameter ~= "") and cmd.parameter or "sweep",
    surface = player.surface.index, position = player.position,
    player = player.index, i = 0, phase = "set",
    orig_daytime = player.surface.daytime, orig_freeze = player.surface.freeze_daytime,
  }
end)

script.on_event(defines.events.on_tick, function()
  local s = storage.sweep
  if not s then return end
  local surface = game.get_surface(s.surface)
  if s.i >= N then
    surface.freeze_daytime = s.orig_freeze
    surface.daytime = s.orig_daytime
    game.print("darkless-sweep done")
    storage.sweep = nil
    return
  end
  local d = START + s.i * STEP
  if s.phase == "set" then
    surface.freeze_daytime = true
    surface.daytime = d
    s.phase = "shoot"
  else
    update(surface)
    game.take_screenshot{
      player = game.get_player(s.player), surface = surface, position = s.position,
      resolution = { 960, 540 }, zoom = 0.5, show_gui = false, show_entity_info = false,
      force_render = true, path = string.format("darkless/%s_%.4f.png", s.prefix, d),
    }
    s.i = s.i + 1
    s.phase = "set"
  end
end)
