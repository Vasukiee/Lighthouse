extends FlowCase
## Il bestiario sullo schermo: griglia, schede, segno "nuovo" e riga di fine partita.

## Anche al plurale il nome svela chi non si conosce. Dei boss ce n'è uno solo.
const PLURALS := {
	&"naufrago": "naufraghi", &"levriero": "levrieri", &"grappolo": "grappoli", &"larva": "larve",
	&"polena": "polene", &"granchio": "granchi", &"falena": "falene",
}


## Tocchi veri e gesto indietro: menu, griglia, scheda e ritorno, un passo alla volta.
func test_navigation() -> void:
	await _open_with({&"naufrago": _entry(4, 2), &"banco": _entry(1, 0)})
	eq(_main.screen.get_node("%Bestiary").text, "Bestiario · 2 di 14")
	await _tap_on(_main.screen.get_node("%Bestiary"))
	var screen: BestiaryScreen = _main.screen
	eq([screen.get_node("%Title").text, screen.get_node("%Count").text], ["Bestiario", "2 di 14"])
	eq(screen.tiles.keys(), Bestiary.ids())
	for way: String in ["gesto", "pulsante"]:
		await _tap_on(screen.tiles[&"banco"].get_node("%Tap"))
		eq(_open_pages(screen), ["Sheet"], way)
		ok("Il Banco" in _texts(screen), str(_texts(screen)))
		if way == "gesto":
			await _back()
		else:
			await _tap_on(screen.get_node("%Close"))
		ok(_main.screen == screen, way + ": non si esce")
		eq(_open_pages(screen), ["Grid"], way)
	await _back()
	ok(_main.screen is MenuScreen, "dalla griglia al menu")
	await _tap_on(_main.screen.get_node("%Bestiary"))
	await _tap_on(_main.screen.get_node("%Close"))
	ok(_main.screen is MenuScreen, "anche con il pulsante")
	await _close()


## Lo stesso dito, un attimo dopo, troverebbe la scheda al posto della griglia.
func test_second_tap_does_not_leave_the_sheet() -> void:
	await _open_with({})
	await _tap_on(_main.screen.get_node("%Bestiary"))
	var screen: BestiaryScreen = _main.screen
	_tap(screen.tiles[&"naufrago"].get_global_rect().get_center())
	eq(_open_pages(screen), ["Sheet"])
	await _settle()
	var close: Vector2 = screen.get_node("%Close").get_global_rect().get_center()
	_tap(close)
	eq(_open_pages(screen), ["Sheet"], "troppo presto")
	_main._process(Main.GUARD_S)
	_tap(close)
	eq(_open_pages(screen), ["Grid"])
	_tap(close)
	ok(_main.screen == screen, "troppo presto anche per uscire")
	await _close()


## Cosa si legge a ogni livello, per ogni voce.
func test_each_level_tells_its_part() -> void:
	for id in Bestiary.ids():
		var last: int = Db.rules().bestiario["uccisioni_boss" if id in Db.ids(&"boss") else "uccisioni"]
		var data := Db.boss(id) if id in Db.ids(&"boss") else Db.enemy(id)
		var path := Db.creature_path(id)
		# [visti, uccisi, quante parti si leggono]
		for case: Array in [[1, 0, 1], [1, 1, 2], [last, last - 1, 2], [last, last, 3]]:
			var screen := await _screen({id: _entry(case[0], case[1])})
			screen.tiles[id].tapped.emit()
			await _settle()
			var label := "%s %s" % [id, case]
			var texts := _texts(screen)
			# Qui la Larva è sconosciuta, tranne nella sua scheda.
			var behaviour := Db.text(path + (".comportamento.senza_larva" if id in [&"grappolo", &"banco"] else ".comportamento"))
			ok(Db.text(path + ".nome") in texts and Db.text(path + ".aspetto") in texts, label)
			eq(behaviour in texts, case[2] >= 2, label)
			eq(Db.text(path + ".storia") in texts, case[2] == 3, label)
			var values := [
				("Salute: %s, di più se arriva più tardi" if id in Db.ids(&"boss") else "Salute: %s, e cresce di round in round")
						% Db.number(data.salute),
				"Velocità: %s m al secondo" % Db.number(data.velocita),
				"Danno: %s ogni %s secondi" % [Db.number(data.danno), Db.number(data.intervallo_s)],
			]
			for value: String in values:
				eq(value in texts, case[2] == 3, "%s: %s" % [label, value])
			eq("Uccisioni: %d" % case[1] in texts, true, label)
			eq("Per sapere come si comporta, uccidine ancora 1." in texts, case[2] == 1, label)
			eq("Per i suoi numeri e la sua storia, uccidine ancora %d." % (last - case[1]) in texts, case[2] == 2, label)
			_check_no_leaks(screen, [id])
			eq(_pictures(screen).size(), 2, label + ": occhi al buio e disegno alla luce")
			_viewport.free()


## Grappolo e Banco parlano di larve solo a chi ne ha già vista una.
func test_larvae_are_named_once_known() -> void:
	for id: StringName in [&"grappolo", &"banco"]:
		for larva: Dictionary in [{}, {&"larva": _entry(0, 5)}, {&"larva": _entry(1, 0)}]:
			var known: bool = not larva.is_empty() and larva[&"larva"].seen > 0
			var screen := await _screen({id: _entry(3, 1)}.merged(larva))
			screen.tiles[id].tapped.emit()
			await _settle()
			var text: String = screen.get_node("%Behaviour").text
			eq("larv" in text, known, text)
			eq("creatur" in text and "più piccol" in text, not known, text)
			_check_no_leaks(screen, [id, &"larva"] if known else [id])
			_viewport.free()


## Di chi non si conosce non si vede nulla, né nella griglia né nella scheda, nemmeno se è morto al buio.
func test_unknown_entries_reveal_nothing() -> void:
	var known: Array[StringName] = [&"naufrago", &"soffio"]
	var screen := await _screen({&"naufrago": _entry(20, 20), &"soffio": _entry(1, 0), &"falena": _entry(0, 4)})
	eq(_texts(screen).count("???"), 12)
	eq(screen.get_node("%Count").text, "2 di 14")
	eq(_pictures(screen), known)
	_check_no_leaks(screen, known)
	for id in Bestiary.ids():
		if id in known:
			continue
		screen.tiles[id].tapped.emit()
		await _settle()
		eq(_texts(screen), ["???", "Nessuno l'ha ancora vista alla luce del faro."], id)
		eq(_pictures(screen), [] as Array[StringName], id)
		_check_no_leaks(screen, known)
		screen.close_sheet()
	# Dopo una scheda piena, quella di una sconosciuta non ne conserva nulla.
	screen.tiles[&"naufrago"].tapped.emit()
	screen.close_sheet()
	screen.tiles[&"larva"].tapped.emit()
	await _settle()
	_check_no_leaks(screen.get_node("%Sheet"), [] as Array[StringName])
	_viewport.free()


func test_shown_kills_stay_below_a_thousand() -> void:
	for case: Array in [[999, "Uccisioni: 999"], [1000, "Uccisioni: oltre 999"], [54321, "Uccisioni: oltre 999"]]:
		var screen := await _screen({&"larva": _entry(case[0], case[0])})
		screen.tiles[&"larva"].tapped.emit()
		await _settle()
		ok(case[1] in _texts(screen), str(_texts(screen)))
		_viewport.free()


## Il segno resta per tutta la visita e la volta dopo non c'è più.
func test_new_mark_lasts_one_visit() -> void:
	await _open_with({&"naufrago": _entry(3, 0, Bestiary.UNKNOWN), &"larva": _entry(3, 2, Bestiary.FACED)})
	await _tap_on(_main.screen.get_node("%Bestiary"))
	for visit in 2:
		eq(_marked(_main.screen), [&"naufrago"], "visita %d, prima della scheda" % visit)
		await _tap_on(_main.screen.tiles[&"naufrago"].get_node("%Tap"))
		await _back()
	await _back()
	await _tap_on(_main.screen.get_node("%Bestiary"))
	eq(_marked(_main.screen), [])
	await _reopen()
	await _tap_on(_main.screen.get_node("%Bestiary"))
	eq(_marked(_main.screen), [], "anche riaprendo l'app")
	eq(_main.store.profile().settings, {volume = 0.5}, "le impostazioni restano")
	await _close()


## Una partita persa al primo round, dal menu alla riga di fine partita.
func test_lost_run_fills_it() -> void:
	_set_enemy_health(999)
	await _open()
	eq(_main.screen.get_node("%Bestiary").text, "Bestiario · 0 di 14")
	await _to_first_preparation()
	await _play_until_end()
	ok("Nel bestiario c'è qualcosa di nuovo: Naufrago" in _texts(_main), str(_texts(_main)))
	await _tap_on(_main.screen.get_node("%Menu"))
	eq(_main.screen.get_node("%Bestiary").text, "Bestiario · 1 di 14")
	await _tap_on(_main.screen.get_node("%Bestiary"))
	eq(_marked(_main.screen), [&"naufrago"])
	await _close()


func test_result_line() -> void:
	# [scoperte, riga]
	for case: Array in [
		[[], ""],
		[[&"larva"], "Nel bestiario c'è qualcosa di nuovo: Larva"],
		[[&"larva", &"polena", &"banco"], "Nel bestiario c'è qualcosa di nuovo: Larva, Polena, Il Banco"],
		[[&"levriero", &"larva", &"polena", &"banco"], "Nel bestiario c'è qualcosa di nuovo: Levriero di sale, Larva e altre 2 voci"],
	]:
		var screen := _result_screen({})
		screen.discoveries.assign(case[0])
		await _open_alone(screen)
		eq(screen.get_node("%Discoveries").visible, not case[0].is_empty())
		eq(screen.get_node("%Discoveries").text, case[1])
		_viewport.free()


## Le storie non svelano altre creature e non contengono numeri; ogni testo c'è davvero.
func test_texts_keep_the_secrets() -> void:
	for id in Bestiary.ids():
		for field: String in ["aspetto", "comportamento", "storia"]:
			var text := Db.text("%s.%s" % [Db.creature_path(id), field])
			ok(text.length() > 4, id)
			ok("{" not in text and "%" not in text, text)
			if field == "comportamento" and id not in [&"grappolo", &"banco"]:
				continue
			if field == "comportamento":
				text = Db.text(Db.creature_path(id) + ".comportamento.senza_larva")
			for other in Bestiary.ids():
				if other != id:
					ok(String(other) not in text.to_lower(), "%s nomina %s" % [id, other])
		var story := Db.text(Db.creature_path(id) + ".storia")
		ok(story.count(".") + story.count("?") in [2, 3], "%s: %s" % [id, story])


## I disegni si ingrandiscono di un numero intero di volte, senza uscire dal riquadro.
func test_pictures_have_whole_pixels() -> void:
	var all := {}
	for id in Bestiary.ids():
		all[id] = _entry(20, 20)
	var screen := await _screen(all)
	for id in Bestiary.ids():
		var small: CreaturePicture = screen.tiles[id].get_node("%Picture")
		_check_picture(small, 1, id)
		screen.tiles[id].tapped.emit()
		await _settle()
		for node: String in ["%Dark", "%Lit"]:
			var big: CreaturePicture = screen.get_node(node)
			# Il Relitto è già grande così.
			_check_picture(big, 1 if id == Wreck.SHIP else 2, id)
			ok(big.picture_rect().size.x > small.picture_rect().size.x or id == Wreck.SHIP, "%s: ingrandito" % id)
			eq(big.lit, node == "%Lit")
		screen.close_sheet()
		await _settle()
	_viewport.free()


## Un disegno tiene solo il numero dell'immagine: se nessuno la conserva, al suo posto resta un rettangolo bianco.
func test_pictures_keep_their_images() -> void:
	await _screen({&"polena": _entry(1, 0)})
	for part: String in ["corpo", "occhi"]:
		ok(ResourceLoader.has_cached(EnemyView.ART_PATH % [&"polena", part]), part)
	ok(not ResourceLoader.has_cached(EnemyView.ART_PATH % [&"falena", "corpo"]), "chi non si conosce non si carica")
	_viewport.free()


func test_layout() -> void:
	var all := {}
	for id in Bestiary.ids():
		all[id] = _entry(2000, 2000)
	for canvas in CANVASES:
		var area := Rect2(Vector2.ZERO, canvas).grow_individual(
				-PHONE_MARGINS.x, -PHONE_MARGINS.y, -PHONE_MARGINS.z, -PHONE_MARGINS.w)
		for kills: int in [2000, 1, 0]:
			for id in Bestiary.ids():
				all[id].kills = kills
			_open_viewport(canvas)
			var box := MarginContainer.new()
			box.size = canvas
			Play.set_margins(box, PHONE_MARGINS)
			_viewport.add_child(box)
			var screen: BestiaryScreen = load("res://ui/bestiary.tscn").instantiate()
			screen.bestiary = all
			box.add_child(screen)
			await _settle()
			_check_page(screen, area, "%s griglia" % canvas)
			for id in Bestiary.ids():
				screen.tiles[id].tapped.emit()
				await _settle()
				_check_page(screen, area, "%s %s %d" % [canvas, id, kills])
				screen.close_sheet()
			_viewport.free()
		# La fine della partita con la riga più lunga.
		var result := _result_screen({&"levriero": 100.0})
		result.discoveries.assign(Bestiary.ids())
		await _open_alone(result, canvas)
		_check_controls(result, Rect2(Vector2.ZERO, canvas), "%s fine" % canvas)
		_viewport.free()


func _check_page(screen: BestiaryScreen, area: Rect2, label: String) -> void:
	_check_controls(screen, area, label)


func _check_picture(picture: CreaturePicture, least: int, id: StringName) -> void:
	var rect := picture.picture_rect()
	var frame := picture.frame_size()
	var times := rect.size.x / frame.x
	eq(rect.size, frame * times, id)
	ok(is_equal_approx(times, roundf(times)) and times >= least, "%s: %s volte" % [id, times])
	eq(rect.position, rect.position.floor(), id)
	# Nella griglia al Relitto mancano le punte dei remi.
	var spare := 4.0 if id == Wreck.SHIP else 0.0
	ok(Rect2(Vector2.ZERO, picture.size).grow(spare).encloses(rect), "%s: %s in %s" % [id, rect, picture.size])


## In nessun testo, nemmeno nascosto, c'è il nome di chi non è tra `known`, e non ci sono segnaposto.
func _check_no_leaks(root: Node, known: Array) -> void:
	for node in root.find_children("*", "Control", true, false):
		if not (node is Label or node is Button):
			continue
		ok("{" not in node.text and "%" not in node.text, node.text)
		for id in Bestiary.ids():
			if id not in known:
				for name: String in [Db.text(Db.creature_path(id) + ".nome").to_lower(), PLURALS.get(id, "")]:
					ok(name.is_empty() or name not in node.text.to_lower(), "si legge %s: %s" % [name, node.text])


## Le creature disegnate, anche dove non si vedono, purché la loro pagina sia aperta.
func _pictures(screen: BestiaryScreen) -> Array[StringName]:
	var result: Array[StringName] = []
	for picture: CreaturePicture in screen.find_children("*", "CreaturePicture", true, false):
		if picture.kind != &"" and picture.is_visible_in_tree():
			result.append(picture.kind)
	return result


func _open_pages(screen: BestiaryScreen) -> Array:
	return ["Grid", "Sheet"].filter(func(page: String) -> bool: return screen.get_node("%" + page).is_visible_in_tree())


func _marked(screen: BestiaryScreen) -> Array:
	return screen.tiles.keys().filter(func(id: StringName) -> bool:
		return screen.tiles[id].get_node("%New").is_visible_in_tree())


func _open_with(bestiary: Dictionary) -> void:
	SaveStore.new(temp_dir()).save_profile({bestiary = bestiary, counted = {}, settings = {volume = 0.5}})
	await _open()


func _screen(bestiary: Dictionary) -> BestiaryScreen:
	var screen: BestiaryScreen = load("res://ui/bestiary.tscn").instantiate()
	screen.bestiary = bestiary
	await _open_alone(screen)
	return screen


func _entry(seen: int, kills: int, read := Bestiary.STUDIED) -> Dictionary:
	return {seen = seen, kills = kills, read = read}
