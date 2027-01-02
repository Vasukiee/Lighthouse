extends PlayCase
## Gli occhi del mare nelle due schermate: dietro la squadra mentre la si sceglie, e sull'acqua in preparazione.

const TEAM: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]


## Seguono la squadra, stanno dietro i posti, e in una notte non ci sono.
func test_team_screen() -> void:
	for canvas: Vector2i in [Vector2i(360, 808), Vector2i(360, 640), Vector2i(1280, 800)]:
		_open_viewport(canvas)
		var screen: OrderScreen = load("res://ui/order.tscn").instantiate()
		screen.state = RunState.new_run(4)
		screen.sea_wins = [TEAM, TEAM]
		screen.gentle = true
		_viewport.add_child(screen)
		await _settle()
		ok(screen.eyes.gentle)
		ok(screen.eyes.get_index() < screen.get_node("Page").get_index(), "dietro")
		eq(screen.eyes.get_global_rect(), (screen.get_node("%Slots") as Control).get_global_rect())
		ok(screen.slots.all(func(tile: HeroTile) -> bool: return tile.see_through))
		ok(not screen.tiles.values().any(func(tile: HeroTile) -> bool: return tile.see_through))
		for id in TEAM:
			eq(screen.eyes.level, 0)
			screen.tiles[id].pressed.emit()
		eq(screen.eyes.level, 2)
		# Uno di troppo: l'avviso vince sulla riga, gli occhi restano.
		screen.tiles[&"cerusico"].pressed.emit()
		eq(screen.eyes.level, 2)
		screen.slots[1].pressed.emit()
		eq(screen.eyes.level, 0)
		await _free()
	_open_viewport(Vector2i(360, 808))
	var night: OrderScreen = load("res://ui/order.tscn").instantiate()
	night.state = RunState.new_run(4, 101)
	_viewport.add_child(night)
	eq(night.eyes, null)
	ok(not night.slots.any(func(tile: HeroTile) -> bool: return tile.see_through))
	await _free()


## In preparazione quanti ne dice la partita, sopra la riga e mai su di lei; appena si accende si chiudono.
func test_preparation() -> void:
	for canvas: Vector2i in [Vector2i(360, 808), Vector2i(360, 640)]:
		for seen in 3:
			var c := Play.debug_controller(7, TEAM)
			c.state.sea.seen = seen
			var play := await _play_with(c, canvas)
			_run(play, 1.5)
			eq(play._sea_eyes.opened, [float(seen > 0), float(seen > 1)])
			var line: Rect2 = play.get_node("%Sea").get_global_rect()
			for place in play._sea_eyes.places():
				ok(not place.intersects(line), "%s su %s" % [place, line])
				ok(place.end.y <= play.get_node("%Space").get_global_rect().end.y)
			play.pause()
			var still: Array = play._sea_eyes.opened.duplicate()
			play.ticker.paused = false
			eq(play._sea_eyes.opened, still)
			_ignite(play)
			_run(play, 1.0)
			ok(not play._sea_eyes.visible)
			await _free()


## Con ogni boss e da ogni lato non coprono gli occhi di chi arriva.
func test_clear_of_arrivals() -> void:
	var play := await _play_with(Play.debug_controller(10, TEAM), Vector2i(360, 808))
	ok(Wreck.SHIP in Db.ids(&"boss"), "quello che arriva più al largo")
	var moved := 0
	for boss in Db.ids(&"boss"):
		for turn in 48:
			var side := turn * TAU / 48.0
			play.arena.show_preview({kinds = [&"naufrago", &"levriero"] as Array[StringName], side = side, bosses = [boss] as Array[StringName], boss_sides = [side] as Array[float]})
			play._place_sea_eyes()
			moved += int(play._sea_eyes.places()[0].position.y < 200.0)
			for rect in play.arena.preview_rects():
				for place in play._sea_eyes.places():
					ok(not place.intersects(rect), "%s da %d gradi: %s su %s" % [boss, roundi(rad_to_deg(side)), place, rect])
	ok(moved > 0, "nessuno li ha mai spostati")
	await _free()
