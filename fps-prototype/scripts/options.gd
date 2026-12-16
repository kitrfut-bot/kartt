class_name Options
extends Control

signal closed

const UI := preload("res://scripts/game_ui.gd")
const DETAILS := [
	"Reduced resolution, minimal effects and no dynamic shadows.",
	"Balanced resolution and effects for everyday mobile play.",
	"Full resolution, smoother edges and detailed scenery.",
	"Cinematic tone mapping, full resolution and richer lighting.",
	"Maximum detail and 4× edge smoothing for high-end devices."
]
var _panel: Panel
var _pages: Array[Control] = []
var _tabs: Array[Button] = []
var _description: Label
var _return_to: Control
var _mute_notice: Label

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	UI.shade(self, Color("10110ee8"))
	_panel = UI.panel(UI.PANEL, UI.LINE)
	UI.place(self, _panel, -524, -283, 1048, 566, 0.5, 0.5)
	UI.place(_panel, UI.button("", close, false, 29, "back"), 32, 26, 64, 60)
	UI.place(_panel, UI.label("SETTINGS", 49, UI.DISPLAY), 117, 18, 500, 74)
	for i in 3:
		var tab := UI.button(["GRAPHICS", "AUDIO", "CONTROLS"][i], _select_tab.bind(i),
				false, 26, ["screen", "speaker", "pad"][i])
		_tabs.append(tab)
		UI.place(_panel, tab, 32 + i * 332, 110, 320, 62)
		var page := Control.new()
		UI.place(_panel, page, 32, 191, 984, 350)
		_pages.append(page)
	_mute_notice = UI.label("SOUND MUTED IN MAIN MENU", 20, UI.BOLD, UI.GOLD)
	UI.place(_panel, _mute_notice, 770, 32, 255, 49)
	_build_graphics()
	_slider(_pages[1], 0, "Music", "music_volume")
	_slider(_pages[1], 1, "Game effects", "effects_volume")
	_slider(_pages[1], 2, "Harbor ambience", "ambience_volume")
	_slider(_pages[2], 0, "Look sensitivity", "sensitivity", 0.3, 2.0)
	_slider(_pages[2], 1, "Camera shake", "shake")
	_slider(_pages[2], 2, "Field of view", "fov", 65, 95, 1)
	_select_tab(0)

func open(from: Control) -> void:
	_return_to = from
	from.hide()
	show()
	_tabs[0].grab_focus()
	_select_tab(0)

func close() -> void:
	Settings.save()
	hide()
	_return_to.show()
	closed.emit()

func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		close()

func _select_tab(index: int) -> void:
	_mute_notice.visible = index == 1 and Settings.muted
	for i in _pages.size():
		_pages[i].visible = i == index
		UI.decorate(_tabs[i], i == index)

func _build_graphics() -> void:
	var page := _pages[0]
	UI.place(page, UI.label("Quality preset", 25, UI.BODY), 0, 4, 340, 42)
	_description = UI.label(DETAILS[Settings.quality], 22, UI.BODY, UI.MUTED)
	UI.place(page, _description, 0, 133, 984, 46)
	_choices(Settings.PRESETS, Settings.quality, 55, func(i: int) -> void:
		Settings.quality = i
		_description.text = DETAILS[i]
		Settings.apply_graphics())
	UI.place(page, UI.panel(UI.LINE), 0, 195, 984, 1)
	UI.place(page, UI.label("Frame rate limit", 25, UI.BODY), 0, 211, 340, 42)
	var rates: Array[String] = []
	for fps in Settings.FRAME_LIMITS:
		rates.append("%d FPS" % fps)
	_choices(rates, Settings.FRAME_LIMITS.find(Settings.frame_limit), 268, func(i: int) -> void:
		Settings.frame_limit = Settings.FRAME_LIMITS[i]
		Settings.apply_graphics())

func _choices(values: Array, current: int, y: int, select: Callable) -> void:
	var width := 995.0 / values.size()
	var group := ButtonGroup.new()
	for i in values.size():
		var b := UI.button(values[i].to_upper(), select.bind(i), i == current)
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == current
		b.toggled.connect(func(active: bool) -> void: UI.decorate(b, active))
		UI.place(_pages[0], b, i * width, y, width - 11, 69)

func _slider(page: Control, index: int, title: String, key: String, low := 0.0, high := 1.0, step := 0.05) -> void:
	var y := index * 114
	UI.place(page, UI.label(title, 25, UI.BODY), 0, y + 10, 760, 42)
	var value := UI.label("", 28, UI.BOLD, UI.PAPER, HORIZONTAL_ALIGNMENT_RIGHT)
	UI.place(page, value, 860, y + 10, 120, 42)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value = Settings.get(key)
	var track := UI.box(UI.LINE)
	track.set_content_margin_all(4)
	slider.add_theme_stylebox_override("slider", track)
	for state in ["grabber_area", "grabber_area_highlight"]:
		slider.add_theme_stylebox_override(state, UI.box(UI.GOLD))
	for state in ["grabber", "grabber_highlight"]:
		slider.add_theme_icon_override(state, UI.icon("knob"))
	var format_value := func(v: float) -> String: return "%d°" % v if key == "fov" else "%d%%" % roundi(v * 100)
	value.text = format_value.call(slider.value)
	slider.value_changed.connect(func(v: float) -> void:
		Settings.set(key, v)
		value.text = format_value.call(v)
		if page == _pages[1]:
			Settings.audio_changed.emit()
		else:
			Settings.controls_changed.emit())
	UI.place(page, slider, 0, y + 48, 984, 60)
