extends Control

var _backdrop: Node3D = null
var _backdrop_camera: Camera3D = null

func _process(delta: float) -> void:
	if is_instance_valid(_backdrop_camera):
		_backdrop_camera.get_parent().rotate_y(delta * 0.04)

## Paisagem do cenário escolhido girando devagar atrás do menu.
func _build_backdrop() -> void:
	if is_instance_valid(_backdrop):
		remove_child(_backdrop)
		_backdrop.queue_free()
	_backdrop = Node3D.new()
	var ground := Node3D.new()
	ground.name = "Ground"
	var ground_mesh := MeshInstance3D.new()
	ground_mesh.name = "GroundMesh"
	var plane := PlaneMesh.new()
	plane.size = Vector2(160, 160)
	ground_mesh.mesh = plane
	ground_mesh.set_surface_override_material(0, StandardMaterial3D.new())
	ground.add_child(ground_mesh)
	_backdrop.add_child(ground)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, 40, 0)
	_backdrop.add_child(light)
	var forest: Node3D = load("res://scenes/environment/ForestScatter.tscn").instantiate()
	forest.clear_half_width = 8.0
	forest.clear_z_min = -8.0
	forest.clear_z_max = 8.0
	forest.tree_count = 90
	_backdrop.add_child(forest)
	var leaves := GPUParticles3D.new()
	leaves.set_script(load("res://scripts/LeafParticles.gd"))
	leaves.position.y = 6.0
	_backdrop.add_child(leaves)
	for i in range(6):
		var pillar: Node3D = load("res://scenes/environment/RuinPillar.tscn").instantiate()
		pillar.position = Vector3(9, 0, 0).rotated(Vector3.UP, i * TAU / 6.0)
		pillar.scale = Vector3.ONE * 1.8
		_backdrop.add_child(pillar)
	var env := WorldEnvironment.new()
	env.set_script(load("res://scripts/SceneAtmosphere.gd"))
	env.sun = light
	_backdrop.add_child(env)
	var pivot := Node3D.new()
	_backdrop_camera = Camera3D.new()
	_backdrop_camera.position = Vector3(0, 2.0, 5.0)
	_backdrop_camera.rotation_degrees.x = 4.0
	pivot.add_child(_backdrop_camera)
	_backdrop.add_child(pivot)
	add_child(_backdrop)
	_backdrop_camera.current = true

## Botões com fundo visível sobre a paisagem.
func _style_buttons() -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.12, 0.09, 0.07, 0.86)
	normal.border_color = Color(0.55, 0.42, 0.24)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(8)
	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = Color(0.3, 0.21, 0.12, 0.92)
	hover.border_color = Color(0.95, 0.78, 0.4)
	for b in $Center/Box.get_children():
		if b is Button:
			b.add_theme_stylebox_override("normal", normal)
			b.add_theme_stylebox_override("hover", hover)
			b.add_theme_stylebox_override("pressed", hover)

func _ready() -> void:
	# Garante estado limpo ao voltar de uma partida (hit-stop/pausa pendentes).
	Engine.time_scale = 1.0
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	%TrainingButton.pressed.connect(_on_training_pressed)
	%WaveButton.pressed.connect(_on_wave_pressed)
	%QuitButton.pressed.connect(_on_quit_pressed)
	_add_scenario_button()
	_add_difficulty_button()
	_style_buttons()
	$Background.color = Color(0.05, 0.04, 0.04, 0.42)
	_build_backdrop()
	# No navegador não há para onde sair.
	%QuitButton.visible = not OS.has_feature("web")
	if DisplayServer.is_touchscreen_available():
		$Hint.text = "Arraste na esquerda para andar e na direita para olhar. Segure ATIRAR e solte."
		$Hint.add_theme_font_size_override("font_size", 20)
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

## Botão "Cenário: X", vale para o treino e para as ondas.
func _add_scenario_button() -> void:
	var wave_button: Button = %WaveButton
	var b := Button.new()
	b.name = "ScenarioButton"
	b.custom_minimum_size = wave_button.custom_minimum_size
	b.add_theme_font_size_override("font_size", 20)
	b.text = "Cenário: %s" % GameState.SCENARIO_NAMES[GameState.scenario]
	b.pressed.connect(func():
		Audio.play("click")
		GameState.set_scenario(GameState.scenario + 1)
		_build_backdrop()
		b.text = "Cenário: %s" % GameState.SCENARIO_NAMES[GameState.scenario])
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
