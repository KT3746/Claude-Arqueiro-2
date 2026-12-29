extends CanvasLayer
## Entre uma onda e outra, o jogador escolhe 1 de 3 melhorias (valem até o fim
## da partida). Pausa o jogo enquanto está aberto. Escolhe com toque, clique ou 1/2/3.

signal chosen(id: String)

var _options: Array = []
var _open: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 5
	add_to_group("upgrade_menu")
	hide()

func is_open() -> bool:
	return _open

func open(wave: int) -> void:
	_options = GameState.pick_upgrades(3)
	if _options.is_empty():
		chosen.emit("")
		return
	for child in get_children():
		child.queue_free()
	_open = true
	show()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var touch := get_tree().get_first_node_in_group("touch_controls")
	if touch and touch.has_method("release_all"):
		touch.release_all()
	_build(wave)

func _build(wave: int) -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.04, 0.03, 0.72)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	center.add_child(box)
	box.add_child(_label("Onda %d limpa" % wave, 38, Color(0.95, 0.78, 0.4)))
	box.add_child(_label("Escolha uma melhoria para esta partida", 20, Color(0.86, 0.82, 0.72)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(row)
	for i in range(_options.size()):
		var id: String = _options[i]
		var data: Dictionary = GameState.UPGRADES[id]
		var level: int = GameState.upgrade_level(id)
		var b := Button.new()
		b.custom_minimum_size = Vector2(280, 210)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_font_size_override("font_size", 20)
		b.add_theme_stylebox_override("normal", _card(Color(0.2, 0.15, 0.1), Color(0.55, 0.42, 0.24)))
		b.add_theme_stylebox_override("hover", _card(Color(0.3, 0.22, 0.13), Color(0.95, 0.78, 0.4)))
		b.add_theme_stylebox_override("pressed", _card(Color(0.36, 0.26, 0.14), Color(0.95, 0.78, 0.4)))
		b.text = "%s\n\n%s\n\n%s" % [data.name, data.desc, "Nível %d de %d" % [level + 1, data.max]]
		b.pressed.connect(choose.bind(i))
		row.add_child(b)
		if i == 0:
			b.grab_focus.call_deferred()

func _card(fill: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(8)
	box.set_content_margin_all(14)
	return box

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func choose(index: int) -> void:
	if not _open or index < 0 or index >= _options.size():
		return
	var id: String = _options[index]
	_open = false
	hide()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	GameState.add_upgrade(id)
	Audio.play("bullseye", -4.0)
	chosen.emit(id)

func _input(event: InputEvent) -> void:
	if not _open or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var index: int = event.physical_keycode - KEY_1
	if index >= 0 and index < 3:
		get_viewport().set_input_as_handled()
		choose(index)
