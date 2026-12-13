-- Night darkness is controlled by surface.min_brightness: the lowest brightness
-- the day/night cycle may reach. Vanilla is 0.15; 1.0 is "no night" (like nonight).

local function apply_to(surface)
  surface.min_brightness = settings.global["darkless-min-brightness"].value
end

local function apply_all()
  for _, surface in pairs(game.surfaces) do apply_to(surface) end
end

script.on_init(apply_all)
script.on_configuration_changed(apply_all)
script.on_event(defines.events.on_surface_created, function(e)
  apply_to(game.get_surface(e.surface_index))
end)
script.on_event(defines.events.on_runtime_mod_setting_changed, function(e)
  if e.setting == "darkless-min-brightness" then apply_all() end
end)
