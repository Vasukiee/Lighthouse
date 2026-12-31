extends TestCase
## Come si vedono e si sentono le mosse dei boss: la corda del Palombaro, il respiro del Soffio, i pezzi del Banco.

const PX_PER_M := Arena.PX_PER_M
const STEP := 1.0 / 60.0

var _arena: Arena
var _sfx: Sfx


## Tutti gli occhi insieme si aprono solo mentre trattiene il fiato, e si chiudono man mano che lo si colpisce.
func test_soffio_eyes_follow_the_breath() -> void:
	var c := await _start(&"soffio", 13.0)
	var boss := c.enemies[0]
	var view: EnemyView = _arena.views[boss.uid]
	var seen := {}
	for i in 3000:
		c.step()
		_show(c)
		boss.breath_left = maxf(boss.breath_left, 1.0)
		if boss.is_inhaling:
			eq(view.eyes.frame, 6, "tutti spalancati")
			eq(_arena.effects.breaths.size(), 1)
		else:
			ok(view.eyes.frame >= 1 and view.eyes.frame <= 5, "mai tutti: fotogramma %d" % view.eyes.frame)
			eq(_arena.effects.breaths.size(), 0)
		seen[[boss.entered, boss.is_inhaling, boss.is_blowing, view.eyes.frame]] = true
	for count in range(1, 6):
		ok([false, false, false, count] in seen, "al buio, %d aperti" % count)
		ok([true, false, false, count] in seen or [true, false, true, count] in seen, "alla luce, %d aperti" % count)
	while not boss.is_inhaling:
		c.step()
	for left in range(6, 0, -1):
		boss.breath_left = boss.breath_need * left / 6.0
		_show(c)
		eq(view.eyes.frame, 12 - left, "ne restano %d" % left)
	c.damage(boss, boss.breath_left, &"becchino")
	_show(c)
	eq(view.eyes.frame, 12, "socchiusi")
	ok(&"gasp" in _arena.effects.kinds())
	_end()


## Fuori dal combattimento gli occhi si aprono a turno come sempre.
func test_soffio_eyes_in_the_preview() -> void:
	await _start(&"soffio", 13.0)
	var view := _arena.add_eyes(&"soffio")
	view.still = false
	var frames := {}
	for i in 1200:
		view.animate(i * STEP)
		frames[view.eyes.frame] = true
	eq(frames.size(), 6)
	ok(frames.keys().max() <= 5, "senza quelli del respiro")
	_end()


## Resta a casco rotto, la corda lo porta via, e solo dopo si riapre l'occhio dall'altra parte. A ogni velocità.
func test_palombaro_is_pulled_away() -> void:
	for speed: int in [1, 2, 4]:
		var c := await _start(&"palombaro", 4.0)
		_arena.pace.speed = speed
		var boss := c.enemies[0]
		var old: EnemyView = _arena.views[boss.uid]
		var from := old.position
		c.damage(boss, 1e6, &"becchino")
		_show(c)
		eq([old.look, old.position], [&"palombaro_rotto", from])
		var view: EnemyView = _arena.views[boss.uid]
		ok(view != old, "ne ha una nuova")
		eq([view.look, view.modulate.a], [&"palombaro_rotto", 0.0])
		eq(_arena._pulled, [old] as Array[EnemyView])
		var farthest := 0.0
		var steps := 0
		while not _arena._pulled.is_empty() and steps < 600:
			ok(view.modulate.a == 0.0 or old.modulate.a < 0.1, "non se ne vedono due, x%d" % speed)
			eq(_arena.effects.ropes.size(), 1)
			for i in 3 * speed:
				if (steps * 3 * speed + i) % 9 == 0:
					c.step()
			_show(c)
			steps += 1
			if not _arena._pulled.is_empty():
				farthest = old.position.length()
		ok(steps > 5 and steps < 120, "x%d: %d fotogrammi" % [speed, steps])
		ok(farthest > (c.light + 1.0) * PX_PER_M, "finisce al buio")
		eq(_arena.effects.ropes.size(), 0)
		while boss.r > boss.data.torna.da_m - 2.0:
			c.step()
		_show(c)
		eq(view.modulate.a, 1.0)
		_end()


## Un combattimento ripreso non racconta ciò che è già successo: gli aspetti si leggono dal nemico.
func test_looks_without_events() -> void:
	for case: Array in [[&"palombaro", 1, &"palombaro_rotto"], [&"banco", 1, &"banco_meta"], [&"banco", 2, &"banco_quarto"],
			[&"banco", 0, &"banco"], [&"soffio", 0, &"soffio"]]:
		var c := await _start(case[0], 4.0)
		var boss := c.enemies[0]
		boss.act = case[1]
		boss.bands_entered.assign([&"centro"])
		c.events.clear()
		_arena.bind(c)
		_arena.sync(1.0)
		var view: EnemyView = _arena.views[boss.uid]
		eq([view.look, view.modulate.a, view.swing], [case[2], 1.0, 0.0])
		_arena.sync(1.0)
		c.enemies.clear()
		_arena.sync(1.0)
		_arena.advance(0.1)
		eq(_arena._dying.size(), 1)
		_end()


## I due pezzi partono da dove stava, vanno ognuno al suo posto, e vicino al faro non stanno uno sull'altro.
func test_banco_comes_apart() -> void:
	var c := await _start(&"banco", 4.0)
	var boss := c.enemies[0]
	var from: Vector2 = _arena.views[boss.uid].position
	c.damage(boss, boss.max_hp / 2.0, &"becchino")
	_arena.react(c.events)
	c.events.clear()
	_arena.sync(1.0)
	var parts := c.enemies.filter(func(e: Enemy) -> bool: return e.is_boss)
	eq(parts.size(), 2)
	for e: Enemy in parts:
		ok(_arena.views[e.uid].position.distance_to(from) < 1.0, "parte da lì")
	for i in 40:
		_arena.advance(STEP)
	_arena.sync(1.0)
	for e: Enemy in parts:
		ok(_arena.views[e.uid].position.distance_to(Vector2.from_angle(e.angle) * e.r * PX_PER_M) < 0.01, "è al suo posto")
		e.r = 0.5
		e.prev_r = 0.5
	_arena.sync(1.0)
	near(_arena.views[parts[0].uid].position.length(), EnemyView.PIECES_APART_M * PX_PER_M)
	parts[0].act = EnemyView.MANY_PIECES_ACT
	_arena.sync(1.0)
	near(_arena.views[parts[0].uid].position.length(), EnemyView.MANY_PIECES_APART_M * PX_PER_M)
	_end()


## Lasciando la partita mentre la corda tira non resta niente.
func test_nothing_is_left_behind() -> void:
	var c := await _start(&"palombaro", 4.0)
	c.damage(c.enemies[0], 1e6, &"becchino")
	_show(c)
	eq(_arena._pulled.size(), 1)
	_arena.bind(Combat.new(RunState.new_run(1), {groups = [], bosses = []}))
	eq([_arena._pulled.size(), _arena.effects.ropes.size()], [0, 0])
	_end()


func test_sounds_of_the_moves() -> void:
	var c := await _start(&"soffio", 4.0)
	_sfx = Sfx.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(_sfx)
	var boss := c.enemies[0]
	eq(_heard(c, [{type = &"inhale", uid = boss.uid}]), [&"fiato"])
	_sfx.react([{type = &"inhale", uid = boss.uid}] as Array[Dictionary], c)
	_sfx.react([{type = &"breath_broken", uid = boss.uid}] as Array[Dictionary], c)
	eq([_sfx.voices_of(&"fiato").size(), _sfx.voices_of(&"fiato_spezzato").size()], [0, 1], "il risucchio si interrompe")
	eq(_heard(c, [{type = &"blow", uid = boss.uid}]), [&"soffio"])
	var diver := c.spawn(&"palombaro", 1.0, 4.0)
	c.events.clear()
	c.damage(diver, 1e6, &"becchino")
	eq(_heard(c, c.events.filter(func(event: Dictionary) -> bool: return event.type != &"hit")), [&"tuffo"])
	eq(_heard(c, [{type = &"back", uid = diver.uid}]), [&"verso_palombaro"])
	var shoal := c.spawn(&"banco", 2.0, 4.0)
	c.events.clear()
	c.damage(shoal, shoal.max_hp / 2.0, &"becchino")
	eq(_heard(c, c.events.filter(func(event: Dictionary) -> bool: return event.type != &"hit")), [&"divisione", &"verso_larva"],
			"i pezzi non gridano come un boss nuovo")
	_sfx.free()
	_end()


func _heard(c: Combat, events: Array) -> Array:
	_sfx.stop_effects()
	_sfx.react(Array(events, TYPE_DICTIONARY, &"", null), c)
	var result := []
	for id: StringName in Sfx.EFFECTS + [&"verso_palombaro", &"verso_soffio", &"verso_banco", &"verso_larva"]:
		if not _sfx.voices_of(id).is_empty():
			result.append(id)
	c.events.clear()
	return result


## Un combattimento con il solo boss a `r` metri, già sul campo. Gli eroi non colpiscono.
func _start(kind: StringName, r: float) -> Combat:
	var tree := Engine.get_main_loop() as SceneTree
	_arena = load("res://view/arena.tscn").instantiate()
	tree.root.add_child(_arena)
	# Nel primo fotogramma del processo la scena non è ancora pronta.
	await tree.process_frame
	_arena.set_process(false)
	var c := Combat.new(RunState.new_run(1), {groups = [], bosses = []})
	c.state.char_order.assign([&"becchino", &"veggente", &"guardiano"])
	c.attackers_enabled = false
	c.state.hp = 1e6
	c.spawn(kind, 0.7, r)
	_arena.bind(c)
	_show(c)
	return c


func _show(c: Combat) -> void:
	_arena.react(c.events)
	c.events.clear()
	_arena.sync(1.0)
	_arena.advance(STEP)


func _end() -> void:
	_arena.free()
