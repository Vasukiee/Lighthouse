extends BandsCase
## Le fasce e le passive sul campo: spec 0.3, sezioni 2, 3 e 6.

const PX_PER_M := Arena.PX_PER_M
const FRAME_S := 1.0 / 60.0
## Quanto sfuma il bordo della luce, e il lato dei quadretti di fog.gdshader, in pixel.
const EDGE_PX := 6.0
const GRAIN_PX := 2.0
## Chi combatte mentre si prova la passiva di un altro.
const HANDS_WITH := &"veggente"
const MARK_WITH := &"guardiano"
const WAVE_WITH := &"becchino"


## Prende nota dell'opacità di ogni colore e di quanto lontano arriva l'onda.
class WatchedEffects extends Effects:
	var alphas: Array[float] = []
	var reached := 0.0

	func _tint(color: Color, alpha: float) -> Color:
		var result := super(color, alpha)
		alphas.append(result.a)
		return result

	func _draw_crest(points: PackedVector2Array, color: Color, width: float) -> void:
		for point in points:
			reached = maxf(reached, point.length() + width / 2.0)
		super(points, color, width)


## Una linea per fascia accesa, dove la fascia finisce. Lente compresa.
func test_lines_are_where_bands_end() -> void:
	var arena := await _arena()
	for lens: int in [0, 3]:
		for mode: StringName in Db.LIGHT_MODES:
			var s := RunState.new_run(1)
			s.light_mode = mode
			s.upgrades[&"lente"] = lens
			arena.set_bands(s.light, [&"cuore"] as Array[StringName])
			_check_lines(arena, s.light, "%s, Lente %d" % [mode, lens])
			eq(_lines(arena).size(), Bands.lit_in(mode).size(), mode)
	arena.free()


## In combattimento contano i metri di adesso, non la luce scelta.
func test_lines_follow_the_real_light() -> void:
	var arena := await _arena()
	var c := _combat(&"becchino")
	arena.bind(c)
	var counts := {}
	for shorter: float in [0.0, 1.0, 2.5, 4.0, 5.0]:
		c.light = maxf(Db.rules().luce.effettiva_min_m, c.state.light - shorter)
		arena.sync(1.0)
		_check_lines(arena, c.light, "meno %s m" % shorter)
		counts[_lines(arena).size()] = true
	eq(counts.size(), 3, "accorciandosi spegne una fascia dopo l'altra")
	arena.free()


## Accendendosi e spegnendosi la luce passa da ogni misura, senza sync().
func test_lines_follow_the_lamp() -> void:
	var arena := await _arena()
	arena.bind(_combat(&"becchino"))
	for i in 81:
		arena.set_light(i / 10.0)
		_check_lines(arena, i / 10.0, "%.1f m" % (i / 10.0))
	arena.free()


func test_home_band_stands_out() -> void:
	var arena := await _arena()
	arena.set_bands(8.0, [&"cuore"] as Array[StringName])
	eq(_home(arena), [&"cuore"])
	arena.set_bands(8.0, [&"centro", &"bordo"] as Array[StringName])
	eq(_home(arena), [&"centro", &"bordo"])
	arena.set_light(7.0)
	eq(_home(arena), [&"centro", &"bordo"], "la luce che cambia non cambia di chi è la fascia")
	for id in HEROES:
		var c := _combat(id)
		arena.bind(c)
		arena.sync(1.0)
		eq(_home(arena), [Db.character(id).fascia], id)
	arena.bind(_combat(&"becchino", &"media", [&"fame_di_terra"]))
	eq(_home(arena), [&"cuore", &"bordo"], "la carta ne aggiunge una")
	arena.free()


## I nomi stanno ognuno nella sua fascia, durano poco e in combattimento non ci sono.
func test_band_names() -> void:
	var arena := await _arena()
	arena.show_preview({})
	for mode: StringName in Db.LIGHT_MODES:
		var light: float = Db.rules().luce.modi[mode].raggio_m
		# Il pannello può dirlo prima che la luce sia cambiata.
		arena.show_band_names()
		arena.set_bands(light, [&"cuore"] as Array[StringName])
		var names := arena.effects.shown_names()
		eq(names.keys(), Bands.lit_in(mode), mode)
		for band: StringName in names:
			eq(Bands.at(names[band].length() / PX_PER_M, light), band, "%s con %s" % [band, mode])
	arena.advance(1.0)
	ok(not arena.effects.shown_names().is_empty(), "si fa in tempo a leggerli")
	arena.advance(1.0)
	eq(arena.effects.shown_names().size(), 0, "poi spariscono")
	arena.show_band_names()
	arena.bind(_combat(&"becchino"))
	eq(arena.effects.shown_names().size(), 0, "comincia il round")
	arena.show_band_names()
	eq(arena.effects.shown_names().size(), 0, "solo in preparazione")
	arena.free()


## Le mani tengono finché il nemico è fermo per loro, a qualunque velocità scorra il gioco.
func test_hands_last_as_long_as_the_hold() -> void:
	for speed: int in [1, 2]:
		var arena := await _arena()
		var c := _combat(HANDS_WITH)
		var held := _dummy(c, PLACES[&"cuore"], 0.0, false)
		var other := _dummy(c, PLACES[&"bordo"], PI, false)
		arena.bind(c)
		var ticker := Ticker.new()
		ticker.speed = speed
		var duration := 0.0
		var seen := 0
		for i in 240:
			var alpha := ticker.advance(c, FRAME_S)
			for event in _events(c, &"hands"):
				eq(event.uid, held.uid)
				duration = event.duration_s
			arena.react(c.events)
			c.events.clear()
			arena.sync(alpha)
			arena.advance(FRAME_S)
			seen += int(arena.views[held.uid].is_held())
			eq(arena.views[other.uid].is_held(), false, "solo chi è nel Cuore")
			eq(arena.effects.pits.size(), 0, "non è una Fossa")
		ok(duration > 0.0)
		near(seen * FRAME_S * speed, duration, 3.0 * TICK, "velocità %d" % speed)
		arena.free()


func test_hands_go_when_it_dies() -> void:
	var arena := await _arena()
	var c := _combat(HANDS_WITH)
	var e := _dummy(c, PLACES[&"cuore"], 0.0, false)
	arena.bind(c)
	_show_step(arena, c)
	var view := arena.views[e.uid]
	eq(view.is_held(), true)
	_kill(c, e)
	arena.react(c.events)
	c.events.clear()
	arena.sync(1.0)
	eq(view.is_held(), false)
	arena.free()


## La Fossa di chi combatte resta una fossa. Le mani restano finché tengono, anche se la luce si ritira.
func test_hands_are_not_the_pit() -> void:
	var arena := await _arena()
	var c := _combat(&"becchino")
	var e := _dummy(c, PLACES[&"cuore"])
	e.stun_t = 1.0
	arena.bind(c)
	arena.sync(1.0)
	eq([arena.views[e.uid].is_held(), arena.effects.pits.size()], [false, 1])
	c = _combat(HANDS_WITH)
	e = _dummy(c, PLACES[&"cuore"], 0.0, false)
	arena.bind(c)
	_show_step(arena, c)
	eq(arena.views[e.uid].is_held(), true)
	c.light = PLACES[&"cuore"] - 0.1
	arena.sync(1.0)
	eq(arena.views[e.uid].is_held(), true, "la luce si è ritirata, ma è ancora fermo")
	e.stun_t = 0.0
	arena.sync(1.0)
	eq(arena.views[e.uid].is_held(), false)
	arena.free()


## Mani e segno stanno sopra la nebbia e sotto gli occhi. Al buio le mani restano, ma deboli.
func test_passive_layers() -> void:
	var arena := await _arena()
	var c := _combat(HANDS_WITH)
	for kind: StringName in Db.ids(&"nemici") + Db.ids(&"boss"):
		c.spawn(kind, 0.0, 3.0)
	arena.bind(c)
	arena.sync(0.0)
	for view: EnemyView in arena.views.values():
		var kind := view.kind
		view.grab(1.0)
		view.hold(0.5)
		view.marked = true
		var hands := view.hands()
		ok(hands.size() >= 2, "%s: %d mani" % [kind, hands.size()])
		for hand in hands:
			eq(hand.material, EnemyView.HANDS_MATERIAL, "%s: al buio sono deboli" % kind)
			ok(_layer(hand) > _layer(arena.fog) and _layer(hand) < _layer(view.eyes), kind)
			ok(hand.position.y > 0.0, "%s: ai piedi" % kind)
		ok(_layer(view.mark) > _layer(arena.fog) and _layer(view.mark) < _layer(view.eyes), kind)
		ok(view.mark.material == null, "%s: il segno si vede anche al buio" % kind)
		ok(view.mark.position.y + view.mark.get_rect().end.y <= view.eyes.get_rect().position.y + 3.0,
				"%s: sopra la testa" % kind)
	arena.free()


## Il segno resta ovunque vada, e al buio il corpo è coperto come prima.
func test_mark_stays_in_the_dark() -> void:
	var arena := await _arena()
	var c := _combat(MARK_WITH)
	var e := _dummy(c, PLACES[&"centro"], 0.0, false)
	var other := _dummy(c, PLACES[&"bordo"], PI, false)
	arena.bind(c)
	_show_step(arena, c)
	var view := arena.views[e.uid]
	eq([view.marked, view.mark.visible], [true, true])
	eq(arena.views[other.uid].mark.visible, false)
	e.r = PLACES[&""]
	e.prev_r = e.r
	arena.sync(1.0)
	arena.advance(3.0)
	eq(view.mark.visible, true, "anche al buio")
	eq(view.body.material, EnemyView.BODY_MATERIAL)
	arena.free()


## Chi combatte non aiuta: se tocca alla Veggente non c'è nessun Marchio da mostrare.
func test_no_mark_without_the_passive() -> void:
	var arena := await _arena()
	var c := _combat(&"veggente")
	var e := _dummy(c, PLACES[&"centro"], 0.0, false)
	arena.bind(c)
	_show_step(arena, c)
	eq([e.marked, arena.views[e.uid].mark.visible], [true, false])
	arena.free()


## Ripreso un combattimento non arrivano gli eventi di prima: segni e mani ci sono lo stesso, già fermi.
func test_resumed_fight_shows_them_at_once() -> void:
	var arena := await _arena()
	var c := _combat(MARK_WITH)
	var e := _dummy(c, PLACES[&"centro"], 0.0, false)
	c.step()
	c.events.clear()
	arena.bind(c)
	arena.sync(1.0)
	var mark := arena.views[e.uid].mark
	eq([mark.visible, mark.scale, mark.modulate.a], [true, Vector2.ONE, 1.0])
	c = _combat(HANDS_WITH)
	e = _dummy(c, PLACES[&"cuore"], 0.0, false)
	c.step()
	c.events.clear()
	arena.bind(c)
	arena.sync(1.0)
	eq(arena.views[e.uid].is_held(), true)
	arena.free()


## L'onda sta dove il nemico è entrato nel Bordo.
func test_wave_is_where_it_pushes() -> void:
	var arena := await _arena()
	var c := _combat(WAVE_WITH)
	var e := _dummy(c, c.light - 0.1, 2.0, false)
	arena.bind(c)
	arena.sync(1.0)
	c.step()
	eq(_events(c, &"wave").size(), 1)
	arena.react(c.events)
	c.events.clear()
	var waves := arena.effects._marks.filter(func(mark: Dictionary) -> bool: return mark.kind == &"wave")
	eq(waves.size(), 1)
	near(angle_difference(waves[0].at.angle(), e.angle), 0.0)
	near(waves[0].at.length(), (c.light - 0.1) * PX_PER_M, 1.0)
	arena.free()


## Una larva nata ed entrata nello stesso fotogramma non ha ancora un disegno: l'onda sì.
func test_wave_before_the_first_frame() -> void:
	var arena := await _arena()
	var c := _combat(WAVE_WITH)
	arena.bind(c)
	arena.sync(1.0)
	_dummy(c, PLACES[&"bordo"], 1.0, false)
	c.step()
	arena.react(c.events)
	eq(arena.effects.kinds().count(&"wave"), 1)
	arena.free()


## Le onde di chi è spinto insieme si vedono insieme a ogni velocità. A ×4 un altro gruppo spinto subito dopo tace, ma
## anche lui per intero.
func test_waves_of_a_group_are_shown_together() -> void:
	for speed: int in [1, 2, 4]:
		var arena := await _arena()
		arena.pace.speed = speed
		var c := _combat(WAVE_WITH)
		arena.bind(c)
		var seen: Array[int] = []
		for angle: float in [1.0, -2.0]:
			for r: float in [7.9, 8.6, 10.5]:
				_dummy(c, r, angle, false)
			arena.sync(1.0)
			c.step()
			arena.react(c.events)
			c.events.clear()
			seen.append(arena.effects.kinds().count(&"wave"))
		eq(seen, [3, 3 if speed == 4 else 6], "×%d" % speed)
		arena.free()


## Nel buio l'onda non arriva mai, nemmeno se intanto la luce si accorcia. Con meno lampi è un anello che
## sfuma: parte da zero, resta debole e non salta.
func test_wave_stays_in_the_light() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for gentle: bool in [false, true]:
		for light: float in [96.0, 60.0]:
			var effects := WatchedEffects.new()
			effects.gentle = gentle
			tree.root.add_child(effects)
			effects.set_light(96.0)
			effects.add(&"wave", Vector2(0, 95))
			await tree.process_frame
			effects.set_light(light)
			var label := "meno lampi %s, luce %s" % [gentle, light]
			var last: float = 0.0 if effects.alphas.is_empty() else effects.alphas.max()
			ok(last < 0.05 or not gentle, "%s: comincia a %.2f" % [label, last])
			var jump := 0.0
			var most := 0.0
			while &"wave" in effects.kinds():
				effects.alphas.clear()
				effects.reached = 0.0
				effects.advance(FRAME_S)
				await tree.process_frame
				var now: float = 0.0 if effects.alphas.is_empty() else effects.alphas.max()
				jump = maxf(jump, absf(now - last))
				most = maxf(most, now)
				last = now
				ok(effects.reached <= light, "%s: arriva a %.1f" % [label, effects.reached])
			ok(most > 0.3, "%s: si vede, %.2f" % [label, most])
			if gentle:
				ok(most <= Effects.GENTLE_GLOW, "%s: %.2f" % [label, most])
				ok(jump <= 0.05, "%s: salta di %.2f" % [label, jump])
			effects.free()


## Con meno lampi il segno compare piano e senza ingrandirsi.
func test_gentle_mark_fades_in() -> void:
	for gentle: bool in [false, true]:
		var arena := await _arena()
		arena.gentle = gentle
		var c := _combat(MARK_WITH)
		var e := _dummy(c, PLACES[&"centro"], 0.0, false)
		arena.bind(c)
		arena.sync(1.0)
		_show_step(arena, c)
		var mark := arena.views[e.uid].mark
		eq([mark.scale == Vector2.ONE, mark.modulate.a < 0.1], [gentle, gentle])
		var last := mark.modulate.a
		for i in 60:
			arena.advance(FRAME_S)
			ok(mark.modulate.a - last <= 0.05 or not gentle, "mai di colpo")
			last = mark.modulate.a
		eq([mark.scale, mark.modulate.a], [Vector2.ONE, 1.0])
		arena.free()


## Il raggio punta chi è mirato, il primo dei colpiti, anche se un altro è più vicino al faro. E arriva
## fino all'ultimo.
func test_beam_points_at_the_target() -> void:
	var arena := await _arena()
	var c := _combat(&"guardiano")
	var close := _dummy(c, 3.0, 0.08)
	var target := _dummy(c, PLACES[&"bordo"], 0.0)
	arena.bind(c)
	arena.sync(1.0)
	var hits: Array[Dictionary] = []
	for e: Enemy in [target, close]:
		hits.append({type = &"hit", uid = e.uid, amount = 5.0, source = &"guardiano"})
	arena.react(hits)
	eq(arena.effects.kinds(), [&"beam"])
	var end: Vector2 = arena.effects._marks[0].at
	near(end.angle(), target.angle, 0.001)
	near(end.length(), target.r * PX_PER_M, 0.01)
	arena.free()


## Con una direzione ordinata il raggio va da quella parte, e chi ne è preso di striscio non lo piega. Se lì
## non c'è nessuno l'eroe fa da solo, e il raggio torna a puntare il suo bersaglio.
func test_beam_follows_the_ordered_direction() -> void:
	for in_line: bool in [true, false]:
		var arena := await _arena()
		var c := _combat(&"guardiano")
		# Quasi al limite della larghezza, vicino al faro: visto da lì l'angolo è grande.
		var grazed := asin(0.9 * Abilities.beam_half_width_m(c.state) / PLACES[&"cuore"])
		var e := _dummy(c, PLACES[&"cuore"], 1.0 + grazed if in_line else -2.0)
		c.attacks.obey({kind = &"direction", angle = 1.0})
		arena.bind(c)
		arena.sync(1.0)
		eq(_hits(c).size(), 1)
		arena.react(c.events)
		var end: Vector2 = arena.effects._marks[0].at
		near(angle_difference(end.angle(), 1.0 if in_line else e.angle), 0.0, 0.001, "in fila %s" % in_line)
		arena.free()


## Il raggio disegnato è largo quanto quello vero, con Raggio lungo e Cristallo.
func test_beam_is_as_wide_as_the_real_one() -> void:
	var widths := {}
	for level: int in [0, 2]:
		for cards: Array in [[], [&"cristallo"]]:
			var arena := await _arena()
			var c := _combat(&"guardiano", &"larga", cards)
			c.state.hero_upgrades[&"raggio_lungo"] = level
			var e := _dummy(c, PLACES[&"bordo"])
			arena.bind(c)
			arena.sync(1.0)
			arena.react([{type = &"hit", uid = e.uid, amount = 5.0, source = &"guardiano"}] as Array[Dictionary])
			var outline: PackedVector2Array = arena.effects.beam_outline(arena.effects._marks[0].at)
			# I due lati in fondo, dove sta il bersaglio.
			var half := outline[2].distance_to(outline[4]) / 2.0
			near(half, Abilities.beam_half_width_m(c.state) * PX_PER_M, 0.01, "livello %d, %s" % [level, cards])
			widths[snappedf(half, 0.01)] = true
			# La punta sporge oltre il bersaglio, ma non esce dalla luce.
			var near_edge := arena.effects.beam_outline(Vector2(c.light * PX_PER_M - 2.0, 0))
			ok(near_edge[3].length() <= c.light * PX_PER_M, "punta a %.1f px" % near_edge[3].length())
			arena.free()
	eq(widths.size(), 4, "potenziamento e carta si vedono")


## Chi viene colpito sta dentro il raggio disegnato, anche vicino al faro e da ogni lato.
func test_beam_covers_who_it_hits() -> void:
	var arena := await _arena()
	for half: float in [6.0, 20.0]:
		arena.effects.beam_half_px = half
		for turn in 16:
			var way := Vector2.from_angle(TAU * turn / 16.0)
			for reach: float in [6.0, 20.0, 45.0, 90.0]:
				ok(not Geometry2D.triangulate_polygon(arena.effects.beam_outline(way * reach)).is_empty(),
						"non si può disegnare: %d, %.0f px" % [turn, reach])
			for light: float in [48.0, 72.0, 96.0]:
				arena.effects.set_light(light)
				for point in arena.effects.beam_outline(way * (light - 1.0)):
					ok(point.length() <= light + 0.01, "lato %d, largo %.0f: esce dalla luce" % [turn, half])
			var outline := arena.effects.beam_outline(way * 90.0)
			for r: float in [15.0, 24.0, 48.0, 88.0]:
				for side: float in [-0.95, 0.95]:
					ok(Geometry2D.is_point_in_polygon(way * r + way.orthogonal() * half * side, outline),
							"lato %d, a %.0f px, largo %.0f" % [turn, r, half])
	arena.free()


## Il raggio corto sta quasi tutto accanto alla lanterna, 7 px sopra il centro: in nessuna direzione il contorno
## si deve incrociare o lasciare fuori chi è colpito.
func test_beam_from_any_side_and_distance() -> void:
	var arena := await _arena()
	var reaches: Array[float] = []
	for i in 23:
		reaches.append(5.0 + i * 0.5)
	reaches.append_array([20.0, 25.0, 35.0, 50.0, 70.0, 100.0])
	var crossed: Array[String] = []
	var outside: Array[String] = []
	var uncovered: Array[String] = []
	for half: float in [6.0, 9.6, 12.0, 19.2]:
		arena.effects.beam_half_px = half
		for light: float in [21.0, 30.0, 48.0, 96.0, 120.0]:
			arena.effects.set_light(light)
			for degrees in 360:
				var way := Vector2.from_angle(deg_to_rad(degrees))
				for reach in reaches:
					var outline := arena.effects.beam_outline(way * reach)
					if outline.is_empty():
						continue
					var label := "%d°, a %.1f px, largo %.1f, luce %.0f" % [degrees, reach, half, light]
					if Geometry2D.triangulate_polygon(outline).is_empty():
						crossed.append(label)
					for point in outline:
						if point.length() > light + 0.01:
							outside.append(label)
					if reach < light - 0.5 and not Geometry2D.is_point_in_polygon(way * reach, outline):
						uncovered.append(label)
	for found: Array in [["incrociato", crossed], ["fuori dalla luce", outside], ["nemico scoperto", uncovered]]:
		ok(found[1].is_empty(), "%s in %d casi, per esempio %s" % [found[0], found[1].size(), found[1].slice(0, 3)])
	arena.free()


## Un raggio già partito si ritira con la luce, se si accorcia o si spegne: non resta nulla nel buio, e il
## contorno non si incrocia mai.
func test_beam_shrinks_with_the_light() -> void:
	var arena := await _arena()
	for half: float in [6.0, 20.0]:
		arena.effects.beam_half_px = half
		for turn in 16:
			var at := Vector2.from_angle(TAU * turn / 16.0) * 95.0
			for light: float in [96.0, 60.0, 36.0, 24.0, 21.0]:
				arena.effects.set_light(light)
				var outline := arena.effects.beam_outline(at)
				var label := "lato %d, largo %.0f, luce %.0f" % [turn, half, light]
				for point in outline:
					ok(point.length() <= light + 0.01, "%s: arriva a %.1f" % [label, point.length()])
				ok(not Geometry2D.triangulate_polygon(outline).is_empty(), label + ": non si può disegnare")
			for light: float in [6.0, 0.0]:
				arena.effects.set_light(light)
				ok(arena.effects.beam_outline(at).is_empty(), "luce %.0f: troppo poca" % light)
	arena.free()


## Una Falena che entra accorcia la luce, e chi è tenuto sul bordo di Stretta si ritrova al buio. Finché è
## fermo le mani restano accanto a lui, deboli dove è buio: si deve capire perché non si muove.
func test_hands_stay_when_a_moth_shortens_the_light() -> void:
	var arena := await _arena()
	var c := _combat(HANDS_WITH, &"stretta")
	for i in 8:
		_walker(c, c.light + 0.03).angle = TAU * i / 8.0
	_walker(c, c.light + 0.3, &"falena").angle = 0.2
	arena.bind(c)
	var in_dark := 0
	for i in 160:
		_show_step(arena, c)
		for e in c.enemies:
			var view := arena.views[e.uid]
			var held := e.stun_t > Combat.EPSILON
			eq(view.is_held(), held, "%s a %.2f m, luce %.2f" % [e.kind, e.r, c.light])
			if not held or e.r <= c.light:
				continue
			in_dark += 1
			for hand in view.hands():
				var rect := hand.get_rect()
				rect.position += hand.position
				ok(rect.grow(6.0).intersects(view.body.get_rect()), "%s: lontana da chi tiene" % e.kind)
	ok(in_dark > 0, "la Falena ha accorciato la luce durante la presa")
	arena.free()


## Al buio le mani sono deboli, e a faro spento spariscono.
func test_hands_are_faint_in_the_dark() -> void:
	var arena := await _arena()
	arena.set_light(Db.rules().luce.effettiva_min_m)
	var faint: float = EnemyView.HANDS_MATERIAL.get_shader_parameter("dark_alpha")
	ok(faint >= 0.2 and faint <= 0.5, "opacità %.2f" % faint)
	near(EnemyView.HANDS_MATERIAL.get_shader_parameter("light_px"), arena.fog.material.get_shader_parameter("light_px"))
	arena.set_light(0.0)
	near(EnemyView.HANDS_MATERIAL.get_shader_parameter("dark_alpha"), 0.0)
	eq(EnemyView.BODY_MATERIAL.get_shader_parameter("dark_alpha"), null, "i corpi al buio non si vedono mai")
	arena.free()


## Le mani si vedono intere da ogni lato, anche con Stretta: chi entra nel Cuore è sul bordo della luce, e i
## suoi piedi possono essere già al buio. Lo stesso per la terra smossa. Vale anche se la luce si accorcia.
func test_hands_are_all_in_the_light() -> void:
	for mode: StringName in Db.LIGHT_MODES:
		for kind: StringName in Db.ids(&"nemici") + Db.ids(&"boss"):
			var arena := await _arena()
			var c := _combat(HANDS_WITH, mode)
			for i in 12:
				var e := _walker(c, 3.95, kind)
				e.angle = TAU * i / 12.0
				e.data = e.data.merged({velocita = 0.0}, true)
				e.data.erase("accorcia_max_m")
				e.data.erase("fiato")
			arena.bind(c)
			arena.sync(1.0)
			_show_step(arena, c)
			var clods := arena.effects._marks.filter(func(mark: Dictionary) -> bool: return mark.kind == &"clods")
			ok(clods.size() >= 12, "%s, %s: la terra salta" % [mode, kind])
			for mark: Dictionary in clods:
				_check_clods(mark.at, c.light * PX_PER_M - EDGE_PX, "%s, %s" % [mode, kind])
			for light: float in [c.state.light, 4.3, 3.96]:
				c.light = minf(c.state.light, light)
				arena.sync(1.0)
				var lit := c.light * PX_PER_M - EDGE_PX
				for view: EnemyView in arena.views.values():
					var label := "%s, %s, %.0f gradi" % [mode, kind, rad_to_deg(view.position.angle())]
					ok(view.is_held(), label)
					var rects: Array[Rect2] = []
					for hand in view.hands():
						var rect := hand.get_rect()
						rect.position += hand.position + view.position
						ok(_farthest(rect) <= lit + 0.01, "%s: mano fino a %.1f px" % [label, _farthest(rect)])
						for other in rects:
							ok(rect.intersection(other).get_area() < 0.35 * rect.get_area(), label + ": una sull'altra")
						rects.append(rect)
						# Il Relitto è preso per la prua, e le mani si aprono a ventaglio lì davanti.
						ok(rect.grow(12.0 if kind == Wreck.SHIP else 6.0).intersects(view.body.get_rect() * Transform2D(0.0, -view.position)),
								label + ": lontana da chi tiene")
			arena.free()


## La Fossa sul bordo della luce: l'orlo e le zolle restano alla luce, e l'orlo si vede per ognuno.
func test_pits_are_in_the_light() -> void:
	var arena := await _arena()
	var c := _combat(&"becchino", &"stretta")
	for i in 12:
		_dummy(c, 3.95, TAU * i / 12.0).stun_t = 1.0
	arena.bind(c)
	arena.sync(1.0)
	eq(arena.effects.pits.size(), 12)
	var lit := c.light * PX_PER_M - EDGE_PX
	for at in arena.effects.pits:
		var reach := _farthest(Rect2(at + Vector2(-9.0, -4.0), Vector2(18.0, 6.0)))
		ok(reach <= lit, "orlo fino a %.1f px" % reach)
	arena.react([{type = &"fossa", uid = 0, uids = arena.views.keys()}] as Array[Dictionary])
	for mark in arena.effects._marks:
		_check_clods(mark.at, lit, "Fossa")
	arena.free()


## Chi nasce ed entra in una fascia nello stesso fotogramma ha lo stesso arrivo degli altri.
func test_arrival_of_the_newborn() -> void:
	var arena := await _arena()
	var c := _combat(HANDS_WITH)
	arena.bind(c)
	arena.sync(1.0)
	var e := _dummy(c, PLACES[&"cuore"], 1.0, false)
	_show_step(arena, c)
	ok(arena.views[e.uid].hands()[0].frame < EnemyView.HAND_FRAMES - 1, "le mani stanno ancora uscendo")
	ok(&"clods" in arena.effects.kinds())
	c = _combat(MARK_WITH)
	arena.bind(c)
	arena.sync(1.0)
	e = _dummy(c, PLACES[&"centro"], 1.0, false)
	_show_step(arena, c)
	ok(arena.views[e.uid].mark.scale.x > 1.5, "il segno sta ancora calando")
	arena.free()


## La schermata di gioco dà all'arena le fasce di chi combatte e la luce appena scelta, e fa comparire i
## nomi a ogni scelta.
func test_play_shows_the_bands() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var viewport := SubViewport.new()
	viewport.size = Vector2i(360, 808)
	tree.root.add_child(viewport)
	var play: Play = load("res://ui/play.tscn").instantiate()
	play.controller = Play.debug_controller(1)
	viewport.add_child(play)
	await tree.process_frame
	play.set_process(false)
	var s := play.controller.state
	eq(_home(play.arena), Abilities.home_bands(s, s.active()))
	var panel: ControlPanel = play.get_node("%Panel")
	for mode: StringName in Db.LIGHT_MODES:
		panel.light_buttons[mode].pressed.emit()
		_check_lines(play.arena, s.light, mode)
		eq(play.arena.effects.shown_names().keys(), Bands.lit_in(mode), mode)
	viewport.free()


func _farthest(rect: Rect2) -> float:
	var result := 0.0
	for i in 4:
		result = maxf(result, (rect.position + rect.size * Vector2(i % 2, i >> 1)).length())
	return result


## Le zolle saltano verso l'alto: si guarda dove arrivano davvero.
func _check_clods(at: Vector2, lit: float, label: String) -> void:
	for way in Effects.CLODS:
		for part: Vector2 in [Vector2.ZERO, Vector2(way.x * 0.5, way.y), Vector2(way.x, 0.0)]:
			ok((at + part).length() + 1.4 <= lit, "%s: zolla a %.1f px, luce %.0f" % [label, (at + part).length(), lit])


func _show_step(arena: Arena, c: Combat) -> void:
	c.step()
	arena.react(c.events)
	c.events.clear()
	arena.sync(1.0)
	arena.advance(0.0)


## Ogni linea sta dove finisce la sua fascia. L'ultima sta più dentro, dove la luce comincia a sfumare, ma
## mai sopra quella prima.
func _check_lines(arena: Arena, light: float, label: String) -> void:
	var ends: Array[float] = []
	for band in Bands.ALL:
		var span := Bands.span(band, light)
		if span != Vector2.ZERO:
			ends.append(span.y * PX_PER_M)
	var lines := _lines(arena)
	eq(lines.size(), ends.size(), label)
	for i in mini(lines.size(), ends.size()):
		if i < ends.size() - 1:
			near(lines[i], ends[i], 0.001, label)
		elif i == 0 or ends[i] - EDGE_PX - ends[i - 1] >= 2.0 * GRAIN_PX:
			near(lines[i], maxf(0.0, ends[i] - EDGE_PX), 0.001, label)
		else:
			near(lines[i] - lines[i - 1], 2.0 * GRAIN_PX, 0.001, "%s: linee sovrapposte %s" % [label, lines])


## I raggi a cui lo shader disegna le linee, in pixel, dal faro verso il buio.
func _lines(arena: Arena) -> Array[float]:
	var ends: Vector3 = arena.fog.material.get_shader_parameter("ends_px")
	var drawn: Vector3 = arena.fog.material.get_shader_parameter("lines_px")
	var result: Array[float] = []
	for i in 3:
		if ends[i] > 0.0:
			result.append(drawn[i])
	return result


## Le fasce che lo shader disegna più marcate.
func _home(arena: Arena) -> Array[StringName]:
	var home: Vector3 = arena.fog.material.get_shader_parameter("home")
	return Bands.ALL.filter(func(band: StringName) -> bool: return home[Bands.ALL.find(band)] > 0.0)


func _layer(item: CanvasItem) -> int:
	var z := 0
	while item != null:
		z += item.z_index
		item = item.get_parent() as CanvasItem
	return z


func _arena() -> Arena:
	var tree := Engine.get_main_loop() as SceneTree
	var arena: Arena = load("res://view/arena.tscn").instantiate()
	tree.root.add_child(arena)
	# Nel primo fotogramma del processo la scena non è ancora pronta.
	await tree.process_frame
	arena.set_process(false)
	return arena
