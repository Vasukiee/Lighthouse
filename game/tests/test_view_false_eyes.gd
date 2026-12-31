extends PlayCase
## Gli occhi scambiati sul campo: al buio niente deve dire chi arriva, alla luce si vede chi è.

const MAP_NIGHT := 101
const TEAM: Array[StringName] = [&"becchino", &"guardiano"]


## Con gli occhi di un'altra una creatura è identica a quella vera: disegno, movimento, posto e verso, da tutti i lati.
func test_disguise_is_perfect() -> void:
	var arena := await _arena()
	for kind in FalseEyes.kinds():
		for whose in FalseEyes.kinds():
			var hidden := _view(arena, kind)
			var true_one := _view(arena, whose)
			hidden.disguise(whose)
			eq([hidden.eyes.texture, hidden.eyes.hframes], [true_one.eyes.texture, true_one.eyes.hframes], "%s da %s" % [kind, whose])
			for side: float in [-1.0, 1.0]:
				for view: EnemyView in [hidden, true_one]:
					view.position = Vector2(side * 100.0, 20.0)
					view.face_tower()
				for i in 90:
					for view: EnemyView in [hidden, true_one]:
						view.animate(i * 0.07)
					if _eyes(hidden) != _eyes(true_one):
						ok(false, "%s da %s: %s, vero %s" % [kind, whose, _eyes(hidden), _eyes(true_one)])
						break
			hidden.reveal()
			eq([hidden.eyes.texture, hidden.eyes_kind, hidden.body.texture],
					[load("res://art/%s_occhi.png" % kind), kind, load("res://art/%s_corpo.png" % kind)])
			hidden.free()
			true_one.free()
	_free()


## Al buio gli occhi di un'altra, alla luce i suoi. Chi torna al buio resta riconosciuto.
func test_light_shows_who_it_is() -> void:
	var arena := await _arena()
	var combat := _combat(MAP_NIGHT)
	arena.bind(combat)
	for kind in FalseEyes.kinds():
		var e := combat.spawn(kind, 0.3, combat.light + 2.0)
		arena.sync(1.0)
		eq(arena.views[e.uid].eyes_kind, FalseEyes.seen_as(combat.state, kind), kind)
		_put(combat, e, combat.light - 0.5)
		arena.sync(1.0)
		eq(arena.views[e.uid].eyes_kind, kind, "alla luce")
		_put(combat, e, combat.light + 2.0)
		arena.sync(1.0)
		eq([e.lit, arena.views[e.uid].eyes_kind], [false, kind], "spinto al buio, ormai si sa chi è")
	_free()


## Entra e muore tra un fotogramma e l'altro: muore alla luce, con i suoi occhi. Chi muore al buio non si rivela.
func test_death_between_two_frames() -> void:
	var arena := await _arena()
	var combat := _combat(MAP_NIGHT)
	arena.bind(combat)
	var lit := combat.spawn(&"granchio", 0.3, combat.light + 0.2)
	var dark := combat.spawn(&"granchio", 2.3, combat.light + 2.0)
	arena.sync(1.0)
	var views: Array[EnemyView] = [arena.views[lit.uid], arena.views[dark.uid]]
	combat.events.clear()
	_put(combat, lit, combat.light - 0.1)
	combat.enemies.clear()
	arena.react(combat.events)
	arena.sync(1.0)
	eq(views[0].eyes_kind, &"granchio")
	eq(views[1].eyes_kind, FalseEyes.seen_as(combat.state, &"granchio"))
	_free()


## Un combattimento ripreso a metà si vede subito giusto.
func test_resumed_fight() -> void:
	var arena := await _arena()
	var combat := _combat(MAP_NIGHT)
	var seen := combat.spawn(&"falena", 0.3, combat.light + 1.0)
	var unseen := combat.spawn(&"falena", 1.3, combat.light + 1.0)
	seen.entered = true
	arena.bind(combat)
	arena.sync(1.0)
	eq([arena.views[seen.uid].eyes_kind, arena.views[unseen.uid].eyes_kind],
			[&"falena", FalseEyes.seen_as(combat.state, &"falena")])
	_free()


func test_bosses_larvae_and_other_modes_tell_the_truth() -> void:
	var arena := await _arena()
	for night: int in [MAP_NIGHT, 0, 6]:
		var combat := _combat(night)
		arena.bind(combat)
		var kinds: Array[StringName] = Db.ids(&"boss") + ([&"larva"] as Array[StringName])
		if night != MAP_NIGHT:
			kinds += FalseEyes.kinds()
		for kind in kinds:
			var e := combat.spawn(kind, 0.3, 13.0)
			arena.sync(1.0)
			eq([arena.views[e.uid].eyes_kind, arena.views[e.uid].eyes.texture], [kind, load("res://art/%s_occhi.png" % kind)])
	_free()


## Nell'anteprima gli occhi sono già quelli da vedere: non si scambiano due volte, e nessuno finisce sotto i comandi.
func test_preview() -> void:
	var arena := await _arena()
	var combat := _combat(MAP_NIGHT)
	arena.bind(combat)
	var s := combat.state
	arena.room_px = 135.0
	for turn: float in [0.0, PI / 2.0, PI, -PI / 2.0, 1.1]:
		var p := RoundGen.preview(s)
		p.merge({side = turn, bosses = [&"banco"] as Array[StringName], boss_sides = [turn]}, true)
		arena.show_preview(p, true)
		eq(arena.preview_views.size(), 5)
		var boxes: Array[Rect2] = []
		for view in arena.preview_views:
			ok(view.kind in p.kinds or view.kind == &"banco")
			eq(view.eyes_kind, view.kind)
			var region := EnemyView.eyes_texture(view.kind).region
			var off := region.get_center() - view.eyes.get_rect().size / 2.0
			var box := Rect2(view.position + off - region.size / 2.0, region.size)
			ok(absf(box.get_center().y) + box.size.y / 2.0 <= 135.0, "%.1f: %s fuori" % [turn, view.kind])
			ok(box.get_center().length() > 90.0, "resta lontano dal faro")
			ok(not boxes.any(func(other: Rect2) -> bool: return other.intersects(box)), "%.1f: occhi uno sull'altro" % turn)
			boxes.append(box)
	_free()


## Nelle altre partite i posti sono quelli di sempre, comunque sia alto il campo.
func test_preview_elsewhere_does_not_move() -> void:
	var play := await _play(1)
	var p := RoundGen.preview(play.controller.state)
	for i in Arena.PREVIEW_PLACES.size():
		var place := Arena.PREVIEW_PLACES[i]
		eq(play.arena.preview_views[i].position, Vector2.from_angle(p.side + deg_to_rad(place.x)) * place.y * Arena.PX_PER_M)
	eq(play.get_node("%Waves").visible, false)
	_free()


## Persa la partita, dal buio guardano creature vere: anche quelle dei round in cui si è attirata la pesante.
func test_defeat_shows_real_eyes() -> void:
	for number in 12:
		var arena := await _arena()
		var combat := _combat(MAP_NIGHT, number)
		var s := combat.state
		s.round = 3
		s.map.heavies.assign([1, 2])
		s.phase = &"lost"
		var met: Array[StringName] = [&"granchio"]
		for round_number: int in [1, 2]:
			var past := RunState.new_run(number, MAP_NIGHT)
			past.round = round_number
			for group: Dictionary in RoundGen.generate(past, true).groups:
				met.append_array(group.enemies)
		arena.bind(combat)
		var e := combat.spawn(&"granchio", 0.3, combat.light + 2.0)
		arena.sync(1.0)
		var ending := Ending.open(arena, s, combat.light)
		eq(arena.views[e.uid].eyes_kind, FalseEyes.seen_as(s, &"granchio"), "finché cade")
		ending.finish()
		eq(arena.views[e.uid].eyes_kind, &"granchio")
		for view in arena._watching:
			ok(view.kind in met, "%s non era arrivata" % view.kind)
			eq(view.eyes_kind, view.kind)
		_free()


## Anche il verso mente, se no si saprebbe subito chi arriva.
func test_call_matches_the_eyes() -> void:
	_open_viewport(CANVASES[1])
	var sfx := Sfx.new()
	_viewport.add_child(sfx)
	for night: int in [MAP_NIGHT, 0]:
		for kind in FalseEyes.kinds():
			var combat := _combat(night)
			combat.spawn(kind, 0.0, 14.0)
			sfx.react(combat.events, combat)
			eq(sfx.voices_of("verso_" + FalseEyes.seen_as(combat.state, kind)).size(), 1, "%d %s" % [night, kind])
			for voice in sfx._voices:
				voice.player.stop()
	_free()


# --- Attrezzi ---

func _arena() -> Arena:
	_open_viewport(CANVASES[1])
	var arena: Arena = load("res://view/arena.tscn").instantiate()
	_viewport.add_child(arena)
	arena.set_process(false)
	await _settle()
	return arena


func _view(arena: Arena, kind: StringName) -> EnemyView:
	var view: EnemyView = load("res://view/enemy_view.tscn").instantiate()
	arena.add_child(view)
	view.setup(kind)
	return view


func _eyes(view: EnemyView) -> Array:
	return [view.eyes.frame, view.eyes.global_position, view.eyes.flip_h, view.eyes.get_rect()]


## Un combattimento vuoto: i nemici li mette la prova.
@warning_ignore("shadowed_global_identifier")
func _combat(night: int, seed := 3) -> Combat:
	var s := RunState.new_run(seed, night)
	s.char_order = TEAM.duplicate()
	s.phase = &"combat"
	return Combat.new(s, {groups = [], bosses = [] as Array[StringName]})


func _put(combat: Combat, e: Enemy, r: float) -> void:
	e.r = r
	e.prev_r = r
	combat._update_light()
