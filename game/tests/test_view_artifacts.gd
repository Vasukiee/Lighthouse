extends BandsCase
## Gli artefatti sul campo: spec "Artefatti e inventario", cosa si vede.

const FRAME_S := 1.0 / 60.0
const HERO := &"guardiano"
## Quelli che agiscono per un po', e gli altri.
const LASTING: Array[StringName] = [&"razzo", &"cassa_di_sale", &"lanterna_rossa", &"ampolla"]


## Prende nota dell'opacità di ogni colore dei segni brevi.
class WatchedEffects extends Effects:
	var alphas: Array[float] = []

	func _tint(color: Color, alpha: float) -> Color:
		var result := super(color, alpha)
		alphas.append(result.a)
		return result


## Ognuno lascia un segno; chi dura si vede finché agisce, poi sfuma.
func test_each_leaves_a_sign() -> void:
	for id in Db.ids(&"artefatti"):
		var arena := await _arena()
		var c := _using(id)
		arena.bind(c)
		_show(arena, c)
		eq(id in arena.effects.kinds() or arena.effects.shown_lasting() == id, true, id)
		eq(arena.effects.shown_lasting(), id if id in LASTING else &"", id)
		if id in LASTING:
			for i in roundi(Db.artifact(id).durata_s / TICK) - 1:
				c.step()
				_show(arena, c)
				eq(arena.effects.shown_lasting(), id, "%s: passo %d" % [id, i])
			c.step()
			_show(arena, c)
			_run_effects(arena, Effects.LASTING_FADE_S.x)
			eq(arena.effects.shown_lasting(), &"", "%s: finito" % id)
		else:
			_run_effects(arena, Effects.DURATIONS[id])
			eq(id in arena.effects.kinds(), false)
		arena.free()


## Al combattimento dopo non resta nulla di quello prima.
func test_nothing_is_left_for_the_next_fight() -> void:
	var arena := await _arena()
	var c := _using(&"lanterna_rossa")
	arena.bind(c)
	_show(arena, c)
	arena.show_preview({})
	arena.advance(FRAME_S)
	eq(arena.effects.shown_lasting(), &"")
	arena.free()


## Il raggio esce dalla luce solo mentre agisce il Razzo, e non oltre il punto a cui arriva.
func test_beam_beyond_the_light() -> void:
	var arena := await _arena()
	var c := _using(&"razzo")
	arena.bind(c)
	var lit_px := c.light * Arena.PX_PER_M
	_show(arena, c)
	arena.effects.beam_half_px = 6.0
	var reached := _reach(arena.effects.beam_outline(Vector2(400, 0)))
	near(reached, lit_px + 1.5 * Arena.PX_PER_M, 0.5)
	while c.artifact_ticks > 0:
		c.step()
	_show(arena, c)
	near(_reach(arena.effects.beam_outline(Vector2(400, 0))), lit_px, 0.5)
	# Con la sola carta che colpisce al buio il disegno resta quello di sempre.
	c.state.cards.append(&"occhio_nel_buio")
	ok(c.attacks.beyond_light_m() > 0.0)
	_show(arena, c)
	near(_reach(arena.effects.beam_outline(Vector2(400, 0))), lit_px, 0.5)
	arena.free()


## Con meno lampi nessun segno breve comincia o resta forte, e ciò che dura compare piano.
func test_gentle_only_fades() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for id: StringName in Effects.ARTIFACTS:
		var effects := WatchedEffects.new()
		tree.root.add_child(effects)
		effects.gentle = true
		effects.set_light(80.0)
		effects.add(id, Vector2.ZERO)
		await tree.process_frame
		var last: float = effects.alphas.max()
		ok(last < 0.05, "%s: comincia a %.2f" % [id, last])
		var most := 0.0
		while id in effects.kinds():
			effects.alphas.clear()
			effects.advance(FRAME_S)
			await tree.process_frame
			var now: float = 0.0 if effects.alphas.is_empty() else effects.alphas.max()
			ok(absf(now - last) <= 0.06, "%s: salta di %.2f" % [id, absf(now - last)])
			most = maxf(most, now)
			last = now
		ok(most > 0.25 and most <= Effects.GENTLE_GLOW, "%s: %.2f" % [id, most])
		effects.free()


func _reach(outline: PackedVector2Array) -> float:
	var result := 0.0
	for point in outline:
		result = maxf(result, point.length())
	return result


func _show(arena: Arena, c: Combat) -> void:
	arena.react(c.events)
	c.events.clear()
	arena.sync(1.0)
	arena.advance(FRAME_S)


func _run_effects(arena: Arena, seconds: float) -> void:
	for i in ceili(seconds / FRAME_S) + 1:
		arena.advance(FRAME_S)


## Un combattimento in cui l'artefatto è appena stato usato, con qualcuno per cui serve ovunque.
func _using(id: StringName) -> Combat:
	var c := _combat(HERO, &"media")
	c.state.artifact = id
	c.state.hp = 60.0
	for r: float in [1.0, 2.5, 4.5, c.light - 0.5, c.light + 1.0]:
		_dummy(c, r)
	c.attackers_enabled = id == &"conchiglia"
	c.step()
	c.attackers_enabled = true
	if id == &"cassa_di_sale":
		c.spawn(&"naufrago", 1.0, 3.5)
		c.step()
	c.events.clear()
	eq(c.use_artifact(), true, id)
	return c


func _arena() -> Arena:
	var arena: Arena = load("res://view/arena.tscn").instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(arena)
	await (Engine.get_main_loop() as SceneTree).process_frame
	arena.set_process(false)
	return arena
