extends BandsCase
## Il Cieco sul campo: la lampada che si spegne e si riaccende, e chi intanto torna sui suoi passi.

const FRAME_S := 1.0 / 60.0
const TEAM: Array[StringName] = [&"cieco", &"veggente", &"becchino"]

## Il tempo di gioco che ancora non fa un passo.
var _owed := 0.0


## Una lampada spenta dal mare, non dal Cieco.
class SeaCombat extends Combat:
	var is_out := false

	func is_lamp_out() -> bool:
		return is_out


## La luce si stringe e torna senza salti, in meno di quanto resta spenta: anche a ×4, anche con meno lampi.
func test_the_lamp_goes_out_and_comes_back() -> void:
	for speed: int in [1, 4]:
		for gentle: bool in [false, true]:
			var where := "×%d%s" % [speed, ", meno lampi" if gentle else ""]
			var c := _with_team(TEAM)
			c.attacks._attack_t = INF
			_dummy(c, 5.0)
			var arena := await _arena(c)
			arena.gentle = gentle
			arena.pace.speed = speed
			var full := _light_px(arena)
			c.attacks.obey({kind = &"spegni"})
			var shines: Array[float] = []
			var burns: Array[float] = []
			var looks: Array[StringName] = [_tower_look(arena)]
			for i in roundi(5.0 / speed / FRAME_S) + 60:
				_play(arena, c, speed)
				shines.append(_light_px(arena) / full)
				burns.append(_burning(arena))
				var look := _tower_look(arena)
				if looks[-1] != look:
					looks.append(look)
			eq([shines.min(), burns.min()], [0.0, 0.0], where)
			near(shines[-1], 1.0, 0.001, where)
			eq(burns[-1], 1.0, where)
			eq(looks, [&"acceso", &"fioco", &"brace", &"buio", &"brace", &"fioco", &"acceso"] as Array[StringName], where)
			for i in range(1, shines.size()):
				# Quanto chiarore cambia in un fotogramma: con meno lampi meno.
				var step := absf(shines[i] * burns[i] - shines[i - 1] * burns[i - 1])
				ok(step < (0.1 if gentle else 0.2), "%s: %.2f al fotogramma %d" % [where, step, i])
			var dark := shines.count(0.0) * FRAME_S
			ok(dark > 0.1, "%s: buio per %.2f secondi" % [where, dark])
			arena.free()


## Chi cammina si volta, chi è bloccato resta com'era; riaccesa la lampada guardano tutti il faro.
func test_who_walks_back_turns_around() -> void:
	var c := _with_team(TEAM)
	c.attacks._attack_t = INF
	var right := _walker(c, 5.0)
	var left := _walker(c, 5.0, &"levriero")
	left.angle = PI
	left.prev_angle = PI
	var stuck := _walker(c, 6.0)
	stuck.stun_t = 60.0
	var arena := await _arena(c)
	_play(arena, c)
	var all: Array[EnemyView] = [arena.views[right.uid], arena.views[left.uid], arena.views[stuck.uid]]
	eq(all.map(func(view: EnemyView) -> bool: return view.body.flip_h), [true, false, true], "verso il faro")
	c.attacks.obey({kind = &"spegni"})
	_play_for(arena, c, 1.0)
	eq(all.map(func(view: EnemyView) -> bool: return view.body.flip_h), [false, true, true])
	eq(all.map(func(view: EnemyView) -> bool: return view._aside != null and view._aside.visible), [true, true, false])
	# Bloccato adesso: non si rigira.
	right.stun_t = 1.0
	_play_for(arena, c, 0.6)
	eq(all[0].body.flip_h, false, "bloccato mentre torna")
	_play_for(arena, c, 3.0)
	eq(c.attacks.is_lamp_off(), false)
	eq(all.map(func(view: EnemyView) -> bool: return view.body.flip_h), [true, false, true], "di nuovo verso il faro")
	for view in all:
		eq([view.body.scale.x, view.eyes.scale.x, view.eyes.self_modulate.a], [1.0, 1.0, 1.0])
		eq(view._aside != null and view._aside.visible, false)
	arena.free()


## Di chi è voltato si vede metà degli occhi, mai uno di più, per ogni creatura.
func test_half_of_the_eyes() -> void:
	for kind: StringName in Db.ids(&"nemici"):
		var c := _with_team(TEAM)
		c.attacks._attack_t = INF
		for angle: float in [0.0, PI]:
			var e := _dummy_of(c, kind, angle)
			var arena := await _arena(c)
			arena.sync(1.0)
			var view := arena.views[e.uid]
			view.turn_away(true, 0)
			view.face_tower()
			view.animate(0.0)
			view.turn(1.0)
			view.face_tower()
			view.turn(0.0)
			var region := view._aside.region_rect
			var frame := view.eyes.get_rect().size
			ok(region.size.x > 0.0 and region.size.x < frame.x, kind)
			var left := view._aside.position.x - region.size.x / 2.0
			var right := view._aside.position.x + region.size.x / 2.0
			ok(left >= -frame.x / 2.0 and right <= frame.x / 2.0, "%s: fuori dal suo posto" % kind)
			# Il pezzo che resta sta dalla parte dove va, lontano dal faro.
			eq(signf(view._aside.position.x), 1.0 if angle == 0.0 else -1.0, kind)
			arena.free()


## Il Palombaro che balla resta intero: non gli spunta un secondo oblò.
func test_who_dances_keeps_the_eyes() -> void:
	var c := _with_team(TEAM)
	var e := _dummy_of(c, &"palombaro")
	var arena := await _arena(c)
	arena.sync(1.0)
	var view := arena.views[e.uid]
	view.turn_away(true, 0)
	view.turn(1.0)
	view.turn(0.0)
	eq(view._aside.visible, true)
	view.dance(0.3)
	var shown := view.eyes.self_modulate.a
	view.turn(0.0)
	eq([view._aside.visible, view.eyes.self_modulate.a], [false, shown])
	view.stop_dancing()
	view.turn(0.0)
	eq([view._aside.visible, view.eyes.self_modulate.a], [true, 0.0])
	arena.free()


## Il Relitto e chi gli sta dietro si fermano, e non si voltano.
func test_the_wreck_does_not_turn() -> void:
	var c := _with_team(TEAM)
	c.attacks._attack_t = INF
	var ship := _dummy_of(c, Wreck.SHIP)
	var behind := _dummy(c, 9.0)
	behind.is_hiding = true
	var arena := await _arena(c)
	c.attacks._lamp_off_ticks = 1000
	for i in 60:
		arena.sync(1.0)
		arena.advance(FRAME_S)
	eq([arena.views[ship.uid].is_turned_away(), arena.views[behind.uid].is_turned_away()], [false, false])
	arena.free()


## Quando la lampada la spegne il mare il faro si spegne uguale, ma tutti avanzano: nessuno si volta.
func test_the_sea_turns_nobody() -> void:
	var c := SeaCombat.new(_with_team(TEAM).state, {groups = [], bosses = []})
	var e := _dummy(c, 5.0)
	var arena := await _arena(c)
	c.is_out = true
	c.light = 0.0
	for i in 60:
		arena.sync(1.0)
		arena.advance(FRAME_S)
	eq([_light_px(arena), _tower_look(arena), arena.views[e.uid].is_turned_away()], [0.0, &"buio", false])
	arena.free()


## Con l'Ampolla attorno al faro c'è luce, ma la lanterna è spenta.
func test_the_ampoule_shines_by_itself() -> void:
	var c := _with_team(TEAM)
	c.attacks._attack_t = INF
	_dummy(c, 5.0)
	var arena := await _arena(c)
	c.attacks.obey({kind = &"spegni"})
	c.state.artifact = &"ampolla"
	c.artifact_ticks = 1000
	_play_for(arena, c, 1.5)
	near(_light_px(arena), c.light * Arena.PX_PER_M)
	ok(c.light > 0.0)
	eq([_burning(arena), _tower_look(arena)], [1.0, &"spento"])
	arena.free()


## Un combattimento ripreso a lampada spenta è subito buio; finito il round la lampada torna da sola.
func test_resumed_and_over() -> void:
	var c := _with_team(TEAM)
	c.attacks._attack_t = INF
	_dummy(c, 5.0)
	c.step()
	c.attacks.obey({kind = &"spegni"})
	_advance(c, 0.5)
	var arena := await _arena(c)
	arena.sync(1.0)
	eq([_light_px(arena), _burning(arena), arena.is_lamp_out()], [0.0, 0.0, true])
	near(arena.lamp_m(), c.state.light)
	arena.show_preview({})
	arena.set_bands(c.state.light, [] as Array[StringName])
	_pass(arena, 2.0)
	eq([_burning(arena), _tower_look(arena), arena.is_lamp_out()], [1.0, &"acceso", false])
	arena.free()


## Vinta al buio, la lampada si riaccende; persa al buio non torna per spegnersi un'altra volta.
func test_the_end_in_the_dark() -> void:
	for won: bool in [true, false]:
		var c := _with_team(TEAM)
		c.attacks._attack_t = INF
		_dummy(c, 5.0)
		c.step()
		c.attacks.obey({kind = &"spegni"})
		_advance(c, 0.5)
		var arena := await _arena(c)
		arena.sync(1.0)
		c.state.phase = &"won" if won else &"lost"
		var ending := Ending.open(arena, c.state, arena.lamp_m() if won else c.light)
		# Chi è morto si sta ancora spegnendo, e la scena aspetta: il vetro intanto torna con la luce.
		var before := _burning(arena)
		for i in 60:
			arena.advance(FRAME_S)
			ok(_burning(arena) - before < 0.1, "%s: uno scatto al fotogramma %d" % [won, i])
			before = _burning(arena)
		if won:
			eq(_tower_look(arena), &"acceso")
		ending.advance(FRAME_S)
		_pass(arena, 0.5)
		eq(_burning(arena), float(won), str(won))
		eq(_light_px(arena) > 0.0, won, str(won))
		arena.free()


# --- I segni ---

## Il suo colpo si vede anche al buio, e non è quello di un altro. A ×4 non è più fitto che a ×2.
func test_his_blow() -> void:
	var counts := {}
	for speed: int in [2, 4]:
		var c := _with_team(TEAM)
		_dummy(c, 8.5)
		var arena := await _arena(c)
		arena.pace.speed = speed
		var blows := 0
		var before := 0
		for i in 600:
			_play(arena, c, speed)
			var now := arena.effects.kinds().count(&"echo")
			blows += maxi(0, now - before)
			before = now
			eq(&"cut" in arena.effects.kinds(), false)
		counts[speed] = blows
		arena.free()
	ok(counts[2] > 10, str(counts))
	ok(counts[4] <= counts[2] + 1, str(counts))


## Il dito indica solo chi è oltre la luce, e solo finché il Cieco aiuta.
func test_the_finger() -> void:
	for case: Array in [[&"veggente", 8.3, true], [&"veggente", 5.0, false], [&"cieco", 8.3, false]]:
		var c := _with_team([case[0]] + TEAM.filter(func(id: StringName) -> bool: return id != case[0]))
		_dummy(c, case[1])
		var arena := await _arena(c)
		_play_for(arena, c, 0.1)
		ok(not arena.effects.kinds().is_empty(), str(case))
		eq(&"finger" in arena.effects.kinds(), case[2], str(case))
		arena.free()


## Anche il raggio del Guardiano, quando a ×4 i suoi colpi si vedono in ritardo.
func test_the_finger_of_a_late_beam() -> void:
	var c := _with_team([&"guardiano", &"cieco", &"becchino"])
	var e := _dummy(c, 8.3)
	var arena := await _arena(c)
	arena.sync(1.0)
	arena.pace.speed = 4
	var hit := {type = &"hit", uid = e.uid, source = &"guardiano", amount = 1.0}
	arena.react([hit] as Array[Dictionary])
	arena.react([hit] as Array[Dictionary])
	arena.effects.clear()
	for i in 90:
		arena.advance(FRAME_S)
		if &"finger" in arena.effects.kinds():
			break
	ok(&"beam" in arena.effects.kinds() and &"finger" in arena.effects.kinds(), str(arena.effects.kinds()))
	arena.free()


## Il fango c'è finché tiene, al buio e al posto delle mani.
func test_the_mud() -> void:
	for active: StringName in [&"cieco", &"becchino"]:
		var c := _with_team([active] + TEAM.filter(func(id: StringName) -> bool: return id != active), &"larga", [&"passi_nel_fango"])
		var e := _dummy(c, 8.3)
		var arena := await _arena(c)
		for i in 60:
			_play(arena, c)
			if e.stun_t > 0.0:
				break
		eq(arena.effects.muds.size(), 1, active)
		eq([arena.views[e.uid].is_held(), arena.effects.pits.size()], [false, 0], active)
		_play_for(arena, c, 0.7)
		eq([e.stun_t <= Combat.EPSILON, arena.effects.muds.size()], [true, 0], active)
		arena.free()


## Le voci prendono chi entra nella luce una volta sola, chiunque combatta, e non passano per un attacco.
func test_the_voices() -> void:
	for active: StringName in [&"cieco", &"veggente"]:
		var c := _with_team([active] + TEAM.filter(func(id: StringName) -> bool: return id != active), &"larga", [&"voci_lontane"])
		c.attacks._attack_t = INF
		_walker(c, 8.05)
		var arena := await _arena(c)
		var heard := 0
		var before := 0
		for i in 120:
			_play(arena, c)
			var now := arena.effects.kinds().count(&"voices")
			heard += maxi(0, now - before)
			before = now
			eq(&"echo" in arena.effects.kinds(), false, active)
		eq(heard, 1, active)
		arena.free()


func _light_px(arena: Arena) -> float:
	return arena.fog.material.get_shader_parameter("light_px")


func _burning(arena: Arena) -> float:
	return arena.fog.material.get_shader_parameter("burning")


## Quale degli aspetti della torre si vede.
func _tower_look(arena: Arena) -> StringName:
	for kind in TowerUpgrades.KINDS:
		if arena.tower.texture == arena.upgrades.tower_image(kind):
			return kind
	return &"acceso" if arena.tower.texture == TowerUpgrades.PLAIN else &""


## Un fotogramma del gioco a questa velocità.
func _play(arena: Arena, c: Combat, speed := 1) -> void:
	_owed += FRAME_S * speed
	while _owed >= Combat.TICK:
		_owed -= Combat.TICK
		c.events.clear()
		c.step()
		arena.react(c.events)
	arena.sync(1.0)
	arena.advance(FRAME_S)


func _play_for(arena: Arena, c: Combat, seconds: float) -> void:
	for i in roundi(seconds / FRAME_S):
		_play(arena, c)


func _pass(arena: Arena, seconds: float) -> void:
	for i in ceili(seconds / FRAME_S):
		arena.advance(FRAME_S)


func _dummy_of(c: Combat, kind: StringName, angle := 0.0) -> Enemy:
	var e := c.spawn(kind, angle, 5.0)
	e.data = e.data.merged({velocita = 0.0, danno = 0}, true)
	e.max_hp = HUGE_HP
	e.hp = HUGE_HP
	return e


func _arena(c: Combat) -> Arena:
	var tree := Engine.get_main_loop() as SceneTree
	var arena: Arena = load("res://view/arena.tscn").instantiate()
	tree.root.add_child(arena)
	await tree.process_frame
	arena.set_process(false)
	arena.bind(c)
	return arena
