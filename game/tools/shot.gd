extends Node
## Cattura scene in PNG e controlla il buio pixel per pixel. Apre una finestrella: serve uno schermo.
## Uso: godot --path game res://tools/shot.tscn -- --caso=NOME[,NOME] --out=FILE [--dim=360x808[,LxA]]
## Con più casi o misure ogni immagine si chiama FILE-caso-misura.png. Esce con 1 se un controllo fallisce.
## Casi:
##   creature_buio  tutte le creature nel buio; senza occhi, anche appena colpite, l'immagine è
##                  identica a quella vuota
##   creature_luce  le stesse alla luce
##   boss_bordo     un boss a metà sul bordo; il bordo cade nello stesso punto a ogni misura
##   mare           l'isola senza nemici: il mare c'è, ha due colori, sta oltre i 10 metri con ogni luce, e
##                  nessun quadretto si accende e si spegne in poco tempo
##   preparazione, combattimento, pausa  la schermata di gioco al round 15
##   carta_aperta  il combattimento con l'effetto di una carta aperto
##   scheda, scheda_supporto  il combattimento con la scheda di chi combatte e di chi aiuta
##   eroe, eroe_combattimento  la pagina Eroe in preparazione, e in combattimento all'ultimo round
##   ordine_becchino, ordine_veggente, ordine_guardiano  il combattimento appena dato un ordine
##   scheda_eroe  la scheda di chi combatte con dei potenziamenti comprati
##   prima_preparazione  la stessa al round 1
##   menu_prima, menu, menu_notte, menu_finita, conferma  il menu la prima volta, con una partita libera in corso, con
##              una notte in corso, con tutte le notti vinte, e la scelta tra continuare e ricominciare
##   campagna_CASO  la pagina della campagna, vedi CAMPAIGNS; con _cima o _fondo in più, i due estremi della scala
##   campagna_NOTTE[_corso]  la stessa pagina aperta su una notte qualunque; con _corso, nel suo caso più alto: in
##              corso, persa tre volte e senza la scorta. Mostra i titoli delle notti: non va consegnata
##   fine_scorta  una notte persa quando si può accendere la scorta: va usato come notte_NOTTE_fine_scorta
##   ordine, carte, fine, fine_vinta, impostazioni  le altre schermate, senza salvataggi
##   carte_cambiate  le carte appena cambiate, al posto di quelle di prima
##   tutorial_notte, tutorial_occhi, tutorial_luce, tutorial_eroi, tutorial_risorse, tutorial_ordini
##              le pagine del tutorial, sopra il menu
##   bestiario  la griglia con voci di ogni livello, alcune nuove
##   voce_studiata, voce_avvistata, voce_boss  le schede di tre voci del bestiario
##   notte_NOTTE_CASO  la schermata di gioco, o una tra ordine, carte e fine, in quella notte: per esempio
##              notte_6_pausa. Con "quattro" al posto del numero, una notte di prova con tutti gli eroi. Le notti che
##              il gioco non ha ancora si leggono da tests/dati/notti_intere.json
##   notte_NOTTE_anteprima  la preparazione con tutti gli occhi accesi insieme, come in gioco non succede
##   notte_NOTTE_faro, notte_NOTTE_squadra  la pagina Faro in preparazione, e la squadra piena ma senza chi non può
##              mancare
##   storia_NOTTE_PARTE[_PAGINA]  una pagina della storia, per esempio storia_6_dopo_2
##   diario_vuoto, diario_meta, diario_pieno  il diario; con _fondo in più, l'ultima parte

const PLAY: PackedScene = preload("res://ui/play.tscn")
const PLAY_CASES: Array[String] = ["preparazione", "combattimento", "carta_aperta", "pausa",
		"prima_preparazione", "scheda", "scheda_supporto",
		"eroe", "eroe_combattimento", "scheda_eroe", "faro", "anteprima",
		"ordine_becchino", "ordine_veggente", "ordine_guardiano"]
const SCREENS := {
	"menu": preload("res://ui/menu.tscn"), "menu_prima": preload("res://ui/menu.tscn"),
	"menu_notte": preload("res://ui/menu.tscn"),
	"menu_finita": preload("res://ui/menu.tscn"), "conferma": preload("res://ui/menu.tscn"),
	"ordine": preload("res://ui/order.tscn"), "squadra": preload("res://ui/order.tscn"), "carte": preload("res://ui/cards.tscn"),
	"carte_cambiate": preload("res://ui/cards.tscn"),
	"fine_scorta": preload("res://ui/result.tscn"),
	"fine": preload("res://ui/result.tscn"), "fine_vinta": preload("res://ui/result.tscn"),
	"bestiario": preload("res://ui/bestiary.tscn"),
	"voce_studiata": preload("res://ui/bestiary.tscn"), "voce_avvistata": preload("res://ui/bestiary.tscn"),
	"voce_boss": preload("res://ui/bestiary.tscn"),
	"impostazioni": preload("res://ui/settings.tscn"),
	"tutorial_notte": preload("res://ui/menu.tscn"), "tutorial_occhi": preload("res://ui/menu.tscn"),
	"tutorial_luce": preload("res://ui/menu.tscn"), "tutorial_eroi": preload("res://ui/menu.tscn"),
	"tutorial_risorse": preload("res://ui/menu.tscn"), "tutorial_ordini": preload("res://ui/menu.tscn"),
}
## Un bestiario a metà: id → [visti, uccisi, livello già letto].
const BESTIARY := {
	&"naufrago": [48, 41, 3], &"levriero": [23, 19, 2], &"grappolo": [9, 6, 2], &"larva": [21, 17, 3],
	&"polena": [2, 0, 0], &"palombaro": [3, 2, 3], &"banco": [1, 0, 1],
}
const SHEETS := {"voce_studiata": &"naufrago", "voce_avvistata": &"polena", "voce_boss": &"palombaro"}
const STORY: PackedScene = preload("res://ui/story.tscn")
const DIARY: PackedScene = preload("res://ui/diary.tscn")
const CAMPAIGN: PackedScene = preload("res://ui/campaign.tscn")
const PHONE_FROM_PX := 800.0
const PHONE_MARGINS := Vector4(0, 47, 0, 21)
## Caso → quante notti sono vinte, quali con la scorta, quale è in corso e in quale si è perso tre volte. `aid`:
## quella in corso ha la scorta. `ask`: si è chiesto di cominciarne un'altra.
const CAMPAIGNS := {
	"inizio": {won = 0}, "meta": {won = 3}, "finita": {won = 99}, "segno": {won = 4, aided = [2, 4]},
	"scorta": {won = 2, lost = 3}, "corso": {won = 4, run = 5}, "corsoscorta": {won = 5, run = 6, lost = 6},
	"conferma": {won = 4, run = 5, ask = 2}, "nebbia": {won = 5},
	"scortata": {won = 5, run = 6, lost = 6, aid = true},
}
## Fino a che notte è letto il diario.
const DIARIES := {"vuoto": 0, "meta": 3, "pieno": 99}
const LAST_ROUND := 15
## La notte che diventa quella di prova.
const FOUR_NIGHT := 3
## Il round delle altre immagini: gli altri casi sono all'ultimo.
const ROUNDS := {"prima_preparazione": 1, "eroe": 12, "ordine_becchino": 4, "ordine_veggente": 9, "ordine_guardiano": 13}
const HERO_LEVELS := {&"lampada_rovente": 2, &"raggio_lungo": 1, &"fuoco_vivo": 3}
const FRAME_S := 1.0 / 60.0
## Quando ci sono in campo due gruppi e il boss.
const FIGHT_S := 16.0
const ORDER_WAIT_S := 30.0
const ARENA: PackedScene = preload("res://view/arena.tscn")
const DEFAULT_SIZE := "360x808"
## Tempo della scena, sempre lo stesso: due catture sono confrontabili.
const TIME_S := 1.0
## Al primo round, in un momento in cui due paia di occhi sono accese.
const FIRST_ROUND_S := 0.4
## Luce che contiene tutte le creature, più larga di quella di gioco.
const ALL_LIT_M := 14.5
const BOSS := &"palombaro"
const EDGE_LIGHT_M := 6.0
## Lati, in gradi, da cui si misura il bordo: lontani dal boss, che sta a destra.
const EDGE_SIDES := Vector2(120.0, 240.0)
const EDGE_TOLERANCE_PX := 0.75
## Creatura → gradi e metri dal faro.
const PLACES := {
	&"palombaro": Vector2(90.0, 9.5), &"soffio": Vector2(210.0, 9.5), &"banco": Vector2(330.0, 9.5),
	&"naufrago": Vector2(30.0, 5.2), &"levriero": Vector2(150.0, 5.2), &"larva": Vector2(270.0, 5.0),
	&"grappolo": Vector2(22.0, 10.5), &"polena": Vector2(262.0, 9.6), &"granchio": Vector2(158.0, 10.5),
	&"falena": Vector2(282.0, 9.8),
}

## Luci con cui il mare non deve cambiare posto, in metri.
const SEA_LIGHTS: Array[float] = [0.0, 4.0, 8.0, 10.0]
const LAND_M := 10.0
## Da qui in là c'è solo mare: la costa più lontana, con un quadretto di margine.
const OPEN_SEA_M := 11.0
## Quanta parte del mare aperto è onda.
const WAVES_SHARE := Vector2(0.04, 0.30)
## Per quanto si guarda il mare, ogni quanto, e quanto un quadretto resta com'è prima di cambiare ancora.
const SEA_WATCH_S := 12.0
const SEA_STEP_S := 0.1
const SEA_STILL_S := 1.5

var _failed := false
## La notte del caso, 0 per la partita libera.
var _night := 0


func _ready() -> void:
	get_window().size = Vector2i(200, 120)
	var options := {"caso": "", "out": "", "dim": DEFAULT_SIZE}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		if parts.size() == 2 and parts[0] in options:
			options[parts[0]] = parts[1]
		else:
			_fail("opzione sconosciuta: " + arg)
	var cases: PackedStringArray = options.caso.split(",", false)
	var sizes: PackedStringArray = options.dim.split(",", false)
	if cases.is_empty() or options.out.is_empty():
		_fail("servono --caso e --out")
	for case_name in cases:
		if _failed:
			break
		for size_text in sizes:
			var image := await _shoot(case_name, size_text)
			if image == null:
				break
			var path: String = options.out
			if cases.size() * sizes.size() > 1:
				path = "%s-%s-%s.png" % [path.get_basename(), case_name, size_text]
			if image.save_png(path) != OK:
				_fail("immagine non scritta: " + path)
	get_tree().quit(1 if _failed else 0)


## Prepara la scena di un caso, la controlla e ne restituisce l'immagine.
func _shoot(case_name: String, size_text: String) -> Image:
	var viewport := _viewport(size_text)
	if viewport == null:
		return null
	_night = 0
	Db.reset()
	if case_name.begins_with("notte_"):
		case_name = _begin_night(case_name.trim_prefix("notte_"))
	if case_name in PLAY_CASES:
		return await _shoot_play(viewport, case_name)
	if case_name in SCREENS:
		return await _shoot_screen(viewport, case_name)
	if case_name.begins_with("storia_"):
		return await _shoot_story(viewport, case_name.split("_"))
	if case_name.begins_with("campagna_"):
		return await _shoot_campaign(viewport, case_name.split("_"))
	if case_name.begins_with("diario_"):
		return await _shoot_diary(viewport, case_name.split("_"))
	var arena: Arena = ARENA.instantiate()
	viewport.add_child(arena)
	arena.set_process(false)
	arena.position = (viewport.get_visible_rect().size / 2.0).floor()
	var c := Combat.new(RunState.new_run(1), {groups = [], bosses = []})
	match case_name:
		"creature_buio":
			c.light = Db.rules().luce.effettiva_min_m
			_spawn_all(c)
		"creature_luce":
			c.light = ALL_LIT_M
			_spawn_all(c)
		"boss_bordo":
			c.light = EDGE_LIGHT_M
			c.spawn(BOSS, 0.0, EDGE_LIGHT_M)
		"mare":
			pass
		_:
			_fail("caso sconosciuto: " + case_name)
			viewport.free()
			return null
	arena.bind(c)
	arena.sync(1.0)
	arena.advance(TIME_S)
	# Il primo fotogramma ha tutti gli occhi aperti.
	for view: EnemyView in arena.views.values():
		view.eyes.frame = 0
	var image := await _capture(viewport)
	if case_name == "boss_bordo":
		await _check_edge(viewport, arena, size_text)
	elif case_name == "mare":
		await _check_sea(viewport, arena)
	else:
		await _check_dark(viewport, arena, case_name == "creature_buio")
	viewport.free()
	return image


## Sceglie la notte di un caso e ne restituisce il resto del nome.
func _begin_night(text: String) -> String:
	var parts := text.split("_", true, 1)
	_night = parts[0].to_int()
	_load_night(_night)
	if parts[0] == "quattro":
		_night = FOUR_NIGHT
		Db.override("notti.%d" % _night, Db.night(_night).merged({
				eroi = ["cerusico", "becchino", "veggente", "guardiano"],
				boss = ["palombaro", "soffio", "banco", "palombaro"]}, true))
	return parts[-1]


func _load_night(night: int) -> void:
	if night > Nights.count():
		Db.load_nights("res://tests/dati/notti_intere.json")


## La partita di un caso, al round dato o all'ultimo che la notte permette.
func _controller(round_number: int) -> RunController:
	if _night == 0:
		return Play.debug_controller(round_number)
	var last := Nights.rounds(_night)
	return Play.debug_controller(last if round_number == LAST_ROUND else mini(round_number, last),
			Nights.teams(_night)[0], _night)


## La schermata di gioco, fatta avanzare a mano: la finestrella può perdere il primo piano, e la pausa
## che ne segue non deve entrare nelle altre immagini.
func _shoot_play(viewport: SubViewport, case_name: String) -> Image:
	var play: Play = PLAY.instantiate()
	play.controller = _controller(ROUNDS.get(case_name, LAST_ROUND))
	if case_name == "scheda_supporto" and play.controller.state.supports().is_empty():
		_fail("notte %d: con un eroe solo non aiuta nessuno" % _night)
		play.free()
		viewport.free()
		return null
	if case_name == "faro":
		play.controller.state.artifact = &"campana"
	if "eroe" in case_name:
		play.controller.state.eyes = 38
		play.controller.state.hero_upgrades.merge(HERO_LEVELS, true)
	viewport.add_child(play)
	play.set_process(false)
	if case_name not in ["preparazione", "prima_preparazione", "eroe", "faro", "anteprima"]:
		play.controller.ignite()
		play.show_phase()
	play.ticker.paused = false
	var seconds: float = {"preparazione": TIME_S, "prima_preparazione": FIRST_ROUND_S, "eroe": TIME_S,
			"faro": TIME_S, "anteprima": TIME_S}.get(case_name, FIGHT_S)
	for i in roundi(seconds / FRAME_S):
		play.advance(FRAME_S)
	if case_name.begins_with("ordine_"):
		_give_order(play)
	elif case_name == "pausa":
		play.pause()
	elif case_name == "carta_aperta":
		var buttons: Array[Button] = play.get_node("%Panel").get_node("%Cards").shown_buttons()
		buttons[mini(1, buttons.size() - 1)].button_pressed = true
	elif case_name in ["eroe", "eroe_combattimento"]:
		play.get_node("%Panel").get_node("%HeroTab").button_pressed = true
	elif case_name == "anteprima":
		for view in play.arena.preview_views:
			view.eyes.visible = true
			view.eyes.modulate.a = 1.0
	elif case_name == "faro":
		play.get_node("%Panel").get_node("%TowerTab").button_pressed = true
	elif case_name in ["scheda", "scheda_eroe"]:
		play.get_node("%Crew").opened.emit(play.controller.state.active())
	elif case_name == "scheda_supporto":
		play.get_node("%Crew").opened.emit(play.controller.state.supports()[0])
	# La disposizione si sistema in più fotogrammi.
	for i in 3:
		await get_tree().process_frame
	play.get_node("%Pause").visible = case_name == "pausa"
	var image := await _capture(viewport)
	viewport.free()
	return image


## Tocca il nemico colpibile più lontano appena ce ne sono tre. La Fossa la prende in mano prima, e poi
## aspetta che sia pronta.
func _give_order(play: Play) -> void:
	var attacks := play.controller.combat.attacks
	if play.controller.state.active() == &"becchino":
		play._ask_fossa(Vector2.ZERO)
	for i in roundi(ORDER_WAIT_S / FRAME_S):
		play.advance(FRAME_S)
		var lit := play.controller.combat.enemies.filter(attacks.can_hit)
		if lit.size() >= 3 and attacks.fossa_ready():
			lit.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.r > b.r)
			var at := play.arena.views[lit[0].uid].position
			# Di lato, dove la linea non è coperta da chi arriva.
			play._tap_field(at.orthogonal() if play.controller.state.active() == &"guardiano" else at)
			return
	_fail("nessun momento adatto a un ordine")


## Una delle altre schermate, con una partita inventata.
func _shoot_screen(viewport: SubViewport, case_name: String) -> Image:
	var state := _controller(9).state
	state.phase = &"won" if case_name == "fine_vinta" else &"lost"
	state.eyes = 38
	if _night == 0:
		state.offered.assign([&"sguardo_lungo", &"fossa_luminosa", &"notte_corta"])
	else:
		Deck.offer(state)
	state.stats.cards_taken = [&"fame_di_terra", &"epitaffio"]
	state.stats.damage_by_char = {&"becchino": 1900.0, &"veggente": 1400.0}
	state.stats.damage_to_tower_by_enemy = {&"naufrago": 40.0, &"polena": 75.0, &"levriero": 20.0}
	if case_name == "carte_cambiate":
		Deck.redraw(state)
	var screen: Control = SCREENS[case_name].instantiate()
	match case_name:
		"menu", "conferma", "menu_notte", "menu_finita":
			screen.run = {round = 9}
			screen.night = Nights.count() + 1 if case_name == "menu_finita" else 4
			screen.discovered = BESTIARY.size()
			if case_name == "menu_notte":
				screen.night_run = {night = 4, round = 3}
		"ordine", "squadra", "carte", "carte_cambiate", "fine", "fine_vinta", "fine_scorta":
			screen.state = state
			if case_name == "fine_scorta":
				screen.aid_available = true
		"bestiario", "voce_studiata", "voce_avvistata", "voce_boss":
			for id: StringName in BESTIARY:
				var numbers: Array = BESTIARY[id]
				screen.bestiary[id] = {seen = numbers[0], kills = numbers[1], read = numbers[2]}
	if case_name in ["fine", "fine_scorta"]:
		screen.discoveries.assign([&"levriero", &"polena", &"banco"])
	viewport.add_child(screen)
	if case_name in SHEETS:
		screen.tiles[SHEETS[case_name]].tapped.emit()
	elif case_name == "conferma":
		screen.get_node("%Free").pressed.emit()
	elif case_name.begins_with("tutorial_"):
		screen.get_node("%HowTo").pressed.emit()
		for i in TutorialPopup.PAGES.find(case_name.trim_prefix("tutorial_")):
			screen.get_node("%Tutorial").get_node("%Next").pressed.emit()
	elif case_name == "ordine":
		screen.tiles.values()[-1].pressed.emit()
	elif case_name == "squadra":
		for id: StringName in screen.tiles:
			if id not in Nights.required(_night) and &"" in screen.places:
				screen.tiles[id].pressed.emit()
	elif case_name == "carte":
		screen.entries[state.offered[1]].tapped.emit()
	for i in 4:
		await get_tree().process_frame
	var image := await _capture(viewport)
	viewport.free()
	return image


## `parts`: "storia", notte, parte e, se non è la prima, pagina.
func _shoot_story(viewport: SubViewport, parts: PackedStringArray) -> Image:
	var screen: StoryScreen = STORY.instantiate()
	screen.night = parts[1].to_int()
	screen.part = StringName(parts[2])
	screen.fewer_flashes = true
	viewport.add_child(screen)
	for i in (parts[3].to_int() - 1 if parts.size() > 3 else 0):
		screen.get_node("%Tap").pressed.emit()
	return await _shoot_settled(viewport)


func _shoot_campaign(viewport: SubViewport, parts: PackedStringArray) -> Image:
	var case: Dictionary = CAMPAIGNS.get(parts[1], {})
	if case.is_empty():
		var night := parts[1].to_int()
		_load_night(night)
		case = {won = night - 1}
		if parts.size() > 2:
			case.merge({run = night, lost = night})
	var screen: CampaignScreen = CAMPAIGN.instantiate()
	screen.profile = {campagna = Campaign.read({})}
	for night in range(1, mini(case.won, Nights.count()) + 1):
		screen.profile.campagna.vinte[Campaign.NORMAL][night] = night in case.get("aided", [])
	if "lost" in case:
		screen.profile.campagna.sconfitte[case.lost] = Db.rules().campagna.scorta.dopo_sconfitte
	if "run" in case:
		screen.run = {night = case.run, round = 4, aid = case.get("aid", false)}
	# Come sul telefono: sopra la fotocamera, sotto la barra. Gli schermi corti non le hanno.
	var box := MarginContainer.new()
	box.size = viewport.get_visible_rect().size
	if box.size.y > PHONE_FROM_PX:
		Play.set_margins(box, PHONE_MARGINS)
	viewport.add_child(box)
	box.add_child(screen)
	for i in 4:
		await get_tree().process_frame
	if "ask" in case:
		screen.get_node("%Stair").chosen.emit(case.ask)
		screen.get_node("%Start").pressed.emit()
	if parts[-1] in ["cima", "fondo"]:
		screen.get_node("%Scroll").scroll_vertical = 0 if parts[-1] == "cima" else 100000
	return await _shoot_settled(viewport)


func _shoot_diary(viewport: SubViewport, parts: PackedStringArray) -> Image:
	var screen: DiaryScreen = DIARY.instantiate()
	var read := {}
	for night in Story.nights():
		if night <= DIARIES[parts[1]]:
			read[night] = [&"prima", &"dopo"]
		elif night == DIARIES[parts[1]] + 1 and night > 1:
			read[night] = [&"prima"]
	screen.profile = {campagna = {lette = read}}
	viewport.add_child(screen)
	if parts.size() > 2:
		for i in 4:
			await get_tree().process_frame
		screen.get_node("%Scroll").scroll_vertical = 100000
	return await _shoot_settled(viewport)


func _shoot_settled(viewport: SubViewport) -> Image:
	for i in 4:
		await get_tree().process_frame
	var image := await _capture(viewport)
	viewport.free()
	return image


func _spawn_all(c: Combat) -> void:
	for kind: StringName in PLACES:
		var place: Vector2 = PLACES[kind]
		c.spawn(kind, deg_to_rad(place.x), place.y)


## Una tela con le stesse regole della finestra di gioco: base 360×800, aspetto "expand".
func _viewport(size_text: String) -> SubViewport:
	var numbers := size_text.split("x")
	var pixels := Vector2i(numbers[0].to_int(), numbers[-1].to_int())
	if numbers.size() != 2 or pixels.x <= 0 or pixels.y <= 0:
		_fail("misura non valida: " + size_text)
		return null
	var base := Vector2(ProjectSettings.get_setting("display/window/size/viewport_width"),
			ProjectSettings.get_setting("display/window/size/viewport_height"))
	var ratio := minf(pixels.x / base.x, pixels.y / base.y)
	var viewport := SubViewport.new()
	viewport.size = pixels
	viewport.size_2d_override = Vector2i((pixels / ratio).round())
	viewport.size_2d_override_stretch = true
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	return viewport


func _capture(viewport: SubViewport) -> Image:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()


## Il mare c'è, solo oltre i 10 metri e solo dei suoi due colori; e scorre senza lampeggiare.
func _check_sea(viewport: SubViewport, arena: Arena) -> void:
	arena.tower.visible = false
	var ratio := _ratio(viewport)
	var deep := Sea.DEEP.to_rgba32()
	var wave := Sea.WAVE.to_rgba32()
	for light in SEA_LIGHTS:
		arena.set_light(light)
		var image := await _capture(viewport)
		var waves := 0
		var total := 0
		var others := 0
		var nearest := INF
		for y in image.get_height():
			for x in image.get_width():
				var away := (Vector2(x + 0.5, y + 0.5) / ratio).distance_to(arena.position) / Arena.PX_PER_M
				var colour := image.get_pixel(x, y).to_rgba32()
				if colour == wave:
					nearest = minf(nearest, away)
				if away > OPEN_SEA_M:
					total += 1
					waves += int(colour == wave)
					others += int(colour != wave and colour != deep)
		var share := float(waves) / total
		print("MARE luce %.0f: onde %.1f%% del mare aperto, pixel di altri colori %d, onda più vicina a %.2f m" % [
				light, share * 100.0, others, nearest])
		if share < WAVES_SHARE.x or share > WAVES_SHARE.y or others > 0:
			_fail("il mare non si vede come deve")
		if nearest < LAND_M:
			_fail("il mare arriva sotto i 10 metri")
	await _check_sea_is_calm(viewport, arena)


## Un punto per quadretto: chi cambia due volte in poco tempo lampeggia. Qualcuno però deve cambiare.
func _check_sea_is_calm(viewport: SubViewport, arena: Arena) -> void:
	var ratio := _ratio(viewport)
	var points: Array[Vector2i] = []
	var area := viewport.get_visible_rect().size
	for y in range(1, int(area.y), 2):
		for x in range(1, int(area.x), 2):
			if Vector2(x, y).distance_to(arena.position) > OPEN_SEA_M * Arena.PX_PER_M:
				points.append(Vector2i(Vector2(x, y) * ratio))
	var last := PackedInt32Array()
	var changed_at := PackedFloat32Array()
	last.resize(points.size())
	changed_at.resize(points.size())
	changed_at.fill(-INF)
	var changes := 0
	var blinks := 0
	for step in roundi(SEA_WATCH_S / SEA_STEP_S):
		arena.advance(SEA_STEP_S)
		var image := await _capture(viewport)
		var now := step * SEA_STEP_S
		for i in points.size():
			var colour := int(image.get_pixelv(points[i]).to_rgba32())
			if step > 0 and colour != last[i]:
				changes += 1
				blinks += int(now - changed_at[i] < SEA_STILL_S)
				changed_at[i] = now
			last[i] = colour
	print("MARE in %.0f s: %d cambi su %d quadretti, %d cambiati due volte in meno di %.1f s" % [
			SEA_WATCH_S, changes, points.size(), blinks, SEA_STILL_S])
	if changes == 0 or blinks > 0:
		_fail("il mare è fermo o lampeggia")


## La stessa scena con e senza nemici, sempre senza occhi. Alla luce le due immagini devono essere
## diverse: dimostra che il confronto vede davvero i corpi.
func _check_dark(viewport: SubViewport, arena: Arena, expect_same: bool) -> void:
	for view: EnemyView in arena.views.values():
		view.hit()
		view.recover(0.0)
	var bodies := await _bodies_only(viewport, arena)
	print("BUIO pixel dei corpi visibili: %d (%s)" % [bodies.count,
			"devono essere 0" if expect_same else "devono essere molti"])
	if (bodies.count == 0) != expect_same:
		_fail("il controllo del buio non torna")


## Confronta la scena senza occhi con quella senza nemici: quanti pixel cambiano, e fino a che
## distanza dal faro, in pixel della base.
func _bodies_only(viewport: SubViewport, arena: Arena) -> Dictionary:
	for view: EnemyView in arena.views.values():
		view.eyes.visible = false
	var with_bodies := await _capture(viewport)
	for view: EnemyView in arena.views.values():
		view.visible = false
	var empty := await _capture(viewport)
	var ratio := _ratio(viewport)
	var count := 0
	var farthest := 0.0
	for y in empty.get_height():
		for x in empty.get_width():
			if empty.get_pixel(x, y) != with_bodies.get_pixel(x, y):
				count += 1
				farthest = maxf(farthest, (Vector2(x + 0.5, y + 0.5) / ratio).distance_to(arena.position))
	return {count = count, farthest = farthest, empty = empty}


## Misura il raggio della luce nell'immagine: in pixel della base è lo stesso a ogni misura.
func _check_edge(viewport: SubViewport, arena: Arena, size_text: String) -> void:
	var bodies := await _bodies_only(viewport, arena)
	var expected := EDGE_LIGHT_M * Arena.PX_PER_M
	# A metà della sfumatura.
	var middle: float = expected - Db.rules().luce.bordo_m * Arena.PX_PER_M / 2.0
	var measured := _measure_edge(bodies.empty, arena.position, _ratio(viewport), middle)
	print("BORDO %s: raggio %.2f px su %d di larghezza (atteso %.2f), corpo del boss fino a %.2f px (limite %.2f)" % [
			size_text, measured, viewport.size_2d_override.x, middle, bodies.farthest, expected])
	if absf(measured - middle) > EDGE_TOLERANCE_PX:
		_fail("il bordo della luce non è dove deve")
	if bodies.count == 0 or bodies.farthest > expected:
		_fail("il corpo del boss non si ferma al bordo")


## Il raggio a cui il calore medio (rosso meno blu) scende a metà tra dentro e fuori.
func _measure_edge(image: Image, center: Vector2, ratio: float, middle: float) -> float:
	const MARGIN_PX := 8.0
	const STEP_PX := 0.25
	var half := (_warmth(image, center, ratio, middle - MARGIN_PX)
			+ _warmth(image, center, ratio, middle + MARGIN_PX)) / 2.0
	var radius := middle - MARGIN_PX
	while radius < middle + MARGIN_PX and _warmth(image, center, ratio, radius) > half:
		radius += STEP_PX
	return radius


func _warmth(image: Image, center: Vector2, ratio: float, radius: float) -> float:
	const SAMPLES := 720
	var total := 0.0
	for i in SAMPLES:
		var angle := deg_to_rad(lerpf(EDGE_SIDES.x, EDGE_SIDES.y, float(i) / SAMPLES))
		var pixel := image.get_pixelv(Vector2i((center + Vector2.from_angle(angle) * radius) * ratio))
		total += pixel.r - pixel.b
	return total / SAMPLES


func _ratio(viewport: SubViewport) -> float:
	return viewport.size.x / viewport.get_visible_rect().size.x


func _fail(message: String) -> void:
	printerr("ERRORE: ", message)
	_failed = true
