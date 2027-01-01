extends FlowCase
## Gli obiettivi sullo schermo: pagina, avviso in partita e fine partita.


## Tocchi veri e gesto indietro.
func test_navigation() -> void:
	await _open_with([&"alba", &"mietitura"])
	eq(_main.screen.get_node("%Achievements").text, "Obiettivi · 2 di 18")
	await _tap_on(_main.screen.get_node("%Achievements"))
	ok(_main.screen is AchievementsScreen)
	eq([_main.screen.get_node("%Title").text, _main.screen.get_node("%Count").text], ["Obiettivi", "2 di 18"])
	await _back()
	ok(_main.screen is MenuScreen, "il gesto torna al menu")
	await _tap_on(_main.screen.get_node("%Achievements"))
	await _tap_on(_main.screen.get_node("%Close"))
	ok(_main.screen is MenuScreen, "anche il pulsante")
	await _close()


func test_done_first_and_lit() -> void:
	var screen := await _page([&"mietitura", &"alba"])
	var ids := screen.entries.keys()
	eq(ids.slice(0, 3), [&"alba", &"mietitura", &"prima_campana"])
	eq(ids.size(), Achievements.ids().size())
	for id: StringName in ids:
		var done: bool = id in [&"alba", &"mietitura"]
		eq(screen.entries[id].get_node("%Icon").modulate == Color.WHITE, done, id)
		eq(screen.entries[id].get_node("%Title").theme_type_variation == &"Warm", done, id)
	_viewport.free()


## Finché non riesce non se ne legge nulla, nemmeno dall'icona.
func test_hidden_ones() -> void:
	for id: StringName in [&"filo_di_fumo", &"colpo_alla_cieca"]:
		for done: bool in [false, true]:
			var screen := await _page([id] if done else [])
			var entry := screen.entries[id]
			var name := Db.text("obiettivi.%s.nome" % id)
			eq(name in _texts(screen), done)
			eq(Db.text("obiettivi.%s.come" % id) in _texts(screen), done)
			eq(entry.get_node("%Title").text, name if done else "???")
			eq(entry.get_node("%Tag").text == "Nascosto", not done)
			eq(entry.get_node("%Icon").texture.resource_path, "res://art/icona_%s.png" % (id if done else &"nascosto"))
			_viewport.free()


## Quelli in più parti dicono a che punto si è; fatti, non più.
func test_parts() -> void:
	var profile := _profile([])
	profile.achievements.last_heroes.append(&"guardiano")
	profile.bestiary = {&"banco": {seen = 1, kills = 2, read = 0}, &"larva": {seen = 1, kills = 1, read = 0}}
	var expected := {
		&"cambio_della_guardia": "1 di 4", &"barra_colma": "0 di 4", &"tre_nomi": "1 di 3",
		&"conoscenza": "2 di 13", &"non_avere_paura": "1 di 13", &"alba": "",
	}
	var screen := await _page_of(profile)
	for id: StringName in expected:
		eq(screen.entries[id].get_node("%Badge").text, expected[id], id)
	_viewport.free()
	profile.achievements.done[&"tre_nomi"] = {seed = 1, read = true}
	screen = await _page_of(profile)
	eq(screen.entries[&"tre_nomi"].get_node("%Badge").text, "")
	_viewport.free()


## Il segno resta per tutta la visita e la volta dopo non c'è più.
func test_new_mark_lasts_one_visit() -> void:
	await _open_with([&"alba"], false)
	await _tap_on(_main.screen.get_node("%Achievements"))
	eq(_marked(), [&"alba"])
	await _back()
	await _tap_on(_main.screen.get_node("%Achievements"))
	eq(_marked(), [])
	await _reopen()
	await _tap_on(_main.screen.get_node("%Achievements"))
	eq(_marked(), [], "anche riaprendo l'app")
	eq(_main.store.profile().settings, {volume = 0.5}, "le impostazioni restano")
	await _close()


## Il primo avvio dopo la 0.4: bestiario e storico pieni, nessun obiettivo ancora.
func test_first_opening_after_the_0_4() -> void:
	var store := SaveStore.new(temp_dir())
	var bestiary := {}
	for id in Bestiary.ids():
		bestiary[id] = {seen = 1, kills = 1, read = 2}
	store.save_profile({bestiary = bestiary, counted = {}, settings = {volume = 0.5}, tutorial_seen = true})
	store.append_history({
		outcome = &"won", order = ORDER, cards = [&"debito", &"epitaffio", &"cristallo"], stats = {upgrades_bought = [&"mura"]},
	})
	await _open()
	eq(_main.screen.get_node("%Achievements").text, "Obiettivi · 4 di 18")
	await _tap_on(_main.screen.get_node("%Achievements"))
	eq(_marked(), [&"prima_campana", &"alba", &"tre_nomi", &"conoscenza"], "risultano nuovi")
	await _back()
	await _to_first_preparation()
	_main.screen.advance(0.1)
	eq(_main.screen.notice.visible, false, "nessun avviso in partita")
	eq(_main.store.profile().bestiary, bestiary)
	await _close()


# --- L'avviso ---

## Uno alla volta, tre secondi veri l'uno a ogni velocità, sfumando. In pausa aspetta.
func test_notices_take_turns() -> void:
	for speed: int in [1, 4]:
		var play := await _alone_in_fight()
		play.ticker.speed = speed
		var notice := play.notice
		play.controller.achieved.emit(&"alba")
		play.controller.achieved.emit(&"mietitura")
		play.advance(FRAME_S)
		eq([notice.visible, notice.get_node("%Name").text, notice.get_node("%Kind").text], [true, "Alba", "Obiettivo"])
		ok(notice.modulate.a < 0.2, "entra piano")
		_frames(play, 1.0)
		eq(notice.modulate.a, 1.0)
		play.pause()
		_frames(play, 5.0)
		eq(notice.get_node("%Name").text, "Alba", "in pausa aspetta")
		play._resume()
		_frames(play, 1.9)
		eq(notice.get_node("%Name").text, "Alba")
		ok(notice.modulate.a < 0.5, "esce piano")
		_frames(play, 0.3)
		eq([notice.visible, notice.get_node("%Name").text], [true, "Mietitura"])
		_frames(play, 3.1)
		eq([notice.visible, notice.waiting.size()], [false, 0])
		_viewport.free()


## Un tocco sopra l'avviso arriva al campo.
func test_notice_lets_touches_through() -> void:
	var play := await _alone_in_fight()
	play.notice.waiting.append(&"cambio_della_guardia")
	_frames(play, 1.5)
	await _settle()
	eq(play.controller.has_order(), false)
	_tap(play.notice.get_global_rect().get_center())
	eq(play.controller.has_order(), true, "la Fossa è stata chiesta")
	for node: Control in [play.notice] + play.notice.find_children("*", "Control", true, false):
		eq(node.mouse_filter, Control.MOUSE_FILTER_IGNORE, node.name)
	_viewport.free()


## Con il nome più lungo e insieme alla scritta di fine round: niente è coperto e niente esce.
func test_notice_layout() -> void:
	var longest := Achievements.ids().duplicate()
	longest.sort_custom(func(a: StringName, b: StringName) -> bool:
		return Db.text("obiettivi.%s.nome" % a).length() > Db.text("obiettivi.%s.nome" % b).length())
	for canvas in CANVASES:
		for fighting: bool in [false, true]:
			var play := await _alone(canvas)
			play.apply_safe_margins(PHONE_MARGINS)
			if fighting:
				play._ignite()
				_frames(play, 1.5)
				play.controller.combat.finished = true
				play.controller.combat.won = true
			play.notice.waiting.append(longest[0])
			_frames(play, 0.5)
			await _settle()
			var label := "%s %s" % [canvas, "fine round" if fighting else "preparazione"]
			eq(play.notice.is_visible_in_tree(), true, label)
			eq(play.get_node("%Banner").text.is_empty(), not fighting, label)
			_check_controls(play.get_node("%Safe"), Rect2(Vector2.ZERO, canvas), label)
			var area := play.notice.get_global_rect()
			ok(play.get_node("%Space").get_global_rect().encloses(area), label + ": sta nel campo")
			ok(area.end.y <= play.get_node("%BannerBox").global_position.y, label + ": sopra la scritta")
			_viewport.free()


## Preso davvero in combattimento: avviso, file, pagina. Chiusa e ripresa l'app non torna.
func test_earned_in_a_real_fight() -> void:
	Db.override("obiettivi.mietitura.uccisioni", 1)
	await _open()
	await _to_first_preparation()
	_ignite()
	var play: Play = _main.screen
	for i in 4000:
		if play.notice.visible:
			break
		play.advance(FRAME_S)
	eq([play.notice.visible, play.notice.get_node("%Name").text], [true, "Mietitura"])
	ok(_main.controller.state.phase == &"combat", "a metà")
	eq(Achievements.is_done(_main.store.profile(), &"mietitura"), true, "già su disco")
	play.pause()
	await _reopen()
	eq(_main.screen.get_node("%Achievements").text, "Obiettivi · 1 di 18")
	await _continue_free()
	play = _main.screen
	for i in 200:
		play.advance(FRAME_S)
		ok(not play.notice.visible, "già visto")
	await _close()


## La schermata cambia mentre un avviso è fuori: torna solo se era appena comparso.
func test_cut_notice_comes_back_only_if_unread() -> void:
	await _open()
	await _to_first_preparation()
	for case: Array in [[0.3, ["Alba", "Mietitura"]], [2.0, ["Mietitura"]]]:
		_main.screen.notice.waiting.assign([&"alba", &"mietitura"])
		_frames(_main.screen, case[0])
		_main.show_menu()
		await _ready_to_tap()
		await _continue_free()
		ok(_main.screen is Play)
		var shown: Array[String] = []
		for i in 500:
			_main.screen.advance(FRAME_S)
			_note(shown)
		eq(shown, case[1], "dopo %s s" % case[0])
	await _close()


## Quelli che la schermata non fa in tempo a mostrare aspettano la preparazione dopo la carta.
func test_notices_wait_for_the_next_block() -> void:
	_set_enemy_health(1)
	await _open()
	await _to_first_preparation()
	# Con il boss riescono insieme La prima campana e Lume di candela.
	_main.controller.set_light(&"stretta")
	var shown: Array[String] = []
	for i in 20000:
		if not _main.screen is Play:
			break
		if _main.screen.get_node("%Offer").visible:
			await _ready_to_tap()
			await _choose_artifact()
		_ignite()
		_run_play(Ticker.MAX_DELTA_S)
		if _main.screen is Play:
			_note(shown)
	ok(_main.screen is CardsScreen)
	await _ready_to_tap()
	await _choose_card()
	for i in 600:
		_main.screen.advance(FRAME_S)
		_note(shown)
	var expected := Achievements.of_run(_main.store.profile(), _main.controller.state.seed)
	ok(expected.size() >= 2, str(expected))
	eq(shown.size(), expected.size(), str(shown))
	for id in expected:
		ok(Db.text("obiettivi.%s.nome" % id) in shown, "%s in %s" % [id, shown])
	await _close()


# --- La fine della partita ---

## Una partita vinta intera: la fine li elenca tutti, senza nessun avviso rimasto per quella dopo.
func test_won_run_lists_them() -> void:
	_set_enemy_health(1)
	await _open()
	await _to_first_preparation()
	_main.controller.state.boss_order = without_wreck(_main.controller.state)
	await _play_until_end()
	var earned := Achievements.of_run(_main.store.profile(), _main.controller.state.seed)
	ok(&"alba" in earned and &"tre_nomi" in earned and &"niente_mura" in earned, str(earned))
	eq(_listed(_main.screen), earned.map(func(id: StringName) -> String: return Db.text("obiettivi.%s.nome" % id)))
	await _tap_on(_main.screen.get_node("%Retry"))
	await _choose_order()
	await _choose_card()
	_main.screen.advance(FRAME_S)
	eq(_main.screen.notice.visible, false)
	await _close()


## Il profilo della 0.6 di chi aveva "Nemmeno un graffio" con la regola vecchia: aperto due volte manca solo quello, e
## una partita già vinta senza colpi non lo ridà. Vincendone una adesso si legge alla fine e resta.
func test_mai_colpito_is_won_again() -> void:
	var store := SaveStore.new(temp_dir())
	var profile := store.profile()
	profile.bestiary = {&"naufrago": {seen = 9, kills = 7, read = 1}}
	profile.settings = {volume = 0.5, vibration = false, fewer_flashes = false}
	profile.tutorial_seen = true
	profile.campagna.vinte[Campaign.NORMAL][1] = false
	profile.campagna.lette[1] = Campaign.PARTS.duplicate()
	profile.achievements.last_heroes.append(ORDER[-1])
	for id: StringName in [&"prima_campana", &"alba", &"mani_pulite", &"niente_mura"]:
		profile.achievements.done[id] = {seed = 5, read = id != &"alba"}
	var old := profile.duplicate(true)
	old.achievements.done[&"nemmeno_un_graffio"] = {seed = 5, read = true}
	store.save_profile(old)
	store.append_history({outcome = &"won", order = ORDER, cards = [&"cristallo", &"epitaffio", &"presagio"],
			lights = [], stats = {upgrades_bought = [], damage_to_tower_by_enemy = {}}})
	for time in 2:
		await _open()
		eq(_main.screen.get_node("%Achievements").text, "Obiettivi · 4 di 18")
		eq(_main.store.profile(), profile, "tutto il resto è identico")
		if time == 0:
			await _free_app()
	# Lenti e deboli: nessuno arriva a colpire.
	_set_enemy_health(1)
	for kind in Db.ids(&"nemici"):
		Db.override("nemici.%s.velocita" % kind, 0.2)
	await _to_first_preparation()
	await _play_until_end()
	eq(_main.controller.state.phase, &"won")
	eq(_main.controller.state.stats.damage_to_tower_by_enemy, {})
	ok("Nemmeno un graffio" in _listed(_main.screen), str(_listed(_main.screen)))
	await _reopen()
	ok(Achievements.is_done(_main.store.profile(), &"mai_colpito"))
	await _tap_on(_main.screen.get_node("%Achievements"))
	ok(&"mai_colpito" in _marked(), "nella pagina è nuovo")
	await _close()


func test_result_without_any() -> void:
	var screen := _result_screen({})
	await _open_alone(screen)
	ok("Obiettivi raggiunti" not in _texts(screen))
	eq(_listed(screen), [])
	_viewport.free()


func test_layout() -> void:
	var profile := _profile(Achievements.ids())
	for canvas in CANVASES:
		for done: Array in [[], Achievements.ids()]:
			_open_viewport(canvas)
			var box := MarginContainer.new()
			box.size = canvas
			Play.set_margins(box, PHONE_MARGINS)
			_viewport.add_child(box)
			profile = _profile(done, false)
			var page: AchievementsScreen = load("res://ui/achievements.tscn").instantiate()
			page.profile = profile
			box.add_child(page)
			await _settle()
			var area := Rect2(Vector2.ZERO, canvas).grow_individual(
					-PHONE_MARGINS.x, -PHONE_MARGINS.y, -PHONE_MARGINS.z, -PHONE_MARGINS.w)
			for id: StringName in [page.entries.keys()[0], page.entries.keys()[-1]]:
				(page.get_node("%List").get_parent() as ScrollContainer).ensure_control_visible(page.entries[id])
				await _settle()
				_check_controls(page, area, "%s pagina, %d fatti, %s" % [canvas, done.size(), id])
			_viewport.free()
		var result := _result_screen({&"levriero": 100.0})
		result.achievements = Achievements.ids()
		result.discoveries = Bestiary.ids()
		await _open_alone(result, canvas)
		_check_controls(result, Rect2(Vector2.ZERO, canvas), "%s fine" % canvas)
		var scroll := result.get_node("%Achievements").get_parent().get_parent() as ScrollContainer
		ok(result.get_node("%Achievements").size.x <= scroll.size.x, "%s: due colonne ci stanno" % canvas)
		_viewport.free()


# --- Attrezzi ---

func _listed(screen: Control) -> Array:
	return screen.get_node("%Achievements").get_children() \
			.filter(func(cell: Control) -> bool: return cell.is_visible_in_tree()) \
			.map(func(cell: Control) -> String: return cell.get_node("Name").text)


## Aggiunge a `shown` il nome dell'avviso che si vede, se è cambiato.
func _note(shown: Array[String]) -> void:
	var notice: Notice = _main.screen.notice
	if notice.visible and (shown.is_empty() or shown[-1] != notice.get_node("%Name").text):
		shown.append(notice.get_node("%Name").text)


func _marked() -> Array:
	return _main.screen.entries.keys().filter(func(id: StringName) -> bool:
		return _main.screen.entries[id].get_node("%Badge").text == "nuovo")


func _frames(play: Play, seconds: float) -> void:
	for i in roundi(seconds / FRAME_S):
		play.advance(FRAME_S)


func _alone(canvas := PHONE) -> Play:
	var play: Play = load("res://ui/play.tscn").instantiate()
	play.controller = Play.debug_controller(1)
	await _open_alone(play, canvas)
	play.set_process(false)
	return play


## A combattimento cominciato, contro nemici che non finiscono.
func _alone_in_fight() -> Play:
	var play := await _alone()
	play._ignite()
	play.controller.state.hp = 1e5
	_frames(play, Play.START_S + 0.1)
	return play


func _profile(done: Array, read := true) -> Dictionary:
	var achievements := Achievements.read({})
	for id: StringName in done:
		achievements.done[id] = {seed = 1, read = read}
	return {bestiary = {}, counted = {}, achievements = achievements, settings = {volume = 0.5}, tutorial_seen = true}


func _open_with(done: Array, read := true) -> void:
	SaveStore.new(temp_dir()).save_profile(_profile(done, read))
	await _open()


func _page(done: Array) -> AchievementsScreen:
	return await _page_of(_profile(done))


func _page_of(profile: Dictionary) -> AchievementsScreen:
	var screen: AchievementsScreen = load("res://ui/achievements.tscn").instantiate()
	screen.profile = profile
	await _open_alone(screen)
	return screen
