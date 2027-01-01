extends BandsCase
## Il Pescatore sul campo: fiocina, lenza, rete e cima, e chi resta a bocca aperta.

const FRAME_S := 1.0 / 60.0
const TEAM: Array[StringName] = [&"pescatore", &"veggente", &"cerusico"]


## Chi l'amo coglie mentre scatta spalanca gli occhi sotto il "?!"; poi tutto torna com'era.
func test_startled() -> void:
	for kind: StringName in Db.ids(&"nemici") + Db.ids(&"boss"):
		var c := _with_team(TEAM)
		var arena := await _arena(c)
		var e := _dummy_of(c, kind)
		arena.sync(1.0)
		var view := arena.views[e.uid]
		var eyes := view.eyes.texture
		arena.react([{type = &"hook", uid = e.uid, caught = false}])
		eq(view.is_startled(), false, "%s: preso senza scatto" % kind)
		arena.react([{type = &"hook", uid = e.uid, caught = true}])
		eq([view.is_startled(), view.startle_mark().visible], [true, true], kind)
		ok(view.eyes.texture != eyes, "%s: occhi spalancati" % kind)
		eq(view.eyes.texture.get_size(), eyes.get_size(), kind)
		_pass(arena, FRAME_S * 8)
		var top := view.position.y - view.body.texture.get_height() / 2.0
		ok(view.position.y + view.startle_mark().position.y < top, "%s: sopra la testa" % kind)
		_pass(arena, EnemyView.STARTLE_S)
		eq([view.is_startled(), view.startle_mark().visible, view.eyes.texture], [false, false, eyes], kind)
		arena.free()


## Ogni occhio spalancato è più grande di com'era.
func test_wide_eyes_are_wider() -> void:
	for look: String in Array(DirAccess.get_files_at("res://art")).filter(
			func(file: String) -> bool: return file.ends_with("_occhi_spalancati.png")):
		var wide := _lit_pixels(look)
		var plain := _lit_pixels(look.replace("_spalancati", ""))
		ok(wide > plain, "%s: %d, prima %d" % [look, wide, plain])


## Dura uguale a ogni velocità, e con "Meno lampi" il segno non salta: sfuma e basta.
func test_startle_keeps_its_time() -> void:
	for speed: int in [1, 4]:
		for gentle: bool in [false, true]:
			var c := _with_team(TEAM)
			var arena := await _arena(c)
			arena.pace.speed = speed
			arena.gentle = gentle
			var e := _dummy_of(c, &"levriero")
			arena.sync(1.0)
			var view := arena.views[e.uid]
			view.gentle = gentle
			arena.react([{type = &"hook", uid = e.uid, caught = true}])
			var places := {}
			var lasted := 0.0
			while view.is_startled() and lasted < 5.0:
				places[view.startle_mark().position] = true
				arena.advance(FRAME_S)
				lasted += FRAME_S
			near(lasted, EnemyView.STARTLE_S, 0.03, "×%d" % speed)
			eq(places.size() == 1, gentle, "fermo solo con Meno lampi")
			arena.free()


## A ×4 i "?!" non arrivano più fitti che a ×2, ma la lenza c'è per tutti.
func test_startles_are_thinned() -> void:
	var c := _with_team(TEAM)
	var arena := await _arena(c)
	arena.pace.speed = 4
	var all: Array[Enemy] = []
	for i in 2:
		all.append(_dummy_of(c, &"levriero", i * PI))
	arena.sync(1.0)
	for e in all:
		e.hook_t = 1.0
		e.stun_t = 1.0
		arena.react([{type = &"hook", uid = e.uid, caught = true}])
		_pass(arena, FRAME_S)
	arena.sync(1.0)
	eq(all.map(func(e: Enemy) -> bool: return arena.views[e.uid].is_startled()), [true, false])
	eq(arena.effects.lines.size(), 2)
	arena.free()


## La lenza sta tesa finché tiene, segue chi ha preso, poi si allenta. Sotto non si apre nessuna fossa.
func test_line_while_hooked() -> void:
	var c := _with_team(TEAM)
	c.attacks._attack_t = INF
	var arena := await _arena(c)
	var e := _walker(c, 8.01, &"levriero")
	var held := 0
	while not e.entered:
		_step(arena, c)
	eq(e.hook_t > 0.0, true, "agganciato")
	while e.hook_t > Combat.EPSILON:
		eq(arena.effects.lines.size(), 1)
		eq(arena.effects.lines[0][0], arena.views[e.uid].position)
		eq(arena.effects.pits.size(), 0, "niente fossa")
		held += 1
		_step(arena, c)
	ok(held > 10, "%d passi" % held)
	eq(arena.effects.lines.size(), 0)
	ok(&"slack" in arena.effects.kinds(), "si allenta")
	for i in 5:
		eq(arena.effects.pits.size(), 0, "niente fossa nemmeno dopo")
		_step(arena, c)
	arena.free()


## Chi muore agganciato la lascia andare; un combattimento ripreso la ritrova già tesa.
func test_line_ends_with_its_prey() -> void:
	var c := _with_team(TEAM)
	var e := _dummy_of(c, &"levriero")
	e.hook_t = 1.0
	e.stun_t = 1.0
	var arena := await _arena(c)
	arena.sync(1.0)
	eq(arena.effects.lines.size(), 1)
	eq(arena.effects.lines[0][1], INF, "già tesa")
	c.enemies.clear()
	arena.sync(1.0)
	eq(arena.effects.lines.size(), 0)
	ok(&"slack" in arena.effects.kinds())
	arena.free()


## La rete si vede per un tempo che si fa notare anche a ×4, quando il gioco l'ha già lasciato andare.
func test_net_on_the_edge() -> void:
	for speed: int in [1, 4]:
		var c := _with_team([&"veggente", &"pescatore", &"cerusico"])
		c.attacks._attack_t = INF
		var arena := await _arena(c)
		arena.pace.speed = speed
		var e := _walker(c, c.light - 0.01)
		e.data = e.data.merged({velocita = 0.0}, true)
		var shown := 0.0
		for i in 240:
			if i % (4 / speed) == 0:
				_step(arena, c, 0.0)
			arena.advance(FRAME_S)
			arena.sync(1.0)
			if not arena.effects.nets.is_empty():
				shown += FRAME_S
				eq(arena.effects.pits.size(), 0, "niente fossa")
		ok(shown >= Arena.NET_LEAST_S - 2.0 * FRAME_S and shown < 1.1, "×%d: %.2f s" % [speed, shown])
		arena.free()


## La cima lega chi arriva al faro finché resta fermo.
func test_lifeline() -> void:
	var c := _with_team([&"cerusico", &"pescatore", &"veggente"], &"larga", [&"cima_di_salvataggio"])
	c.attacks._attack_t = INF
	var arena := await _arena(c)
	var e := _walker(c, 0.6)
	e.bands_entered.assign(Bands.ALL)
	var tied := 0
	for i in 200:
		_step(arena, c)
		eq(arena.effects.moorings.size(), int(e.uid in arena._moored and e.stun_t > Combat.EPSILON))
		tied += arena.effects.moorings.size()
	ok(tied > 5, "%d passi" % tied)
	arena.free()


## Il suo colpo è la fiocina, e si sente con la sua voce; l'amo ne ha un'altra.
func test_harpoon() -> void:
	var c := _with_team(TEAM)
	var arena := await _arena(c)
	_dummy_of(c, &"naufrago")
	for i in 200:
		_step(arena, c)
		if &"harpoon" in arena.effects.kinds():
			break
	ok(&"harpoon" in arena.effects.kinds())
	ok(&"cut" not in arena.effects.kinds())
	eq(Sfx.hit_sound(&"pescatore"), &"colpo_pescatore")
	var sfx := Sfx.new()
	arena.add_child(sfx)
	sfx.set_process(false)
	var e := c.enemies[0]
	sfx.react([{type = &"hook", uid = e.uid, caught = true}] as Array[Dictionary], c)
	eq(sfx.voices_of(&"amo").size(), 1)
	sfx.stop_effects()
	arena.free()


# --- Aiuti ---

func _dummy_of(c: Combat, kind: StringName, angle := 0.3) -> Enemy:
	var e := c.spawn(kind, angle, 5.0)
	e.data = e.data.merged({velocita = 0.0, danno = 0}, true)
	e.max_hp = HUGE_HP
	e.hp = HUGE_HP
	e.entered = true
	e.bands_entered.assign(Bands.ALL)
	c.events.clear()
	return e


func _step(arena: Arena, c: Combat, passing := Combat.TICK) -> void:
	c.step()
	var events := c.events.duplicate()
	c.events.clear()
	arena.react(events)
	arena.sync(1.0)
	if passing > 0.0:
		arena.advance(passing)


func _pass(arena: Arena, seconds: float) -> void:
	for i in ceili(seconds / FRAME_S):
		arena.advance(FRAME_S)


func _lit_pixels(file: String) -> int:
	var image: Image = (load("res://art/" + file) as Texture2D).get_image()
	var count := 0
	for y in image.get_height():
		for x in image.get_width():
			count += int(image.get_pixel(x, y).a > 0.9)
	return count


func _arena(c: Combat) -> Arena:
	var tree := Engine.get_main_loop() as SceneTree
	var arena: Arena = load("res://view/arena.tscn").instantiate()
	tree.root.add_child(arena)
	await tree.process_frame
	arena.set_process(false)
	arena.bind(c)
	return arena
