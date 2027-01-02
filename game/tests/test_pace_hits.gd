extends PlayCase
## A ×4 si mostra un attacco su due, ma nessun colpo va perso: quello taciuto si vede con il prossimo, e chi ne
## muore non si spegne prima.

const ROUNDS: Array[int] = [3, 5]
const TEAMS: Array[Array] = [
	[&"becchino", &"veggente", &"guardiano"], [&"veggente", &"becchino", &"guardiano"],
	[&"guardiano", &"becchino", &"veggente"], [&"cerusico", &"veggente", &"becchino"],
	[&"pescatore", &"veggente", &"becchino"],
]
const ATTACKS: Array[StringName] = [&"shovel", &"gaze", &"beam", &"cut", &"harpoon", &"echo", &"finger"]


## Partite vere, fino a quando il pannello della preparazione torna: anche l'ultimo morto del round.
func test_every_kill_shows_its_hit() -> void:
	for team in TEAMS:
		for number in ROUNDS:
			for epitaph: bool in ([false, true] if &"becchino" in team.slice(0, 2) and &"veggente" in team.slice(0, 2) else [false]):
				await _check_kills(team, number, epitaph)


## Il colpo taciuto arriva insieme al prossimo, nello stesso istante e dove il nemico si trova adesso.
func test_a_withheld_hit_goes_with_the_next() -> void:
	var arena := await _fast_arena(&"becchino")
	var c := arena._combat
	var near_one := _put(c, 0.0)
	var other := _put(c, PI)
	arena.sync(1.0)
	var every := _interval(c)
	_hit(arena, [near_one])
	eq(_marks(arena).size(), 1)
	_pass(arena, every / 2.0)
	var view := arena.views[other.uid]
	_hit(arena, [other])
	c.enemies.erase(other)
	arena.sync(1.0)
	eq(_marks(arena).size(), 0, "il primo segno è finito, questo è taciuto")
	_pass(arena, every / 2.0 - FRAME_S)
	eq([_marks(arena).size(), view.modulate.a], [0, 1.0], "aspetta senza spegnersi")
	ok(&"dust" not in arena.effects.kinds(), "nemmeno la polvere")
	_hit(arena, [near_one])
	var places := _marks(arena).map(func(mark: Dictionary) -> Vector2: return mark.at)
	eq(places.size(), 2)
	ok(view.position in places and arena.views[near_one.uid].position in places, str(places))
	arena.advance(FRAME_S)
	ok(view.body.modulate.r > 1.5, "lampo sul corpo")
	ok(view.modulate.a < 1.0, "adesso si spegne")
	ok(&"dust" in arena.effects.kinds())
	# Lo stesso nemico, taciuto e poi colpito: un segno solo.
	_pass(arena, 1.0)
	_hit(arena, [near_one])
	_pass(arena, every / 2.0)
	_hit(arena, [near_one])
	_pass(arena, every / 2.0)
	_hit(arena, [near_one])
	eq(_marks(arena).size(), 1)
	arena.free()


## Se non attacca più nessuno si vede da solo, ma mai più fitto che a ×2.
func test_a_withheld_hit_alone() -> void:
	for hero: StringName in [&"becchino", &"veggente", &"guardiano", &"cerusico", &"pescatore"]:
		var arena := await _fast_arena(hero)
		var c := arena._combat
		var e := _put(c, 0.0)
		arena.sync(1.0)
		var every := _interval(c)
		_hit(arena, [e])
		_pass(arena, every / 2.0)
		_hit(arena, [e])
		var view := arena.views[e.uid]
		c.enemies.clear()
		arena.sync(1.0)
		var waited := every / 2.0
		while view.body.modulate.r < 1.5 and waited < 2.0:
			arena.advance(FRAME_S)
			waited += FRAME_S
		ok(waited >= every and waited < 1.2 * every + 2.0 * FRAME_S, "%s: %.3f s, a ×2 uno ogni %.3f" % [hero, waited, every])
		eq(_marks(arena).size(), 1, hero)
		# Da lì si ricomincia a contare.
		var next := _put(c, 1.0)
		arena.sync(1.0)
		_pass(arena, every - 2.0 * FRAME_S)
		_hit(arena, [next])
		ok(arena.views[next.uid]._flash == 0.0, "%s: troppo presto" % hero)
		arena.free()


## Il raggio taciuto si disegna nella sua direzione, non in quella del prossimo. Se è la stessa resta uno solo.
func test_withheld_beams() -> void:
	for turn: float in [0.0, 2.0]:
		var arena := await _fast_arena(&"guardiano")
		var c := arena._combat
		var first := _put(c, turn, 5.0)
		var behind := _put(c, turn, 5.5)
		var next := _put(c, 0.0, 4.0)
		arena.sync(1.0)
		var every := _interval(c)
		_hit(arena, [next])
		_pass(arena, every / 2.0)
		_hit(arena, [first, behind])
		c.enemies.erase(behind)
		arena.sync(1.0)
		_pass(arena, every / 2.0)
		_hit(arena, [next])
		var beams := _marks(arena)
		eq(beams.size(), 1 if turn == 0.0 else 2, "a %.1f radianti" % turn)
		var reaches := {}
		for beam in beams:
			reaches[snappedf(angle_difference(0.0, beam.at.angle()), 0.01)] = snappedf(beam.at.length() / Arena.PX_PER_M, 0.01)
		eq(reaches, {0.0: 5.5} if turn == 0.0 else {0.0: 4.0, 2.0: 5.5})
		arena.free()


## Chi muore in un'esplosione si accende con l'attacco che l'ha provocata, senza un segno in più.
func test_explosions_go_with_their_attack() -> void:
	var arena := await _fast_arena(&"veggente")
	var c := arena._combat
	var all: Array[Enemy] = []
	for i in 6:
		all.append(_put(c, float(i)))
	arena.sync(1.0)
	var every := _interval(c)
	# Tre esplosioni in fretta: la prima si vede, la seconda è taciuta, la terza cade con un attacco che si vede.
	for i in 3:
		var bomb := all[2 * i]
		var victim := all[2 * i + 1]
		arena.react([_event(bomb, &"veggente"), {type = &"explosion", uid = bomb.uid}, _event(victim, &"veggente"),
				{type = &"die", uid = victim.uid}, {type = &"die", uid = bomb.uid}] as Array[Dictionary])
		eq(arena.views[victim.uid]._flash, 0.0 if i == 1 else 1.0, "esplosione %d" % i)
		if i == 2:
			eq(arena.views[all[3].uid]._flash, 1.0, "la seconda si vede con la terza")
			eq(_marks(arena).size(), 2, "il segno è solo di chi è stato attaccato")
		_pass(arena, every / 2.0)
	arena.free()


## Un combattimento nuovo, l'anteprima, l'arena tolta o un'altra velocità: niente resta in sospeso.
func test_nothing_is_left_hanging() -> void:
	for how: String in ["combattimento", "anteprima", "velocità"]:
		var arena := await _fast_arena(&"cerusico")
		var c := arena._combat
		var e := _put(c, 0.0)
		arena.sync(1.0)
		_hit(arena, [e])
		_pass(arena, _interval(c) / 2.0)
		_hit(arena, [e])
		var view := arena.views[e.uid]
		c.enemies.clear()
		arena.sync(1.0)
		match how:
			"combattimento":
				arena.bind(Combat.new(c.state, {groups = [], bosses = []}))
			"anteprima":
				arena.show_preview({})
			"velocità":
				arena.pace.speed = 1
		await (Engine.get_main_loop() as SceneTree).process_frame
		# Via il segno del primo colpo, che si è visto subito.
		if how == "velocità":
			arena.effects.clear()
		var drawn := 0
		for i in 60:
			arena.advance(FRAME_S)
			drawn = maxi(drawn, _marks(arena).size())
		eq(drawn, 1 if how == "velocità" else 0, how)
		ok(not is_instance_valid(view) or view.is_queued_for_deletion(), how)
		arena.free()


## A ×4 i segni degli attacchi durano la metà: in tempo di gioco come a ×2. Gli altri e le altre velocità no, e
## nemmeno con meno lampi: accendersi in metà tempo li renderebbe più bruschi.
func test_attack_marks_keep_up() -> void:
	for gentle: bool in [false, true]:
		for speed: int in [1, 2, 4]:
			for kind: StringName in Effects.DURATIONS:
				var arena := await _fast_arena(&"becchino")
				arena.gentle = gentle
				arena.pace.speed = speed
				arena.react([] as Array[Dictionary])
				arena.effects.add(kind, Vector2(0, -30))
				var halved := speed == 4 and kind in ATTACKS and not gentle
				var label := "%s a ×%d, meno lampi %s" % [kind, speed, gentle]
				arena.advance(Effects.DURATIONS[kind] / (2.0 if halved else 1.0) - 0.001)
				eq(arena.effects.kinds(), [kind], label)
				arena.advance(0.002)
				eq(arena.effects.kinds(), [], label)
				arena.free()


func _check_kills(team: Array, number: int, epitaph: bool) -> void:
	var typed: Array[StringName] = []
	typed.assign(team)
	seed(1)
	var controller := Play.debug_controller(number, typed)
	if epitaph:
		# Luce larga: chi passa dal Centro ha il Marchio, e morendo esplode.
		controller.state.cards.append(&"epitaffio")
		controller.state.light_mode = &"larga"
	var play := await _play_with(controller)
	controller.state.hp = 1e6
	play.ticker.speed = 4
	_ignite(play)
	var arena := play.arena
	# Chi è morto → da quanti secondi aspetta il suo colpo. -1 se si è visto.
	var dead := {}
	var unseen := 0
	var longest := 0.0
	while play._moment != Play.Moment.PREP:
		play.advance(FRAME_S)
		for view in arena._dying:
			var waited: float = dead.get(view, 0.0)
			if waited < 0.0:
				continue
			if view._flash >= 1.0 - FRAME_S / EnemyView.FLASH_S - 0.01:
				dead[view] = -1.0
				longest = maxf(longest, waited)
			elif view.modulate.a < 1.0:
				dead[view] = -1.0
				unseen += 1
			else:
				dead[view] = waited + FRAME_S
	var label := "%s, round %d%s" % [team[0], number, ", Epitaffio" if epitaph else ""]
	ok(dead.size() > 8, "%s: %d morti" % [label, dead.size()])
	eq(unseen, 0, "%s: morti senza un colpo, su %d" % [label, dead.size()])
	# Un morto non resta in piedi più di quanto passa, a ×2, tra un attacco e l'altro.
	var most: float = Pace.ALONE_SHARE / (Db.character(team[0]).colpi_s * Pace.FREE_SPEED) + 2.0 * FRAME_S
	ok(longest <= most, "%s: %.2f s di attesa, al massimo %.2f" % [label, longest, most])
	_free()


## Un'arena a ×4 con `hero` in combattimento e nessun nemico.
func _fast_arena(hero: StringName) -> Arena:
	var tree := Engine.get_main_loop() as SceneTree
	var team: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]
	team.erase(hero)
	team.push_front(hero)
	var arena: Arena = load("res://view/arena.tscn").instantiate()
	tree.root.add_child(arena)
	await tree.process_frame
	arena.set_process(false)
	arena.bind(Combat.new(Play.debug_controller(3, team).state, {groups = [], bosses = []}))
	arena.pace.speed = 4
	return arena


## Ogni quanto, in tempo vero, attacca a ×2.
func _interval(c: Combat) -> float:
	return 1.0 / (c.attacks.attack_rate() * 2.0)


func _put(c: Combat, angle: float, r := 3.0) -> Enemy:
	return c.spawn(&"naufrago", angle, r)


func _hit(arena: Arena, enemies: Array[Enemy]) -> void:
	var events: Array[Dictionary] = []
	for e in enemies:
		events.append(_event(e, arena._combat.state.active()))
	arena.react(events)


func _event(e: Enemy, source: StringName) -> Dictionary:
	return {type = &"hit", uid = e.uid, amount = 5.0, source = source}


func _pass(arena: Arena, seconds: float) -> void:
	for i in roundi(seconds / FRAME_S):
		arena.advance(FRAME_S)


func _marks(arena: Arena) -> Array[Dictionary]:
	return arena.effects._marks.filter(func(mark: Dictionary) -> bool: return mark.kind in ATTACKS)
