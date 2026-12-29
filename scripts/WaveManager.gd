extends Node3D
## Gerencia as ondas de inimigos no Modo Ondas: sorteia pontos de spawn,
## aumenta a dificuldade a cada onda e avisa a UI/GameState do progresso.

signal wave_started(wave_number: int, enemy_count: int)
signal wave_cleared(wave_number: int)
signal all_enemies_defeated

@export var enemy_scene: PackedScene
@export var base_enemy_count: int = 3
@export var enemies_per_wave_increase: int = 1
@export var time_between_waves: float = 4.0
@export var spawn_stagger: float = 1.3
## Vida recuperada ao limpar uma onda.
const WAVE_CLEAR_HEAL := 20
## A cada tantas ondas aparece o Guardião.
const BOSS_EVERY := 5

var _spawn_points: Array[Node3D] = []
var _alive_enemies: int = 0
var _pending_spawns: int = 0
var _wave_active: bool = false
var _running: bool = false
var _boss_pending: bool = false
var _upgrade_menu: CanvasLayer = null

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
	_upgrade_menu = CanvasLayer.new()
	_upgrade_menu.set_script(preload("res://scripts/UpgradeMenu.gd"))
	add_child(_upgrade_menu)
	_upgrade_menu.chosen.connect(_on_upgrade_chosen)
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
	_boss_pending = is_boss_wave(GameState.current_wave)
	count = mini(count, 16) # além disso vira multidão, não desafio
	if _boss_pending:
		count = int(count * 0.5) + 1 # o chefe vem com menos companhia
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
	if _boss_pending:
		_boss_pending = false
		_configure_boss(enemy)
	else:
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
	var is_caster: bool = not is_colossus and not is_scout and wave >= 4 and randf() < 0.22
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
	elif is_caster:
		# Feiticeiro: fica de longe e lança esferas verdes.
		enemy.max_health = min(34 + (wave - 4) * 4, 90)
		enemy.move_speed = 2.2
		enemy.attack_damage = 10
		enemy.keep_distance = 11.0
		enemy.cast_interval = 2.8
		enemy.kill_bonus = 45
		enemy.tint = Color(0.5, 1.5, 0.9)
	else:
		enemy.max_health = min(40 + (wave - 1) * 4, 100)
		enemy.move_speed = min(2.4 + (wave - 1) * 0.12, 4.0)
	_apply_difficulty(enemy)

static func is_boss_wave(wave: int) -> bool:
	return wave > 0 and wave % BOSS_EVERY == 0

## Guardião das ruínas: chefe das ondas 5, 10, 15... Anda devagar, bate forte e
## lança três esferas em leque.
func _configure_boss(enemy: Node) -> void:
	var rank: int = int(GameState.current_wave / float(BOSS_EVERY))
	enemy.boss_name = "Guardião das Ruínas"
	enemy.max_health = 330 + (rank - 1) * 260
	enemy.move_speed = 1.9
	enemy.attack_damage = 20
	enemy.attack_range = 3.0
	enemy.cast_interval = 4.2
	enemy.cast_count = 3
	enemy.kill_bonus = 300
	enemy.scale = Vector3(2.3, 2.3, 2.3)
	enemy.tint = Color(2.6, 1.7, 0.5)
	_apply_difficulty(enemy)

## Dificuldade do menu: muda o dano e a velocidade de todos os tipos.
func _apply_difficulty(enemy: Node) -> void:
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
		get_tree().create_timer(2.1, false).timeout.connect(_offer_upgrade)

func _offer_upgrade() -> void:
	if _running and GameState.health > 0:
		_upgrade_menu.open(GameState.current_wave)

func _on_upgrade_chosen(_id: String) -> void:
	get_tree().create_timer(max(0.5, time_between_waves - 2.1), false).timeout.connect(_next_wave)
