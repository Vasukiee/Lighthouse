extends PlayCase
## Il coro dei Naufraghi: quando capita, una voce in meno per ognuno che cade, il boccale, e il combattimento che non cambia.


func _init() -> void:
	Shanty.always = false


func test_it_is_rare_and_always_the_same() -> void:
	var s := RunState.new_run(1)
	var sung := 0
	for i in 6000:
		s.seed = i * 7919
		var count := Shanty.singers(s)
		if count > 0:
			sung += 1
			eq(Shanty.singers(s), count, "riaperta la partita cantano ancora")
			ok(count >= Shanty.ENOUGH)
	# Al primo round i Naufraghi sono sempre abbastanza.
	ok(sung > 80 and sung < 165, "circa uno su cinquanta: %d su 6000" % sung)


## Con il boss mai, in un duello o nella Veglia mai, e mai dove gli occhi mentono: dondolando al buio direbbero chi sono.
func test_where_they_never_sing() -> void:
	Shanty.always = true
	var s := RunState.new_run(1)
	for i in 30:
		s.seed = i
		for number in range(1, 21):
			s.round = number
			var count := Shanty.singers(s)
			ok(count == 0 or count >= Shanty.ENOUGH and not RoundGen.is_boss_round(number))
			if number == 1:
				ok(count > 0)
	var map := RunState.new_run(5, Maps.number(&"luce_falsa"))
	for number in range(1, 5):
		map.round = number
		eq(Shanty.singers(map), 0)
	Shanty.always = false


## Il conto è quello di chi arriva davvero.
func test_the_count_is_right() -> void:
	Shanty.always = true
	for i in 20:
		var s := RunState.new_run(i)
		s.char_order.assign([&"becchino", &"veggente", &"guardiano"])
		s.round = 1 + i % 4
		var count := Shanty.singers(s)
		var c := Combat.new(s, RoundGen.generate(s))
		c.attackers_enabled = false
		var came := 0
		while c.t < 40.0:
			s.hp = 1e6
			c.step()
			for event in c.events:
				came += int(event.type == &"spawn" and event.enemy.kind == Shanty.WHO)
			c.events.clear()
		eq(count, came if came >= Shanty.ENOUGH else 0)
	Shanty.always = false


func test_every_fall_is_a_voice_less() -> void:
	for all: int in [5, 6, 10, 17]:
		var before := INF
		for left in range(all, -1, -1):
			var sum := 0.0
			for level in Shanty.voices(left, all):
				ok(level >= 0.0 and level <= 1.0)
				sum += level
			ok(before - sum > 0.24, "%d su %d: chi è caduto deve mancare" % [left, all])
			before = sum
		eq(Shanty.voices(all, all), [1.0, 1.0, 1.0, 1.0, 1.0] as Array[float])
		eq(Shanty.voices(1, all), [1.0, 0.0, 0.0, 0.0, 0.0] as Array[float], "l'ultimo canta da solo")
		eq(Shanty.voices(0, all), [0.0, 0.0, 0.0, 0.0, 0.0] as Array[float])


## Le tracce sono lunghe uguali, a giri interi, e sono quante le voci.
func test_the_tracks() -> void:
	var ids: Array = Music.PARTS[Shanty.SONG]
	eq(ids.size(), Shanty.voices(1, 5).size())
	var lengths := {}
	for id: StringName in ids:
		lengths[(load(Music.path_of(id)) as AudioStreamOggVorbis).get_length()] = true
	eq(lengths.size(), 1, "lunghe uguali")
	var laps: float = lengths.keys()[0] * 2.0 / Shanty.BEAT_S / Singer.STEPS.size()
	near(laps, roundf(laps), 0.01, "quando ricomincia non salta una posa")


func test_the_drawing() -> void:
	eq(range(Singer.POSES).filter(func(i: int) -> bool: return i not in Singer.STEPS), [], "nessuna posa inutile")
	var size := Singer.PICTURE.get_size()
	eq([int(size.x) % Singer.POSES, int(size.y) % EnemyView.BODY_FRAMES], [0, 0])
	var usual := EnemyView.art(Shanty.WHO, "corpo").get_size() / Vector2(EnemyView.BODY_FRAMES, 1)
	ok(size.x / Singer.POSES >= usual.x and size.y / EnemyView.BODY_FRAMES >= usual.y)
	# Il centro è lo stesso: con una misura pari e una dispari starebbero a mezzo pixel.
	eq([int(size.x / Singer.POSES - usual.x) % 2, int(size.y / EnemyView.BODY_FRAMES - usual.y) % 2], [0, 0])
	eq([Singer.sway_at(0.0).x, Singer.sway_at(1.0).x, Singer.sway_at(3.0).x], [0.0, 3.0, -3.0], "a tempo, da una parte e dall'altra")


## Nel round vero: tutti con il boccale, gli altri no, gli occhi insieme al corpo, e finché non cade l'ultimo il brano resta.
func test_a_round_with_the_choir() -> void:
	Shanty.always = true
	var play := await _play(1)
	_ignite(play)
	_run(play, Play.START_S + 0.5)
	var c := play.controller.combat
	c.attackers_enabled = false
	c.state.hp = 1e6
	var total := Shanty.singers(c.state)
	var other := c.spawn(&"levriero", 1.0, 9.0)
	_run(play, 1.0)
	var shanty := play._shanty
	eq([shanty.total, shanty.left], [total, total], "contano anche quelli che devono arrivare")
	for e in c.enemies:
		var view := play.arena.views[e.uid]
		eq(view._singer != null, e != other)
		eq(view.body.self_modulate.a, 1.0 if e == other else 0.0)
	var one: Enemy = c.enemies.filter(func(e: Enemy) -> bool: return e.kind == Shanty.WHO)[0]
	var view := play.arena.views[one.uid]
	view.animate(0.0)
	var before := [view.body.position, view.eyes.position]
	view.sing(1.0)
	eq([view.body.position, view.eyes.position], [before[0] + Singer.sway_at(1.0), before[1] + Singer.sway_at(1.0)])
	eq([view._singer.frame_coords, view._singer.flip_h], [Vector2i(Singer.Pose.HIGH, view.body.frame), view.body.flip_h])
	var lit_px: float = EnemyView.BODY_MATERIAL.get_shader_parameter("light_px")
	for away: float in [lit_px + 5.0, lit_px - 5.0]:
		view.position = Vector2(away, 0.0)
		view.sing(1.0)
		eq(view._singer.z_index, BossDeath.BLACK_Z if away > lit_px else EnemyView.BODY_Z, "al buio s'intravede, alla luce sta sotto il faro")
	view.animate(0.0)
	view.startle()
	view.animate(0.0)
	view.sing(1.0)
	eq([view._singer.frame_coords.x, view.body.position], [Singer.Pose.LOW, before[0]], "chi è sorpreso si ferma")
	var songs := {}
	while c.t < 30.0:
		_run(play, 0.5)
		songs[shanty.follow(0.0, c, play.arena.views, 0.0)] = true
	eq(songs.keys(), [Shanty.SONG], "tra un gruppo e l'altro non smette")
	eq(c.enemies.size(), total + 1)
	for left in range(total - 1, -1, -1):
		var falling: Enemy = c.enemies.filter(func(e: Enemy) -> bool: return e.kind == Shanty.WHO)[0]
		c.damage(falling, 1e6, &"becchino")
		_run(play, FRAME_S)
		eq(shanty.left, left)
		eq(shanty.levels(), Shanty.voices(left, total))
	eq(shanty.follow(0.0, c, play.arena.views, 0.0), Shanty.SONG, "un attimo di silenzio")
	_run(play, Shanty.HUSH_S + 0.1)
	eq(shanty.follow(0.0, c, play.arena.views, 0.0), &"")
	_free()
	Shanty.always = false


## Il faro cade: la musica finisce lì, e chi resta alza il boccale.
func test_they_toast_to_the_fallen_tower() -> void:
	Shanty.always = true
	var play := await _play(1)
	_ignite(play)
	_run(play, Play.START_S + 1.0)
	var c := play.controller.combat
	c.finished = true
	eq(play._shanty.follow(FRAME_S, c, play.arena.views, 0.3), &"")
	for uid in play.arena.views:
		eq(play.arena.views[uid]._singer.frame_coords.x, Singer.Pose.HIGH)
	_free()
	Shanty.always = false


## Stesso seme, con e senza coro: lo stato, i nemici e il conto dei caduti sono uguali fino all'ultimo.
func test_the_fight_is_the_same() -> void:
	var ends := []
	for on: bool in [false, true]:
		Shanty.always = on
		var play := await _play(1)
		_ignite(play)
		_run(play, Play.START_S + 0.1)
		var c := play.controller.combat
		var story := []
		for i in 24:
			_run(play, 1.0)
			story.append([c.tick, c.tally.duplicate(true), c.enemies.map(func(e: Enemy) -> Array: return [e.uid, e.kind, e.r, e.angle, e.hp])])
		eq(play._shanty.total > 0, on)
		ends.append([story, c.state.to_dict(), c.events, play.controller._saved()])
		_free()
	eq(ends[0], ends[1])
	Shanty.always = false


## Chiusa l'app a metà round e riaperta, cantano ancora, e mancano le stesse voci.
func test_it_goes_on_after_a_break() -> void:
	Shanty.always = true
	var store := SaveStore.new(temp_dir())
	var c := RunController.new(store)
	c.start(3)
	c.choose_order([&"becchino", &"veggente", &"guardiano"] as Array[StringName])
	c.choose_card(c.state.offered[0])
	eq(c.ignite(), true)
	for i in 600:
		if c.combat.tally.get(Shanty.WHO, {}).get("kills", 0) >= 2:
			break
		c.combat.step()
	c.save_fight()
	var resumed := RunController.new(store)
	eq(resumed.resume(), true)
	ok(resumed.combat != c.combat)
	var views: Dictionary[int, EnemyView] = {}
	var counts := []
	for fight: Combat in [c.combat, resumed.combat]:
		var shanty := Shanty.new()
		shanty.follow(FRAME_S, fight, views, 0.0)
		counts.append([shanty.total, shanty.left])
	ok(counts[0][1] > 0 and counts[0][1] <= counts[0][0] - 2, "%s" % [counts])
	eq(counts[1], counts[0])
	Shanty.always = false
