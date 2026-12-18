extends Node3D
## Gerencia as ondas de inimigos no Modo Ondas: sorteia pontos de spawn,
## aumenta a dificuldade a cada onda e avisa a UI/GameState do progresso.

signal wave_started(wave_number: int, enemy_count: int)
signal wave_cleared(wave_number: int)
signal all_enemies_defeated

@export var enemy_scene: PackedScene
@export var base_enemy_count: int = 4
@export var enemies_per_wave_increase: int = 2
@export var time_between_waves: float = 4.0
@export var spawn_stagger: float = 0.6
## Vida recuperada ao limpar uma onda.
const WAVE_CLEAR_HEAL := 20

var _spawn_points: Array[Node3D] = []
var _alive_enemies: int = 0
var _pending_spawns: int = 0
var _wave_active: bool = false
var _running: bool = false

## Se true, começa a primeira onda sozinho ao carregar a cena (usado pela
## cena dedicada do Modo Ondas). A tela de menu pode desligar isso e chamar
## start() manualmente quando o jogador escolher o modo.
@export var auto_start: bool = true
@export var first_wave_delay: float = 2.0

func _ready() -> void:
	add_to_group("wave_manager")
	# Zera aqui e não só no start(): sem isso, ao reiniciar após morrer, a
	# vida fica em 0 durante o atraso da 1ª onda (HUD errado e pausa travada).
	GameState.reset_run()
	for child in get_children():
		if child is Marker3D:
			_spawn_points.append(child)
	if auto_start:
		get_tree().create_timer(first_wave_delay, false).timeout.connect(start)
	GameState.game_over.connect(stop)

func start() -> void:
	if _running:
		return
	_running = true
	_next_wave()

func stop() -> void:
	_running = false

func _next_wave() -> void:
	if not _running:
		return
	GameState.advance_wave()
	var count: int = base_enemy_count + (GameState.current_wave - 1) * enemies_per_wave_increase
	wave_started.emit(GameState.current_wave, count)
	Audio.play("wave_start")
	_wave_active = true
	_spawn_wave(count)

func _spawn_wave(count: int) -> void:
	_pending_spawns = count
	for i in range(count):
		if not _running:
			return
		var delay: float = i * spawn_stagger
		get_tree().create_timer(delay, false).timeout.connect(_spawn_one)

func _spawn_one() -> void:
	_pending_spawns = max(0, _pending_spawns - 1)
	if not _running or _spawn_points.is_empty() or not enemy_scene:
		return
	var point: Node3D = _spawn_points[randi() % _spawn_points.size()]
	var enemy := enemy_scene.instantiate()
	_configure_enemy(enemy)
	get_tree().current_scene.add_child(enemy)
	enemy.global_position = point.global_position
	enemy.died.connect(_on_enemy_died)
	_alive_enemies += 1

## Deixa os espectros mais fortes/rápidos a cada onda. A partir da 3ª onda
## pode vir um "batedor" — menor, mais fraco, mas bem mais rápido — e a partir
## da 5ª um "colosso": enorme, lento, aguenta muitas flechas e bate forte.
func _configure_enemy(enemy: Node) -> void:
	var wave: int = GameState.current_wave
	var roll: float = randf()
	var is_colossus: bool = wave >= 5 and roll < 0.12 + min(wave - 5, 5) * 0.02
	var is_scout: bool = not is_colossus and wave >= 3 and randf() < 0.3
	if is_colossus:
		enemy.max_health = 160 + (wave - 5) * 15
		enemy.move_speed = 1.6
		enemy.attack_damage = 18
		enemy.attack_range = 2.4
		enemy.kill_bonus = 80
		enemy.scale = Vector3(1.6, 1.6, 1.6)
		enemy.tint = Color(1.0, 0.5, 0.45)
	elif is_scout:
		enemy.max_health = 18
		enemy.move_speed = 4.2
		enemy.kill_bonus = 20
		enemy.scale = Vector3(0.72, 0.72, 0.72)
	else:
		enemy.max_health = min(40 + (wave - 1) * 4, 100)
		enemy.move_speed = min(2.4 + (wave - 1) * 0.12, 4.0)
	# Dificuldade do menu: muda o dano e a velocidade de todos os tipos.
	var d: int = GameState.difficulty
	enemy.attack_damage = int(round(enemy.attack_damage * GameState.DIFFICULTY_DAMAGE[d]))
	enemy.move_speed *= GameState.DIFFICULTY_SPEED[d]

func _on_enemy_died() -> void:
	_alive_enemies -= 1
	if _alive_enemies <= 0 and _pending_spawns <= 0 and _wave_active:
		_wave_active = false
		wave_cleared.emit(GameState.current_wave)
		if GameState.health <= 0:
			return
		# Respiro entre ondas: recupera um pouco de vida (sem passar do máximo).
		GameState.heal(WAVE_CLEAR_HEAL)
		get_tree().create_timer(time_between_waves, false).timeout.connect(_next_wave)
