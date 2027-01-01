extends CampaignCase
## Il faro delle ossa, di chi ha vinto in Esperto tutte le notti: quando arriva, come si toglie, e che in campo sta al
## posto di quello di sempre.

const DARKEST_EYES := 0.41
const SMALL := Vector2i(360, 640)
const FULL := {&"mura": 5, &"riparazione": 5, &"lente": 5, &"sale": 5, &"riserva": 5}


## Arriva con l'ultima che manca, qualunque sia, e si porta subito. Chi lo toglie non se lo ritrova rivincendo.
func test_earned_with_the_last_one() -> void:
	var profile := _expert(Nights.total())
	profile.campagna.vinte[Campaign.EXPERT].erase(7)
	eq([Campaign.has_bones(profile), Campaign.wear_bones(profile, true), profile.campagna.ossa], [false, false, false])
	_end(profile, 7, &"won")
	eq(profile.campagna.ossa, false, "vinta in Normale non vale")
	_end(profile, Expert.number(7), &"lost")
	eq(profile.campagna.ossa, false)
	_end(profile, Expert.number(7), &"won")
	eq([Campaign.has_bones(profile), profile.campagna.ossa], [true, true])
	eq([Campaign.wear_bones(profile, false), profile.campagna.ossa], [true, false])
	_end(profile, Expert.number(7), &"won")
	eq(profile.campagna.ossa, false, "resta come si è scelto")


func test_saved_only_if_earned() -> void:
	var store := SaveStore.new(temp_dir())
	for won: int in [Nights.total() - 1, Nights.total()]:
		var profile := _expert(won)
		profile.campagna.ossa = true
		store.save_profile(profile)
		eq(store.profile().campagna.ossa, won == Nights.total(), "%d vinte" % won)
	for value: Variant in [null, 1, "sì", {}]:
		var data := _expert(Nights.total())
		data.campagna.ossa = value
		eq(Campaign.read(data).ossa, false)


## Base, fusto, porta e lanterna stanno dove sono sempre stati: le ossa si aggiungono soltanto.
func test_same_place_as_the_usual_one() -> void:
	var usual := TowerUpgrades.TOWERS.get_image()
	var bones := TowerUpgrades.BONES.get_image()
	eq(bones.get_size(), usual.get_size())
	for image: Image in [usual, bones]:
		image.convert(Image.FORMAT_RGBA8)
	var more := 0
	for y in usual.get_height():
		for x in usual.get_width():
			var there := usual.get_pixel(x, y).a > 0.0
			if there and bones.get_pixel(x, y).a == 0.0:
				ok(false, "manca %d, %d" % [x, y])
			more += int(not there and bones.get_pixel(x, y).a > 0.0)
	ok(more > 1000, "si vede che è un altro: %d" % more)
	# Il vetro non cambia in nessuno degli aspetti.
	var cell := Vector2i(usual.get_size() / Vector2i(TowerUpgrades.STAGES + 1, TowerUpgrades.KINDS.size()))
	for row in TowerUpgrades.KINDS.size():
		for lens in TowerUpgrades.STAGES + 1:
			var glass := Rect2i(Vector2i(lens, row) * cell + Vector2i(9, 6), Vector2i(5, 4))
			eq(bones.get_region(glass).get_data(), usual.get_region(glass).get_data(), "lanterna %d, %d" % [lens, row])


func test_bones_in_the_dark_are_no_eyes() -> void:
	var art := preload("res://tools/tower_art.gd")
	for shade: String in art.BONE:
		ok(art.BONE[shade].darkened(art.BONE_DARK[&"buio"]).get_luminance() < DARKEST_EYES, shade)


## Quelle davanti al ponteggio ci sono solo con lui, e fanno tutto ciò che fa lui.
func test_front_ribs_follow_the_scaffold() -> void:
	for worn: bool in [false, true]:
		Looks.bones = worn
		var arena := await _arena()
		var upgrades := arena.upgrades
		var ribs: Sprite2D = upgrades.get_node("Ribs")
		upgrades.show_levels({})
		eq([ribs.visible, arena.tower.texture == TowerUpgrades.PLAIN], [false, not worn])
		upgrades.show_levels(FULL)
		eq(ribs.visible, worn)
		eq((arena.tower.texture as AtlasTexture).atlas, TowerUpgrades.BONES if worn else TowerUpgrades.TOWERS)
		arena._shake = 1.0
		arena.advance(0.01)
		ok(arena.tower.position.x != 0.0)
		eq([ribs.position, ribs.modulate], [upgrades._parts[&"riparazione"].position, upgrades._parts[&"riparazione"].modulate])
		upgrades.lamp = 0.0
		eq(ribs.modulate, upgrades._parts[&"riparazione"].modulate)
		upgrades.collapse(1.0)
		eq(ribs.frame, TowerUpgrades.FALL_FRAMES - 1)
		arena.free()
	Looks.bones = false


## Il pulsante c'è solo in Esperto, e solo per chi le ha vinte tutte.
func test_the_button_is_only_for_who_earned_it() -> void:
	for won: int in [0, Nights.total() - 1, Nights.total()]:
		for canvas: Vector2i in [PHONE, SMALL]:
			var page: CampaignScreen = load("res://ui/campaign.tscn").instantiate()
			page.profile = _expert(won)
			await _open_alone(page, canvas)
			var button: Button = page.get_node("%Tower")
			page._choose(3)
			await _settle()
			eq(button.is_visible_in_tree(), false, "in Normale")
			_tap(page.get_node("%Expert").get_global_rect().get_center())
			await _settle()
			await _settle()
			ok(page.get_node("%Scroll").get_global_rect().encloses(page.get_node("%Stair").steps[3].get_global_rect()),
					"%s: cambiando difficoltà la notte resta in vista" % canvas)
			for night: int in [1, 18, 30]:
				page.get_node("%Scroll").ensure_control_visible(page.get_node("%Stair").steps[night])
				await _settle()
				page._choose(Expert.number(night))
				await _settle()
				eq(button.is_visible_in_tree(), won == Nights.total(), "%d vinte" % won)
				_check_controls(page, Rect2(Vector2.ZERO, canvas), "%s, %d vinte, notte %d" % [canvas, won, night])
				ok(page.get_node("%Scroll").get_global_rect().encloses(page.get_node("%Stair").steps[night].get_global_rect()),
						"%s: la notte %d si vede" % [canvas, night])
			_viewport.free()


## Si cambia dalla pagina, resta scritto, e si vede già nel menu.
func test_put_on_and_taken_off() -> void:
	var store := SaveStore.new(temp_dir())
	var profile := _expert(Nights.total())
	profile.campagna.ossa = true
	store.save_profile(profile)
	await _open()
	eq(_menu_bones(), true)
	for on: bool in [false, true]:
		await _tap_on(_main.screen.get_node("%Campaign"))
		if not _main.screen.get_node("%Expert").button_pressed:
			await _tap_on(_main.screen.get_node("%Expert"))
		var button: Button = _main.screen.get_node("%Tower")
		eq(button.text, "Faro delle ossa" if on else "Faro di prima")
		await _tap_on(button)
		eq(button.text, "Faro di prima" if on else "Faro delle ossa")
		eq(_main.store.profile().campagna.ossa, on)
		await _tap_on(_main.screen.get_node("%Back"))
		eq(_menu_bones(), on)
	await _close()


## Dalla notte si torna alla scala senza passare dal menu: il pulsante sa già che il faro è cambiato.
func test_the_button_after_the_last_night() -> void:
	var store := SaveStore.new(temp_dir())
	var profile := _expert(Nights.total())
	profile.campagna.vinte[Campaign.EXPERT].erase(4)
	store.save_profile(profile)
	await _open()
	_main.controller.start(1, Expert.number(4))
	_main.controller.state.phase = &"won"
	profile = _main.store.profile()
	_end(profile, Expert.number(4), &"won")
	_main.store.save_profile(profile)
	_main._leave_night()
	await _settle()
	eq([_main.screen.get_node("%Tower").is_visible_in_tree(), _main.screen.get_node("%Tower").text, Looks.bones],
			[true, "Faro di prima", true])
	await _close()
	Looks.bones = false


## Chi spegne per gioco la lampada del menu ritrova il faro che aveva.
func test_the_lamp_joke_gives_it_back() -> void:
	for worn: bool in [false, true]:
		Looks.bones = worn
		var arena := await _arena()
		var before := arena.tower.texture
		var prank := LampPrank.new()
		prank.arena = arena
		prank.light_m = 6.0
		for i in LampPrank.TAPS:
			prank.tap()
		prank.advance(1.0)
		eq((arena.tower.texture as AtlasTexture).atlas, TowerUpgrades.BONES if worn else TowerUpgrades.TOWERS)
		ok(arena.tower.texture != before)
		prank.advance(LampPrank.END_S)
		eq([prank.is_on(), arena.tower.texture], [false, before])
		prank.free()
		arena.free()
	Looks.bones = false


## Appena vinta l'ultima, tornando al menu il faro è già quello nuovo.
func test_it_shows_after_the_last_night() -> void:
	var store := SaveStore.new(temp_dir())
	var profile := _expert(Nights.total())
	profile.campagna.vinte[Campaign.EXPERT].erase(4)
	store.save_profile(profile)
	await _open()
	eq(_menu_bones(), false)
	profile = _main.store.profile()
	_end(profile, Expert.number(4), &"won")
	_main.store.save_profile(profile)
	_main.show_menu()
	await _settle()
	eq(_menu_bones(), true)
	await _close()


func _menu_bones() -> bool:
	return _main.screen._arena.upgrades.bones


## Finita la campagna, e vinte in Esperto le prime `won`.
func _expert(won: int) -> Dictionary:
	var profile := _progress(SaveStore.new(temp_dir()).profile(), Nights.total())
	for night in range(1, won + 1):
		profile.campagna.vinte[Campaign.EXPERT][night] = false
	return profile


func _end(profile: Dictionary, night: int, phase: StringName) -> void:
	var s := RunState.new_run(night, night)
	s.phase = phase
	Campaign.record_end(profile, s)


func _arena() -> Arena:
	var tree := Engine.get_main_loop() as SceneTree
	var arena: Arena = load("res://view/arena.tscn").instantiate()
	tree.root.add_child(arena)
	await tree.process_frame
	arena.set_process(false)
	return arena
