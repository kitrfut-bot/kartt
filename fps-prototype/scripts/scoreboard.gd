extends Control
## Shared round and match results. The caller supplies the stats and MVP selection.

const UI := preload("res://scripts/game_ui.gd")
const BLUE := Color("8db8d3")
const RED := Color("eb7961")
const COLUMNS := ["kills", "knocks", "headshots", "damage"]
const WIDTH := 920
const ROW := 44

var title: Label
var subtitle: Label
var _lines := Control.new()
var _blue_score: Label
var _red_score: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_CENTER)
	var header := UI.panel(UI.PANEL)
	UI.place(self, header, 0, 0, WIDTH, 110)
	title = UI.label("", 62, UI.DISPLAY)
	UI.place(header, title, 24, 0, 540, 72)
	subtitle = UI.label("", 20, UI.BOLD, UI.MUTED)
	UI.place(header, subtitle, 28, 68, 570, 30)
	_blue_score = UI.label("", 62, UI.DISPLAY, BLUE, HORIZONTAL_ALIGNMENT_RIGHT)
	_red_score = UI.label("", 62, UI.DISPLAY, RED)
	UI.place(header, UI.label("BLUE", 22, UI.BOLD, BLUE), 615, 0, 52, 110)
	UI.place(header, _blue_score, 670, 0, 62, 105)
	UI.place(header, UI.label(":", 40, UI.DISPLAY, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER), 732, -4, 38, 108)
	UI.place(header, _red_score, 770, 0, 62, 105)
	UI.place(header, UI.label("RED", 22, UI.BOLD, RED), 850, 0, 44, 110)
	UI.place(header, UI.panel(BLUE), 598, 106, 153, 4)
	UI.place(header, UI.panel(RED), 751, 106, 153, 4)
	UI.place(self, _lines, 0, 110, WIDTH, 0)

func present(result: String, tint: Color, detail: String, blue: int, red: int,
		rows: Array[Dictionary], footer_height := 0) -> void:
	title.text = result
	title.add_theme_color_override("font_color", tint)
	subtitle.text = detail
	_blue_score.text = str(blue)
	_red_score.text = str(red)
	for child in _lines.get_children():
		child.free()
	var y := 0
	if not rows.is_empty():
		var heading := UI.panel(UI.INK)
		UI.place(_lines, heading, 0, 0, WIDTH, 38)
		UI.place(heading, UI.label("SQUAD", 18, UI.BOLD, UI.MUTED), 24, 0, 78, 38)
		UI.place(heading, UI.label("PLAYER", 18, UI.BOLD, UI.MUTED), 114, 0, 180, 38)
		_stats(heading, {}, 38)
		y = 38
		for team in [0, 1]:
			if team == 1:
				y += 8
			for entry in rows:
				if entry.team == team:
					_add_row(entry, y)
					y += ROW
	size = Vector2(WIDTH, 110 + y + footer_height)
	position = (get_parent().size - size) * 0.5

func _stats(parent: Control, entry: Dictionary, height: int) -> void:
	var header := entry.is_empty()
	for i in COLUMNS.size():
		var key: String = COLUMNS[i]
		var text := key.to_upper() if header else str(entry[key])
		var stat := UI.label(text, 18 if header else 24, UI.BOLD, UI.MUTED if header else UI.PAPER,
				HORIZONTAL_ALIGNMENT_CENTER)
		UI.place(parent, stat, 420 + i * 122, 0, 122, height)

func _add_row(entry: Dictionary, y: int) -> void:
	var blue: bool = entry.team == 0
	var tint := BLUE if blue else RED
	var line := UI.panel(UI.PANEL.lerp(tint, 0.13))
	UI.place(_lines, line, 0, y, WIDTH, ROW - 2)
	UI.place(line, UI.panel(tint), 0, 0, 5, ROW - 2)
	UI.place(line, UI.label("BLUE" if blue else "RED", 18, UI.BOLD, tint), 24, 0, 72, ROW - 2)
	var player := UI.label(entry.name, 21, UI.BODY, UI.GOLD if entry.mvp else UI.PAPER)
	player.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UI.place(line, player, 114, 0, 204 if entry.mvp else 300, ROW - 2)
	if entry.mvp:
		var badge := UI.panel(UI.GOLD)
		UI.place(line, badge, 330, 7, 76, 28)
		UI.place(badge, UI.symbol("cup", UI.INK), 7, 4, 20, 20)
		UI.place(badge, UI.label("MVP", 19, UI.DISPLAY, UI.INK), 33, 0, 42, 27)
	_stats(line, entry, ROW - 2)
