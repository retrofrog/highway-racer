class_name Display
## Full screen or window, resolution and graphics quality. Saved with the other settings.
##
## In full screen the picture always fills the monitor. The resolution is then how finely the 3D world is drawn:
## less than the monitor is faster and gets sharpened (FSR), more than the monitor is smoother. Text stays sharp.

const SIZES := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]
const NAMES := ["720p", "900p", "1080p", "1440p", "4K"]
const QUALITIES := ["LOW", "MEDIUM", "HIGH"]

static var full_screen := true
static var size := 2                 # Which of SIZES.
static var quality := 2              # Which of QUALITIES.
static var chosen := false            # You picked the quality yourself, so nothing changes it for you.
const REACH := [26, 40, 56]           # Pieces of road of 40 m that are shown.


static func load_settings() -> void:
	var file := ConfigFile.new()
	file.load(GameAudio.settings_path)
	# Tests and tools use their own settings file and keep the plain window.
	full_screen = bool(file.get_value("display", "full_screen", GameAudio.settings_path == "user://settings.cfg"))
	size = clampi(int(file.get_value("display", "size", _nearest(_screen().y))), 0, SIZES.size() - 1)
	quality = clampi(int(file.get_value("display", "quality", 2)), 0, 2)
	chosen = file.has_section_key("display", "quality")
	Hud.full = bool(file.get_value("display", "full_hud", false))


static func save_settings() -> void:
	var file := ConfigFile.new()
	file.load(GameAudio.settings_path)
	file.set_value("display", "full_screen", full_screen)
	file.set_value("display", "size", size)
	file.set_value("display", "quality", quality)
	file.set_value("display", "full_hud", Hud.full)
	file.save(GameAudio.settings_path)


static func apply(window: Window) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if full_screen:
		if window.mode != Window.MODE_FULLSCREEN:
			window.mode = Window.MODE_FULLSCREEN
		window.scaling_3d_scale = clampf(float(SIZES[size].y) / _screen().y, 0.25, 2.0)
	elif GameAudio.settings_path == "user://settings.cfg" or window.mode == Window.MODE_FULLSCREEN:
		window.mode = Window.MODE_WINDOWED
		var room := DisplayServer.screen_get_usable_rect(window.current_screen)
		var wanted: Vector2i = SIZES[size]
		# A window has to fit on the monitor, with its title bar.
		var fit := minf(1.0, minf(room.size.x / float(wanted.x), (room.size.y - 32) / float(wanted.y)))
		window.size = Vector2i(Vector2(wanted) * fit)
		window.position = room.position + (room.size - window.size) / 2 + Vector2i(0, 14)
		window.scaling_3d_scale = 1.0
	window.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if window.scaling_3d_scale < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR


static func apply_quality(window: Viewport, environment: Environment, sun: DirectionalLight3D) -> void:
	window.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_2X][quality]
	window.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if quality == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	environment.ssr_enabled = quality == 2
	sun.directional_shadow_max_distance = [70.0, 130.0, _far_shadow(sun)][quality]
	Cockpit.side_mirrors = quality > 0
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096][quality], true)


## What a choice is called on this monitor.
static func size_name(index: int) -> String:
	var text := "%d x %d  (%s)" % [SIZES[index].x, SIZES[index].y, NAMES[index]]
	return text + "  MONITOR" if SIZES[index] == _screen() else text


static func _far_shadow(sun: DirectionalLight3D) -> float:
	if not sun.has_meta("far"):
		sun.set_meta("far", sun.directional_shadow_max_distance)
	return sun.get_meta("far")


static func _screen() -> Vector2i:
	if DisplayServer.get_name() == "headless":
		return Vector2i(1920, 1080)
	return DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())


static func _nearest(height: int) -> int:
	var best := 0
	for i in SIZES.size():
		if absi(SIZES[i].y - height) < absi(SIZES[best].y - height):
			best = i
	return best
