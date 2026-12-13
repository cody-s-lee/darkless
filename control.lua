-- Visual-only night lightening.
--
-- Vanilla night darkness is a color-LUT blend. We never touch daytime parameters
-- or min_brightness (those have gameplay effects such as solar power). Instead we
-- write surface.brightness_visual_weights, which only scales the rendered LUT by
-- ((1 - w) + brightness * w), brightness being 1 - surface.darkness. A negative w
-- brightens the night. The weight is recomputed every few ticks so that rendered
-- brightness is max(vanilla, floor) instead of overshooting mid-dusk.

local SETTING = "darkless-min-brightness"

-- Measured on Nauvis (default daytime parameters): rendered brightness relative to
-- full day at full night.
local VANILLA_NIGHT = 0.288

-- Measured visual night depth (0 = day look, 1 = full night look) by daytime.
-- Ramps 0.20 -> 0.45 into night and 0.55 -> 0.80 out of it, a bit wider than the
-- gameplay dusk/dawn parameters.
local function visual_depth(t)
  if t <= 0.2 or t >= 0.8 then return 0 end
  if t < 0.45 then return (t - 0.2) / 0.25 end
  if t <= 0.55 then return 1 end
  return (0.8 - t) / 0.25
end

local function is_default_cycle(surface)
  local p = surface.daytime_parameters
  return surface.ticks_per_day > 0 and not surface.always_day
    and math.abs(p.dusk - 0.25) < 0.001 and math.abs(p.evening - 0.45) < 0.001
    and math.abs(p.morning - 0.55) < 0.001 and math.abs(p.dawn - 0.75) < 0.001
end

local function update(surface)
  local w = 0
  local darkness = surface.darkness
  -- Only surfaces with the default Nauvis cycle are calibrated; leave others alone.
  if darkness > 0.02 and is_default_cycle(surface) then
    local r = 1 - (1 - VANILLA_NIGHT) * visual_depth(surface.daytime)
    local floor = settings.global[SETTING].value
    if floor > r then
      w = (1 - floor / r) / darkness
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

script.on_init(update_all)
script.on_configuration_changed(update_all)
script.on_nth_tick(10, update_all)
script.on_event(defines.events.on_runtime_mod_setting_changed, function(e)
  if e.setting == SETTING then update_all() end
end)

-- Debug: /darkless-sweep [prefix]  -> screenshots across dusk..midnight in
-- script-output/darkless/<prefix>_<daytime>.png, using the real update logic.
local N = 25

commands.add_command("darkless-sweep", "[prefix] [start] [step] screenshot sweep of dusk to midnight", function(cmd)
  local player = game.get_player(cmd.player_index)
  if not player then return end
  local args = {}
  for a in (cmd.parameter or ""):gmatch("%S+") do args[#args + 1] = a end
  storage.sweep = {
    prefix = args[1] or "sweep",
    start = tonumber(args[2]) or 0.2, step = tonumber(args[3]) or 0.0125,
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
  local d = s.start + s.i * s.step
  if s.phase == "set" then
    surface.freeze_daytime = true
    surface.daytime = d
    s.phase = "shoot"
  else
    update(surface)
    local wv = surface.brightness_visual_weights
    helpers.write_file("darkless/" .. s.prefix .. "_log.txt", string.format("daytime=%.4f darkness=%.4f min_b=%.3f setting=%.2f weight=%.4f\n", surface.daytime, surface.darkness, surface.min_brightness, settings.global[SETTING].value, wv.r), true)
    game.take_screenshot{
      player = game.get_player(s.player), surface = surface, position = s.position,
      resolution = { 960, 540 }, zoom = 0.5, show_gui = false, show_entity_info = false,
      force_render = true, path = string.format("darkless/%s_%.4f.png", s.prefix, d),
    }
    s.i = s.i + 1
    s.phase = "set"
  end
end)
