extends Control

func _ready() -> void:
	# Garante estado limpo ao voltar de uma partida (hit-stop/pausa pendentes).
	Engine.time_scale = 1.0
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	%TrainingButton.pressed.connect(_on_training_pressed)
	%WaveButton.pressed.connect(_on_wave_pressed)
	%QuitButton.pressed.connect(_on_quit_pressed)
	_add_difficulty_button()
	%TrainingButton.grab_focus()
	_update_records()

## Botão "Dificuldade: X" criado em código, logo abaixo do Modo Ondas.
func _add_difficulty_button() -> void:
	var wave_button: Button = %WaveButton
	var b := Button.new()
	b.name = "DifficultyButton"
	b.custom_minimum_size = wave_button.custom_minimum_size
	b.add_theme_font_size_override("font_size", wave_button.get_theme_font_size("font_size"))
	b.text = "Dificuldade: %s" % GameState.DIFFICULTY_NAMES[GameState.difficulty]
	b.pressed.connect(func():
		Audio.play("click")
		GameState.set_difficulty((GameState.difficulty + 1) % 3)
		b.text = "Dificuldade: %s" % GameState.DIFFICULTY_NAMES[GameState.difficulty])
	wave_button.add_sibling(b)

func _update_records() -> void:
	var label: Label = get_node_or_null("%RecordsLabel")
	if label:
		label.text = "Recorde: %d pontos · Onda %d" % [GameState.high_score, GameState.best_wave]

func _on_training_pressed() -> void:
	Audio.play("click")
	get_tree().change_scene_to_file("res://scenes/TrainingRange.tscn")

func _on_wave_pressed() -> void:
	Audio.play("click")
	get_tree().change_scene_to_file("res://scenes/WaveArena.tscn")

func _on_quit_pressed() -> void:
	Audio.play("click")
	get_tree().quit()
