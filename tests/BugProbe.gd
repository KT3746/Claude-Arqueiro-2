extends Node
## Sonda de bugs: exercita caminhos do jogo e relata o que está errado.
## Roda com: godot4 --headless tests/BugProbe.tscn

var _game_over_count: int = 0
var _failures: Array[String] = []
var _passes: Array[String] = []

func _ready() -> void:
	await get_tree().process_frame
	_test_game_over_spam()
	_test_new_record_logic()
	_test_save_api()
	await _test_touch_joystick_release()
	await _test_arrow_lifetime()
	_test_world_bounds()
	_test_accuracy_with_kills()
	_test_colossus_waves()
	_test_heal_cap()
	_test_difficulty()
	_test_upgrades()
	_test_boss()
	await _test_fast_arrow()
	await _test_orb()
	await _test_upgrade_menu()
	_report()

func _check(ok: bool, name: String, detail: String = "") -> void:
	if ok:
		_passes.append(name)
	else:
		_failures.append("%s%s" % [name, (" — " + detail) if detail else ""])

# 1. game_over deve ser emitido UMA vez só, não a cada ataque depois de morto
func _test_game_over_spam() -> void:
	GameState.reset_run()
	GameState.game_over.connect(func(): _game_over_count += 1)
	for i in range(20):
		GameState.take_damage(10)
	_check(_game_over_count == 1, "game_over emitido 1x",
		"foi emitido %d vezes (spam depois da morte)" % _game_over_count)

# 2. Cenário real: recorde anterior 500, jogador faz 100 nesta run.
#    Não pode dizer "Novo Recorde".
func _test_new_record_logic() -> void:
	GameState.high_score = 500
	GameState.best_wave = 3
	GameState.reset_run()
	var previous_high: int = 500
	for i in range(5):
		GameState.register_hit(20)
	var run_score: int = GameState.score
	# a lógica que o HUD usa hoje:
	var hud_says_record: bool = run_score >= GameState.high_score and run_score > 0
	var really_is_record: bool = run_score > previous_high
	_check(hud_says_record == really_is_record, "detecção de recorde correta",
		"placar da run=%d, recorde anterior=%d, mas o HUD diria recorde=%s" % [run_score, previous_high, hud_says_record])

# 3. salvar precisa ser controlado, não a cada acerto
func _test_save_api() -> void:
	_check(GameState.has_method("flush_save"), "salvamento controlado (flush_save)",
		"GameState grava em disco a cada acerto que bate recorde (trava no navegador)")

# 4. soltar o analógico no celular deve parar o personagem
func _test_touch_joystick_release() -> void:
	var tc = load("res://scenes/ui/TouchControls.tscn").instantiate()
	add_child(tc)
	await get_tree().process_frame
	tc._touch_start(0, Vector2(100, 400))
	tc._touch_drag(0, Vector2(100, 300), Vector2(0, -100))
	tc._process(0.016)
	var pressed_while_held: bool = Input.is_action_pressed("move_forward")
	tc._touch_end(0)
	tc._process(0.016)
	var still_pressed: bool = Input.is_action_pressed("move_forward")
	_check(pressed_while_held, "analógico move enquanto segurado")
	_check(not still_pressed, "analógico PARA ao soltar o dedo",
		"move_forward continua pressionado — no celular o personagem anda sozinho pra sempre")
	Input.action_release("move_forward")
	tc.queue_free()

# 5. flecha que erra tudo precisa sumir sozinha
func _test_arrow_lifetime() -> void:
	var arrow = load("res://scenes/entities/Arrow.tscn").instantiate()
	add_child(arrow)
	await get_tree().process_frame
	var has_lifetime := false
	for prop in arrow.get_property_list():
		if prop.name == "max_lifetime":
			has_lifetime = true
	_check(has_lifetime, "flecha tem tempo de vida máximo",
		"flecha que erra tudo e cai do mapa nunca é liberada (vazamento de corpos físicos)")
	arrow.queue_free()

# 6. as arenas precisam de barreira em volta (senão o jogador cai no vazio)
func _test_world_bounds() -> void:
	for scene_path in ["res://scenes/TrainingRange.tscn", "res://scenes/WaveArena.tscn"]:
		var packed: PackedScene = load(scene_path)
		var state := packed.get_state()
		var wall_count := 0
		for i in range(state.get_node_count()):
			var n: String = str(state.get_node_name(i))
			if n.begins_with("Wall") or n.begins_with("Bound"):
				wall_count += 1
		_check(wall_count >= 4, "%s tem barreira completa" % scene_path.get_file(),
			"só %d parede(s) — dá pra andar pra fora do mapa e cair pra sempre" % wall_count)

# 7. Flecha que abate um espectro conta UM acerto (o bônus de abate não é outra flecha)
func _test_accuracy_with_kills() -> void:
	GameState.reset_run()
	for i in range(2):
		GameState.register_shot()
		GameState.register_hit(20, "Acerto")
		GameState.register_hit(30, "Abatido", false)
	var acc: float = GameState.get_accuracy()
	_check(acc <= 100.0 and GameState.arrows_hit == 2, "precisão não passa de 100% com abates",
		"2 flechas, %d acertos contados, precisão %.0f%%" % [GameState.arrows_hit, acc])
	GameState.reset_run()

# 8. Colosso: nunca antes da onda 5; depois dela aparece de vez em quando, forte e lento
func _test_colossus_waves() -> void:
	var scene: PackedScene = load("res://scenes/entities/Enemy.tscn")
	var wm = load("res://scripts/WaveManager.gd").new()
	var counts := {}
	for wave in [3, 8]:
		GameState.current_wave = wave
		var n := 0
		for i in range(300):
			var e = scene.instantiate()
			wm._configure_enemy(e)
			if e.max_health >= 160 and e.move_speed < 2.0:
				n += 1
			e.free()
		counts[wave] = n
	wm.free()
	GameState.reset_run()
	_check(counts[3] == 0 and counts[8] > 20 and counts[8] < 120, "colosso só a partir da onda 5, com frequência razoável",
		"onda 3: %d, onda 8: %d de 300" % [counts[3], counts[8]])

# 9. Cura entre ondas nunca passa da vida máxima
func _test_heal_cap() -> void:
	GameState.reset_run()
	GameState.take_damage(10)
	GameState.heal(20)
	var at_max: bool = GameState.health == GameState.MAX_HEALTH
	GameState.take_damage(50)
	GameState.heal(20)
	_check(at_max and GameState.health == GameState.MAX_HEALTH - 30, "cura entre ondas respeita a vida máxima",
		"vida ficou %d" % GameState.health)
	GameState.reset_run()

# 10. Dificuldade: no fácil o espectro bate menos que no difícil
func _test_difficulty() -> void:
	var scene: PackedScene = load("res://scenes/entities/Enemy.tscn")
	var wm = load("res://scripts/WaveManager.gd").new()
	var saved: int = GameState.difficulty
	GameState.current_wave = 1
	var dano := []
	for d in [0, 2]:
		GameState.difficulty = d
		var e = scene.instantiate()
		wm._configure_enemy(e)
		dano.append(e.attack_damage)
		e.free()
	wm.free()
	GameState.difficulty = saved
	GameState.reset_run()
	_check(dano[0] < dano[1], "dificuldade muda o dano dos espectros", "fácil %d, difícil %d" % dano)

# 11. Melhorias: respeitam o nível máximo e zeram na partida seguinte
func _test_upgrades() -> void:
	GameState.reset_run()
	for i in range(10):
		GameState.add_upgrade("vigor")
	var capped: bool = GameState.upgrade_level("vigor") == 3 and GameState.max_health == 175 and GameState.health == 175
	for id in GameState.UPGRADES:
		for i in range(10):
			GameState.add_upgrade(id)
	var none_left: bool = GameState.pick_upgrades(3).is_empty()
	GameState.reset_run()
	_check(capped and none_left, "melhorias param no nível máximo")
	_check(GameState.max_health == 100 and GameState.upgrades.is_empty() and GameState.pick_upgrades(3).size() == 3,
		"melhorias zeram na partida nova")

# 12. Chefe só em múltiplos de 5, com vida de chefe
func _test_boss() -> void:
	var wm = load("res://scripts/WaveManager.gd").new()
	var e = load("res://scenes/entities/Enemy.tscn").instantiate()
	GameState.current_wave = 10
	wm._configure_boss(e)
	_check(wm.is_boss_wave(5) and wm.is_boss_wave(10) and not wm.is_boss_wave(4) and not wm.is_boss_wave(0)
		and e.max_health > 500 and e.boss_name != "", "chefe a cada 5 ondas")
	e.free()
	wm.free()
	GameState.reset_run()

# 13. Flecha na força máxima não atravessa a cabeça sem contar (várias distâncias)
func _test_fast_arrow() -> void:
	GameState.reset_run()
	var hits := 0
	var tries := 12
	for i in range(tries):
		var e = load("res://scenes/entities/Enemy.tscn").instantiate()
		e.max_health = 10000
		add_child(e)
		e.set_physics_process(false)
		e.global_position = Vector3(0, 0, -8.0 - i * 0.06)
		var a = load("res://scenes/entities/Arrow.tscn").instantiate()
		add_child(a)
		a.gravity_scale = 0.0
		a.launch(Vector3(0.2, 1.68, 0), Vector3(0, 0, -44.0))
		for k in range(24):
			await get_tree().physics_frame
		if e.health < 10000:
			hits += 1
		if is_instance_valid(a):
			a.queue_free()
		e.queue_free()
		await get_tree().physics_frame
	_check(hits == tries, "flecha rápida nunca pula o alvo", "%d de %d acertos" % [hits, tries])
	GameState.reset_run()

# (o grupo da hitbox precisa ficar no cabeçalho do nó no .tscn; como linha solta
#  o Godot ignora, e por isso nenhuma flecha acertava os inimigos)
# 14. Esfera do Feiticeiro machuca quem fica parado e erra quem sai da frente
func _test_orb() -> void:
	var player := Node3D.new()
	player.add_to_group("player")
	add_child(player)
	player.global_position = Vector3(30, 0, 0)
	var damage := []
	for dodge in [false, true]:
		GameState.reset_run()
		player.global_position = Vector3(30, 0, 0)
		var orb := Node3D.new()
		orb.set_script(load("res://scripts/Orb.gd"))
		orb.direction = Vector3(0, 0, -1)
		add_child(orb)
		orb.global_position = Vector3(30, 1.2, 4)
		if dodge:
			player.global_position.x += 1.5
		for k in range(60):
			await get_tree().physics_frame
		damage.append(100 - GameState.health)
		if is_instance_valid(orb):
			orb.queue_free()
	player.queue_free()
	GameState.reset_run()
	_check(damage[0] == 10 and damage[1] == 0, "esfera acerta parado e dá para desviar", str(damage))

# 15. Escolha de melhoria pausa, aplica e despausa
func _test_upgrade_menu() -> void:
	GameState.reset_run()
	var menu := CanvasLayer.new()
	menu.set_script(load("res://scripts/UpgradeMenu.gd"))
	add_child(menu)
	menu.open(1)
	var paused: bool = get_tree().paused
	menu.choose(0)
	_check(paused and not get_tree().paused and GameState.upgrades.size() == 1, "menu de melhoria pausa e devolve o jogo")
	menu.queue_free()
	GameState.reset_run()

func _report() -> void:
	print("\n================ SONDA DE BUGS ================")
	for p in _passes:
		print("  OK    ", p)
	for f in _failures:
		print("  FALHA ", f)
	print("Total: %d ok, %d falhas" % [_passes.size(), _failures.size()])
	print("==============================================\n")
	get_tree().quit()
