extends RefCounted
## Applies the chosen graphics preset to every system.


static func apply(main) -> void:
	var config = main.config
	var p: Dictionary = config.preset()
	var viewport: Viewport = main.get_viewport()
	viewport.scaling_3d_scale = p.scale
	viewport.msaa_3d = Viewport.MSAA_2X if p.msaa else Viewport.MSAA_DISABLED
	main.day_night.sun.shadow_enabled = p.shadow > 0.0
	main.day_night.sun.directional_shadow_max_distance = maxf(p.shadow, 1.0)
	main.day_night.max_lights = p.lights
	main.day_night.fixed_hour = config.HOURS[config.time_mode]
	if main.day_night.fixed_hour >= 0.0:
		main.day_night.hour = main.day_night.fixed_hour
	main.day_night.apply()
	var view: float = p.view * config.distance
	main.camera_rig.camera.far = view + 200.0
	main.city.set_distances(view, p.detail * config.distance)
	main.materials.set_interiors(p.interiors)
	main.pedestrians.set_count(p.peds)
	main.traffic.set_count(p.cars)
	main.audio.set_volume(config.volume)
