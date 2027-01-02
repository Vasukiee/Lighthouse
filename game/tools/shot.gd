extends Node
## Cattura scene in PNG e controlla il buio pixel per pixel. Apre una finestrella: serve uno schermo.
## Uso: godot --path game res://tools/shot.tscn -- --caso=NOME[,NOME] --out=FILE [--dim=360x808[,LxA]]
## Con più casi o misure ogni immagine si chiama FILE-caso-misura.png. Esce con 1 se un controllo fallisce.
## Casi:
##   creature_buio  tutte le creature nel buio; senza occhi, anche appena colpite, l'immagine è
##                  identica a quella vuota
##   creature_luce  le stesse alla luce
##   boss_bordo     un boss a metà sul bordo; il bordo cade nello stesso punto a ogni misura
##   mare           l'isola senza nemici: il mare ha due colori e resta al buio con ogni luce, non copre mai la
##                  terra, e la terra al buio ha solo i suoi. Le linee delle fasce si leggono anche sulla roccia. E
##                  nessun quadretto di mare o di terra si accende e si spegne in poco tempo
##   preparazione, combattimento, pausa  la schermata di gioco al round 15
##   ricomincia  la pausa quando chiede se ricominciare
##   crollo, crollo_lato, buio  una partita appena persa: il faro che sprofonda, che si rovescia, e quando è a terra
##   uscita, giorno  una partita appena vinta: chi l'ha chiusa fa il suo gesto, e la fine. In una notte la fine è la sua,
##              e non va consegnata
##   luce_un_terzo, luce_due_terzi  a che punto è la luce che si allarga, a notte vinta: va usato come notte_NOTTE_luce_un_terzo
##   carta_aperta  il combattimento con l'effetto di una carta aperto
##   scheda, scheda_supporto  il combattimento con la scheda di chi combatte e di chi aiuta
##   eroe, eroe_combattimento  la pagina Eroe in preparazione, e in combattimento all'ultimo round
##   ordine_becchino, ordine_veggente, ordine_guardiano  il combattimento appena dato un ordine
##   scheda_eroe  la scheda di chi combatte con dei potenziamenti comprati
##   prima_preparazione  la stessa al round 1
##   menu_prima, menu, menu_notte, menu_finita, conferma  il menu la prima volta, con una partita libera in corso, con
##              una notte in corso, con tutte le notti vinte, e la scelta tra continuare e ricominciare
##   menu_aggiornamento  il menu quando c'è una versione nuova da scaricare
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
##   mossa_BOSS_UCCISIONI_SECONDI  la scheda di un boss con la sua scena a quel punto, per esempio mossa_soffio_0_3
##   relitto_METRI, relitto_largo_OBLO, relitto_torna_METRI  il round 10 con il Relitto arrivato a quei metri, al largo con
##              quegli oblò accesi, o a quei metri dopo che è tornato, con la luce larga. Gli eroi non lo colpiscono
##   nenia_MOMENTO_QUANTI  il round 10 con la Nenia e tanti nel velo: cammina, canta (a metà), rialza (appena in piedi) o
##              cade (a metà della fine). Con un terzo numero, il lato in gradi: 0 a destra, 90 in basso
##   notte_NOTTE_CASO  la schermata di gioco, o una tra ordine, carte e fine, in quella notte: per esempio
##              notte_6_pausa. Con "quattro" al posto del numero, una notte di prova con tutti gli eroi
##   notte_NOTTE_anteprima  la preparazione con tutti gli occhi accesi insieme, come in gioco non succede
##   notte_NOTTE_faro, notte_NOTTE_squadra  la pagina Faro in preparazione, e la squadra piena ma senza chi non può
##              mancare
##   pescatore_CASO, cieco_CASO  lo stesso caso della partita libera, con lui che combatte o tra cui scegliere
##   cieco_lampada_spenta  il combattimento un attimo dopo che il Cieco ha spento la lampada
##   pescatore_pescato, pescatore_pescato_boss  il combattimento mentre l'amo tira fuori dal buio chi si è appena toccato
##   pescatore_amo_automatico, pescatore_amo_manuale  il combattimento con l'amo nei due modi
##   ordine_mappe  la scelta della squadra quando a uno mancano ancora delle mappe
##   ordine_mare, ordine_mare_visto, ordine_mare_visti  la squadra al completo tra tutti gli eroi, con ciò che ne pensa il
##              mare: la prima volta, e dopo averci vinto una e due volte
##   preparazione_mare  la preparazione del primo round con una squadra che il mare conosce
##   storia_NOTTE_PARTE[_PAGINA]  una pagina della storia, per esempio storia_6_dopo_2
##   nemesi_NOME_MOMENTO[_GRADI]  il campo di un duello: silenzio, occhi (appena aperti), una posa (cammina, terra...), frusta,
##              la lenza mollata della Sfuggita (molle), una posa con _tardi quando sta per finire, momento, muore, svanita, guarda (ha vinto lei). GRADI è da
##              che parte sta: 0 a destra, 90 in basso
##   titoli_SECONDI  i titoli di coda a quel punto, per esempio titoli_12
##   sbloccato  cosa si è aperto a campagna finita
##   diario_vuoto, diario_meta, diario_pieno  il diario; con _fondo in più, l'ultima parte

const PLAY: PackedScene = preload("res://ui/play.tscn")
const PLAY_CASES: Array[String] = ["preparazione", "combattimento", "carta_aperta", "pausa", "ricomincia",
		"prima_preparazione", "preparazione_mare", "scheda", "scheda_supporto",
		"eroe", "eroe_combattimento", "scheda_eroe", "faro", "anteprima",
		"lampada_spenta", "pescato", "pescato_boss", "amo_automatico", "amo_manuale", "ordine_becchino", "ordine_veggente", "ordine_guardiano",
		"crollo", "crollo_lato", "buio", "uscita", "giorno", "luce_un_terzo", "luce_due_terzi"]
## Da quanto è spenta la lampada.
const LAMP_OFF_S := 1.0
## Da quanto lo tira.
const PULLED_S := 0.5
## A che punto della sua scena si ferma ogni caso, in secondi.
const ENDINGS := {"crollo": 0.8, "crollo_lato": 0.8, "buio": 2.5, "uscita": 1.4, "giorno": 10.0,
		"luce_un_terzo": 2.87, "luce_due_terzi": 3.43}
const SCREENS := {
	"menu": preload("res://ui/menu.tscn"), "menu_prima": preload("res://ui/menu.tscn"),
	"menu_aggiornamento": preload("res://ui/menu.tscn"),
	"menu_notte": preload("res://ui/menu.tscn"),
	"menu_finita": preload("res://ui/menu.tscn"), "conferma": preload("res://ui/menu.tscn"),
	"ordine": preload("res://ui/order.tscn"), "ordine_mappe": preload("res://ui/order.tscn"), "ordine_mare": preload("res://ui/order.tscn"), "ordine_mare_visto": preload("res://ui/order.tscn"), "ordine_mare_visti": preload("res://ui/order.tscn"), "squadra": preload("res://ui/order.tscn"), "carte": preload("res://ui/cards.tscn"),
	"carte_cambiate": preload("res://ui/cards.tscn"),
	"fine_scorta": preload("res://ui/result.tscn"),
	"fine": preload("res://ui/result.tscn"), "fine_vinta": preload("res://ui/result.tscn"),
	"bestiario": preload("res://ui/bestiary.tscn"),
	"voce_studiata": preload("res://ui/bestiary.tscn"), "voce_avvistata": preload("res://ui/bestiary.tscn"),
	"voce_boss": preload("res://ui/bestiary.tscn"),
	"impostazioni": preload("res://ui/settings.tscn"),
	"tutorial_notte": preload("res://ui/settings.tscn"), "tutorial_occhi": preload("res://ui/settings.tscn"),
	"tutorial_luce": preload("res://ui/settings.tscn"), "tutorial_eroi": preload("res://ui/settings.tscn"),
	"tutorial_risorse": preload("res://ui/settings.tscn"), "tutorial_ordini": preload("res://ui/settings.tscn"),
}
## Le squadre scelte nei casi del mare.
const SEA_TEAMS: Dictionary[String, Array] = {"ordine_mare": [&"pescatore", &"guardiano", &"veggente"], "ordine_mare_visto": [&"veggente", &"cieco", &"becchino"], "ordine_mare_visti": [&"veggente", &"cieco", &"becchino"]}
const SEA_WINS: Dictionary[String, int] = {"ordine_mare": 0, "ordine_mare_visto": 1, "ordine_mare_visti": 2}
## Un bestiario a metà: id → [visti, uccisi, livello già letto].
const BESTIARY := {
	&"naufrago": [48, 41, 3], &"levriero": [23, 19, 2], &"grappolo": [9, 6, 2], &"larva": [21, 17, 3],
	&"polena": [2, 0, 0], &"palombaro": [3, 2, 3], &"banco": [1, 0, 1],
}
const SHEETS := {"voce_studiata": &"naufrago", "voce_avvistata": &"polena", "voce_boss": &"palombaro"}
const STORY: PackedScene = preload("res://ui/story.tscn")
const CREDITS: PackedScene = preload("res://ui/credits.tscn")
const DIARY: PackedScene = preload("res://ui/diary.tscn")
const UNLOCKS: PackedScene = preload("res://ui/unlocks.tscn")
const CAMPAIGN: PackedScene = preload("res://ui/campaign.tscn")
const PHONE_FROM_PX := 800.0
const PHONE_MARGINS := Vector4(0, 47, 0, 21)
## Caso → quante notti sono vinte, quali con la scorta, quale è in corso e in quale si è perso tre volte. `aid`:
## quella in corso ha la scorta. `ask`: si è chiesto di cominciarne un'altra.
const CAMPAIGNS := {
	"inizio": {won = 0}, "meta": {won = 3}, "finita": {won = 99}, "segno": {won = 4, aided = [2, 4]},
	"scorta": {won = 2, lost = 3}, "corso": {won = 4, run = 5}, "corsoscorta": {won = 5, run = 6, lost = 6},
	"conferma": {won = 4, run = 5, ask = 2}, "nebbia": {won = 5},
	"scortata": {won = 5, run = 6, lost = 6, aid = true}, "esperto": {won = 99, expert = [1, 2, 3, 4]},
}
## Fino a che notte è letto il diario.
const DIARIES := {"vuoto": 0, "meta": 3, "pieno": 99}
const LAST_ROUND := 15
## La notte che diventa quella di prova.
const FOUR_NIGHT := 3
## Il round delle altre immagini: gli altri casi sono all'ultimo.
const ROUNDS := {"prima_preparazione": 1, "preparazione_mare": 1, "eroe": 12, "ordine_becchino": 4, "ordine_veggente": 9, "ordine_guardiano": 13}
const HERO_LEVELS := {&"lampada_rovente": 2, &"raggio_lungo": 1, &"fuoco_vivo": 3}
const FRAME_S := 1.0 / 60.0
## Da quanto dura la posa di un duello nell'immagine, quando non basta un attimo.
const DUEL_POSE_S := {"risepolto_colpisce": 0.7, "riflessa_colpisce": 0.8, "riflessa_palpebre": 0.1, "lungo_fila": 1.4,
		"scucito_aperto": 1.0, "scucito_colpito": 0.05, "riflessa_colpita": 0.1, "riflessa_chiude": 0.2}
## Quando ci sono in campo due gruppi e il boss.
const FIGHT_S := 16.0
const ORDER_WAIT_S := 30.0
const ARENA: PackedScene = preload("res://view/arena.tscn")
const DEFAULT_SIZE := "360x808"
## Tempo della scena, sempre lo stesso: due catture sono confrontabili.
const TIME_S := 1.0
## Al primo round, in un momento in cui due paia di occhi sono accese.
const FIRST_ROUND_S := 0.4
## Luce che contiene tutte le creature, più larga di quella di gioco. Chi sta oltre la riva resta coperto dal mare.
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

## Luci con cui il mare non deve cambiare, in metri. L'ultima arriva ben oltre la riva: in gioco non succede.
const SEA_LIGHTS: Array[float] = [0.0, 4.0, 8.0, 10.0, 14.5]
## Da qui in là c'è solo mare: la costa più lontana, con un quadretto di margine.
const OPEN_SEA_M := 11.0
## A luce spenta il faro rischiara ancora la terra attorno: più in là è al buio.
const DARK_LAND_M := 5.0
## Quanta parte del mare aperto è onda.
const WAVES_SHARE := Vector2(0.04, 0.30)
## Le luci con la linea più larga vicino alla roccia o sopra, in metri, e la fascia di chi combatte.
const LINE_LIGHTS: Array[float] = [9.2, 9.6, 10.0]
const LINE_HOME: Array[StringName] = [&"centro"]
## Quanta luce aggiunge la linea più larga: al massimo tante volte tanto da un lato che dall'altro, e tanta parte
## di quella attorno alla fascia di chi combatte.
const LINE_UNEVEN := 1.5
const LINE_BELOW_HOME := 0.75
## Quanto stacca dai quadretti accanto il suo decimo più debole, a sud, dove passa sulla roccia. Senza il rinforzo
## di coast.png non ci arriva.
const LINE_WEAKEST := 0.055
## Per quanto si guardano mare e terra, ogni quanto, e quanto un quadretto resta com'è prima di cambiare ancora.
const SEA_WATCH_S := 12.0
const SEA_STEP_S := 0.1
const SEA_STILL_S := 1.5

var _failed := false
## La notte del caso, 0 per la partita libera.
var _night := 0
## La squadra dei casi con il Pescatore o il Cieco, vuota negli altri.
var _team: Array[StringName] = []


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
	_team.clear()
	if case_name.begins_with("pescatore_"):
		case_name = case_name.trim_prefix("pescatore_")
		_team.assign([&"veggente", &"becchino", &"pescatore"])
	elif case_name.begins_with("cieco_"):
		case_name = case_name.trim_prefix("cieco_")
		_team.assign([&"veggente", &"becchino", &"cieco"])
	Db.reset()
	if case_name.begins_with("notte_"):
		case_name = _begin_night(case_name.trim_prefix("notte_"))
	if case_name in PLAY_CASES:
		return await _shoot_play(viewport, case_name)
	if case_name in SCREENS:
		return await _shoot_screen(viewport, case_name)
	if case_name.begins_with("storia_"):
		return await _shoot_story(viewport, case_name.split("_"))
	if case_name.begins_with("mossa_"):
		return await _shoot_move(viewport, case_name.split("_"))
	if case_name.begins_with("relitto_"):
		return await _shoot_wreck(viewport, case_name.split("_"))
	if case_name.begins_with("nenia_"):
		return await _shoot_singer(viewport, case_name.split("_"))
	if case_name.begins_with("titoli_"):
		return await _shoot_credits(viewport, case_name.split("_"))
	if case_name.begins_with("campagna_"):
		return await _shoot_campaign(viewport, case_name.split("_"))
	if case_name.begins_with("nemesi_"):
		return await _shoot_duel(viewport, case_name.split("_"))
	if case_name == "sbloccato":
		var unlocks: UnlocksScreen = UNLOCKS.instantiate()
		unlocks.unlocks.append(Campaign.EXPERT)
		unlocks.unlocks.append_array(Db.ids(&"personaggi").filter(Db.is_late))
		viewport.add_child(unlocks)
		return await _shoot_settled(viewport)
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
		await _check_lines(viewport, arena)
		await _check_calm(viewport, arena)
	else:
		await _check_dark(viewport, arena, case_name == "creature_buio")
	viewport.free()
	return image


## Sceglie la notte di un caso e ne restituisce il resto del nome.
func _begin_night(text: String) -> String:
	var parts := text.split("_", true, 1)
	_night = parts[0].to_int()
	if parts[0] == "quattro":
		_night = FOUR_NIGHT
		Db.override("notti.%d" % _night, Db.night(_night).merged({
				eroi = ["cerusico", "becchino", "veggente", "guardiano"],
				boss = ["palombaro", "soffio", "banco", "palombaro"]}, true))
	return parts[-1]


## La partita di un caso, al round dato o all'ultimo che la notte permette.
func _controller(round_number: int) -> RunController:
	if _night == 0:
		return Play.debug_controller(round_number, _team) if not _team.is_empty() else Play.debug_controller(round_number)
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
	if case_name == "preparazione_mare":
		play.controller.state.sea.seen = SeaEyes.MOST
	if "eroe" in case_name:
		play.controller.state.eyes = 38
		play.controller.state.hero_upgrades.merge(HERO_LEVELS, true)
	viewport.add_child(play)
	play.set_process(false)
	if case_name not in ["preparazione", "prima_preparazione", "preparazione_mare", "eroe", "faro", "anteprima"]:
		play.controller.ignite()
		play.show_phase()
	play.ticker.paused = false
	var seconds: float = {"preparazione": TIME_S, "prima_preparazione": FIRST_ROUND_S, "preparazione_mare": TIME_S, "eroe": TIME_S,
			"faro": TIME_S, "anteprima": TIME_S}.get(case_name, FIGHT_S)
	for i in roundi(seconds / FRAME_S):
		play.advance(FRAME_S)
	if case_name == "lampada_spenta":
		play.controller.give_order({kind = &"spegni"})
		for i in roundi(LAMP_OFF_S / FRAME_S):
			play.advance(FRAME_S)
	if case_name == "amo_manuale":
		play._press_ability()
		play.advance(FRAME_S)
	if case_name.begins_with("pescato"):
		_fish(play, case_name == "pescato_boss")
	if case_name in ENDINGS:
		_end_run(play, case_name)
	elif case_name.begins_with("ordine_"):
		_give_order(play)
	elif case_name in ["pausa", "ricomincia"]:
		play.pause()
		if case_name == "ricomincia":
			play._ask_restart(true)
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
	play.get_node("%Pause").visible = case_name in ["pausa", "ricomincia"]
	var image := await _capture(viewport)
	viewport.free()
	return image


## Chiude la partita così com'è e porta la scena al punto voluto.
func _end_run(play: Play, case_name: String) -> void:
	if case_name in ["uscita", "giorno", "luce_un_terzo", "luce_due_terzi"]:
		play.controller.combat.enemies.clear()
		play.controller.combat.finished = true
		play.controller.combat.won = true
	else:
		play.controller.state.hp = 0.0
	while play.arena.ending == null:
		play.advance(FRAME_S)
	var ending := play.arena.ending
	ending.sideways = case_name == "crollo_lato"
	var until := play.arena.deaths_left_s() + Play.SCENE_AT_S + minf(ENDINGS[case_name], Ending.LENGTHS[ending.kind])
	for i in roundi(until / FRAME_S):
		play.advance(FRAME_S)


## Tocca gli occhi più lontani nel buio, appena l'amo è pronto e ce ne sono.
func _fish(play: Play, boss: bool) -> void:
	var attacks := play.controller.combat.attacks
	if boss:
		play.controller.combat.spawn(&"palombaro", 2.2, 13.0)
	for i in roundi(ORDER_WAIT_S / FRAME_S):
		play.advance(FRAME_S)
		var dark := play.controller.combat.enemies.filter(func(e: Enemy) -> bool: return attacks.can_fish(e) and e.is_boss == boss)
		var veil := play.controller.combat.veil
		# Mentre la Nenia canta non si muove nessuno.
		if dark.is_empty() or not attacks.hook_ready() or veil != null and veil.is_hushed():
			continue
		dark.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.r > b.r)
		play._tap_field(play.arena.views[dark[0].uid].position)
		for step in roundi(PULLED_S / FRAME_S):
			play.advance(FRAME_S)
		return
	_fail("nessuno da pescare")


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
		"menu", "menu_aggiornamento", "conferma", "menu_notte", "menu_finita":
			screen.run = {round = 9}
			screen.night = Nights.count() + 1 if case_name == "menu_finita" else 4
			screen.discovered = BESTIARY.size()
			if case_name == "menu_aggiornamento":
				screen.update = "0.8.4"
			if case_name == "menu_notte":
				screen.night_run = {night = 4, round = 3}
		"ordine", "ordine_mappe", "ordine_mare", "ordine_mare_visto", "ordine_mare_visti", "squadra", "carte", "carte_cambiate", "fine", "fine_vinta", "fine_scorta":
			screen.state = state
			if screen is OrderScreen and not _team.is_empty():
				screen.late.assign(Db.ids(&"personaggi").filter(Db.is_late))
			if case_name == "ordine_mappe":
				screen.late = [&"pescatore"] as Array[StringName]
				screen.waiting = [&"cieco"] as Array[StringName]
				screen.maps_won = 1
			if case_name in SEA_TEAMS:
				screen.late.assign(Db.ids(&"personaggi").filter(Db.is_late))
				for i in SEA_WINS[case_name]:
					screen.sea_wins.append(SEA_TEAMS[case_name])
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
	elif case_name in SEA_TEAMS:
		for id: StringName in SEA_TEAMS[case_name]:
			screen.tiles[id].pressed.emit()
		screen.eyes.settle()
	elif case_name == "squadra":
		for id: StringName in screen.tiles:
			if id not in Nights.required(_night) and &"" in screen.places:
				screen.tiles[id].pressed.emit()
	elif case_name == "carte":
		screen.entries[state.offered[1]].tapped.emit()
	for i in 4:
		await get_tree().process_frame
	if screen is ResultScreen:
		# Le scritte compaiono dopo la scena: qui si vuole il resoconto intero.
		screen.set_process(false)
		screen.skip()
	var image := await _capture(viewport)
	viewport.free()
	return image


## `parts`: "nemesi", nome, momento, e da che parte. Il duello va avanti da solo finché non ci arriva.
func _shoot_duel(viewport: SubViewport, parts: PackedStringArray) -> Image:
	var id := StringName(parts[1])
	var what := StringName(parts[2])
	var hero: StringName = Db.nemesis(id).eroe
	var s := RunState.new_run(7)
	s.char_order.assign([hero] + Db.ids(&"personaggi").filter(func(other: StringName) -> bool: return other != hero).slice(0, 2))
	s.round = 5
	s.phase = &"combat"
	s.light_mode = &"media"
	s.duel = id
	s.hp = s.max_hp()
	var arena: Arena = ARENA.instantiate()
	viewport.add_child(arena)
	arena.set_process(false)
	arena.position = (viewport.get_visible_rect().size / 2.0).floor()
	var duel := Duel.create(s)
	arena.bind(duel)
	for i in 6000:
		_step_duel(arena, duel)
		# Le prove guardano, non perdono.
		s.hp = s.max_hp()
		if what == &"silenzio" and duel.silence_left < 1.0:
			break
		if not duel.is_open():
			continue
		if parts.size() > 3 and what not in [&"cammina", &"occhi"] or what in [&"cammina", &"occhi"] and duel.t <= Combat.TICK and parts.size() > 3:
			duel.main.angle = deg_to_rad(parts[-1].to_float())
			duel.main.prev_angle = duel.main.angle
		if what in [&"fila", &"colpisce", &"trapassato"] and id == &"lungo":
			var aside := PI if what != &"trapassato" or duel.pose_of(duel.main).pose != &"fila" else 0.0
			duel.attacks.obey({kind = &"direction", angle = duel.main.angle + aside})
		if id == &"sfuggita" and what in [&"strappa", &"secca", &"torna", &"molle"] and duel.pose_of(duel.main).pose == &"trema":
			duel.attacks.obey({kind = &"amo", uid = 0})
			if what == &"molle" and duel.pose_of(duel.main).time_s > 0.5:
				break
		if what == &"preso" and duel.pose_of(duel.main).pose == &"terra" and duel.attacks.fossa_ready():
			duel.attacks.obey({kind = &"fossa", x = 0.0, y = 0.0})
		if what == &"frusta" and duel.pose_of(duel.main).get("whip", 0.0) > 0.8:
			break
		if what == &"occhi" and duel.t >= 0.45 or what in [&"muore", &"svanita", &"guarda", &"momento", &"raggio"] and duel.t > 2.5:
			break
		var who := duel.main
		if id == &"riflessa":
			for e in duel.enemies:
				who = e if duel.pose_of(e).pose == what else who
		var pose := duel.pose_of(who)
		if what == &"terra" and parts[-1] == "tardi" and pose.pose == what and pose.time_s > 1.2:
			break
		if parts[-1] != "tardi" and pose.pose == what and pose.time_s >= DUEL_POSE_S.get("%s_%s" % [id, what], 0.3) \
				and duel.t > 2.0:
			break
	var wait := 0.0
	match what:
		&"momento":
			duel.succeed()
			wait = 0.35
		&"raggio":
			duel.attacks.obey({kind = &"direction", angle = duel.main.angle + PI * 0.6})
			wait = 0.1
			arena.react([{type = &"beam_idle", uid = 0, angle = duel.main.angle + PI * 0.6}] as Array[Dictionary])
		&"muore", &"svanita":
			duel.main.hp = 0.0
			wait = 0.8 if what == &"muore" else 0.4
		&"guarda":
			s.hp = 0.0
			wait = 1.8
	if what in [&"momento", &"muore", &"svanita", &"guarda"]:
		_step_duel(arena, duel)
	for i in roundi(wait / FRAME_S):
		arena.advance(FRAME_S)
	var image := await _capture(viewport)
	viewport.free()
	return image


func _step_duel(arena: Arena, duel: Duel) -> void:
	duel.step()
	var events := duel.events.duplicate()
	duel.events.clear()
	arena.react(events)
	arena.sync(1.0)
	arena.advance(Combat.TICK)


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


func _shoot_move(viewport: SubViewport, parts: PackedStringArray) -> Image:
	var screen: BestiaryScreen = SCREENS.bestiario.instantiate()
	var id := StringName(parts[1])
	screen.bestiary[id] = {seen = 9, kills = parts[2].to_int(), read = Bestiary.STUDIED}
	viewport.add_child(screen)
	screen.tiles[id].tapped.emit()
	var scene: BossScene = screen.get_node("%Move")
	scene.set_process(false)
	for i in 2:
		await get_tree().process_frame
	for i in roundi(parts[3].to_float() / FRAME_S):
		scene.advance(FRAME_S)
	return await _shoot_settled(viewport)


func _shoot_wreck(viewport: SubViewport, parts: PackedStringArray) -> Image:
	var play: Play = PLAY.instantiate()
	play.controller = _controller(10)
	play.controller.state.boss_order[1] = Wreck.SHIP
	play.controller.set_light(&"larga")
	viewport.add_child(play)
	play.set_process(false)
	play.controller.ignite()
	play.show_phase()
	play.ticker.paused = false
	var c := play.controller.combat
	c.attackers_enabled = false
	c.state.hp = 1e6
	while c.wreck.ship == null:
		play.advance(FRAME_S)
	var ship := c.wreck.ship
	if parts.size() > 2:
		c.damage(ship, ship.max_hp, c.state.active())
		var lit := parts[2].to_int() if parts[1] == "largo" else int(ship.data.affonda.oblo)
		while ship.portholes < lit:
			play.advance(FRAME_S)
	while not ship.is_sunk and ship.r > parts[-1].to_float():
		play.advance(FRAME_S)
	# Il campo sa quanto posto ha solo quando la disposizione è a posto.
	for i in 3:
		await get_tree().process_frame
	for i in roundi(TIME_S / FRAME_S):
		play.advance(FRAME_S)
	return await _shoot_settled(viewport)


func _shoot_singer(viewport: SubViewport, parts: PackedStringArray) -> Image:
	var play: Play = PLAY.instantiate()
	play.controller = _controller(10)
	play.controller.state.boss_order[1] = Veil.SINGER
	play.controller.set_light(&"larga")
	viewport.add_child(play)
	play.set_process(false)
	play.controller.ignite()
	play.show_phase()
	play.ticker.paused = false
	var c := play.controller.combat
	c.attackers_enabled = false
	c.state.hp = 1e6
	while c.veil == null:
		play.advance(FRAME_S)
	var her := c.veil.singer
	while c.enemies.size() < 9:
		play.advance(FRAME_S)
	her.angle = deg_to_rad(parts[3].to_float() if parts.size() > 3 else -40.0)
	her.r = 5.5
	her.songs = 1
	for i in parts[2].to_int():
		c.veil.fallen.append([&"naufrago", &"levriero", &"grappolo", &"polena", &"granchio", &"falena"][i % 6])
	c.veil.sing_in(0.0 if parts[1] != "cammina" else 9.0)
	# Quanti passi, prima della fine: a metà canto, o appena si sono alzati.
	for i in roundi({"cammina": 0.4, "canta": 1.5, "rialza": 3.3, "cade": 4.0}[parts[1]] / FRAME_S):
		play.advance(FRAME_S)
	for i in 3:
		await get_tree().process_frame
	if parts[1] == "cade":
		c.damage(her, her.hp, c.state.active())
		for i in roundi(0.6 / FRAME_S):
			play.advance(FRAME_S)
	return await _shoot_settled(viewport)


func _shoot_credits(viewport: SubViewport, parts: PackedStringArray) -> Image:
	var credits: CreditsScreen = CREDITS.instantiate()
	viewport.add_child(credits)
	credits.set_process(false)
	for i in 2:
		await get_tree().process_frame
	for i in ceili(parts[1].to_float() / CreditsScreen.MAX_DELTA_S):
		credits.advance(CreditsScreen.MAX_DELTA_S)
	return await _shoot_settled(viewport)


func _shoot_campaign(viewport: SubViewport, parts: PackedStringArray) -> Image:
	var case: Dictionary = CAMPAIGNS.get(parts[1], {})
	if case.is_empty():
		var night := parts[1].to_int()
		case = {won = night - 1}
		if parts.size() > 2:
			case.merge({run = night, lost = night})
	var screen: CampaignScreen = CAMPAIGN.instantiate()
	screen.profile = {campagna = Campaign.read({})}
	for night in range(1, mini(case.won, Nights.count()) + 1):
		screen.profile.campagna.vinte[Campaign.NORMAL][night] = night in case.get("aided", [])
	for night: int in case.get("expert", []):
		screen.profile.campagna.vinte[Campaign.EXPERT][night] = false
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


## Il mare è dove lo mette coast.png, solo dei suoi due colori con ogni luce, e mai sopra la terra; a luce spenta
## ogni quadretto di terra ha il colore di ciò di cui è fatto.
func _check_sea(viewport: SubViewport, arena: Arena) -> void:
	arena.tower.visible = false
	var map := _coast_map()
	var ratio := _ratio(viewport)
	var sea: Array[int] = [Sea.DEEP.to_rgba32(), Sea.WAVE.to_rgba32()]
	# Materiale → i suoi colori al buio.
	var night: Array[Array] = []
	for colour in Coast.NIGHT:
		night.append([colour.to_rgba32()])
	# La nebbia sulla terra nuda sono granelli in più.
	night[Coast.Kind.LAND] += night[Coast.Kind.SPECK]
	for light in SEA_LIGHTS:
		arena.set_light(light)
		var image := await _capture(viewport)
		var waves := 0
		var total := 0
		var others := 0
		var tinted := 0
		var covered := 0
		for y in image.get_height():
			for x in image.get_width():
				var way := Vector2(x + 0.5, y + 0.5) / ratio - arena.position
				var away := way.length() / Arena.PX_PER_M
				var colour := image.get_pixel(x, y).to_rgba32()
				var kind := _kind(map, way)
				if not Coast.is_sea(kind):
					if colour not in night[kind]:
						tinted += int(light == 0.0 and away > DARK_LAND_M)
						covered += int(colour in sea)
					continue
				others += int(colour not in sea)
				if away > OPEN_SEA_M:
					total += 1
					waves += int(colour == sea[1])
		var share := float(waves) / total
		print("MARE luce %.1f: onde %.1f%% del mare aperto, pixel di mare di altri colori %d, di terra al buio %d, di terra coperti dal mare %d" % [
				light, share * 100.0, others, tinted, covered])
		if share < WAVES_SHARE.x or share > WAVES_SHARE.y or others > 0:
			_fail("il mare non si vede come deve")
		if tinted > 0:
			_fail("la terra al buio non ha i suoi colori")
		if covered > 0:
			_fail("il mare copre la terra")


## La linea più larga passa sull'erba da un lato e sulla roccia dall'altro: dev'essere forte quasi uguale, senza
## spezzarsi, e più debole di quella attorno alla fascia di chi combatte.
func _check_lines(viewport: SubViewport, arena: Arena) -> void:
	for light in LINE_LIGHTS:
		arena.set_bands(light, LINE_HOME)
		var at: Vector3 = arena.fog.material.get_shader_parameter("lines_px")
		var image := await _capture(viewport)
		# Più vicine del faro non accendono nessun quadretto.
		arena.fog.material.set_shader_parameter("lines_px", -Vector3.ONE * Coast.CELLS)
		var without := await _capture(viewport)
		var north := _line_light(viewport, arena, [image, without], at.z, -1.0)
		var south := _line_light(viewport, arena, [image, without], at.z, 1.0)
		var home := _line_light(viewport, arena, [image, without], at.y, 1.0)
		print("LINEE luce %.1f: la più larga aggiunge %.3f a nord e %.3f a sud, dove il decimo più debole stacca di %.3f; quella di chi combatte aggiunge %.3f" % [
				light, north.added, south.added, south.weakest, home.added])
		if maxf(north.added, south.added) > minf(north.added, south.added) * LINE_UNEVEN:
			_fail("la linea più larga è più forte da un lato")
		if maxf(north.added, south.added) > home.added * LINE_BELOW_HOME:
			_fail("la linea più larga sembra quella di chi combatte")
		if south.weakest < LINE_WEAKEST:
			_fail("la linea più larga si spezza")


## La linea a `line_px` dal faro, sopra o sotto secondo `side`, nella stessa immagine con e senza linee: quanta luce
## aggiunge in media, e di quanto il suo decimo più debole stacca dalla terra accanto.
func _line_light(viewport: SubViewport, arena: Arena, images: Array[Image], line_px: float, side: float) -> Dictionary:
	const ASIDE_PX: Array[float] = [-6.0, -4.0, 4.0, 6.0]
	var map := _coast_map()
	var ratio := _ratio(viewport)
	var added := 0.0
	var contrasts := PackedFloat32Array()
	for y in Coast.CELLS:
		for x in Coast.CELLS:
			var way := Coast.place(Vector2i(x, y))
			# Gli stessi quadretti che accende bands() in fog.gdshader.
			if way.y * side < 0.0 or absf(way.length() + 0.5 - line_px) > Coast.CELL_PX / 2.0:
				continue
			var here := _luminance(images[0], (arena.position + way) * ratio)
			added += here - _luminance(images[1], (arena.position + way) * ratio)
			var around := 0.0
			var count := 0
			for px in ASIDE_PX:
				var aside := way + way.normalized() * px
				if not Coast.is_sea(_kind(map, aside)):
					around += _luminance(images[0], (arena.position + aside) * ratio)
					count += 1
			contrasts.append(here - around / count)
	contrasts.sort()
	return {added = added / contrasts.size(), weakest = contrasts[contrasts.size() / 10]}


func _luminance(image: Image, at: Vector2) -> float:
	return image.get_pixelv(Vector2i(at)).get_luminance()


func _coast_map() -> Image:
	return (load("res://view/coast.png") as Texture2D).get_image()


## Di che cosa è fatto il quadretto a `way` pixel dal faro.
func _kind(map: Image, way: Vector2) -> int:
	var cell := Vector2i(((way + Vector2.ONE * Coast.NUDGE_PX) / Coast.CELL_PX).floor()) + Vector2i.ONE * (Coast.CELLS / 2)
	return map.get_pixelv(cell).r8 if Rect2i(Vector2i.ZERO, map.get_size()).has_point(cell) else Coast.Kind.SEA


## Un punto per quadretto, a luce spenta: chi cambia due volte in poco tempo lampeggia. Qualcuno però deve
## cambiare, sia in mare sia sulla terra.
func _check_calm(viewport: SubViewport, arena: Arena) -> void:
	arena.set_light(0.0)
	var map := _coast_map()
	var ratio := _ratio(viewport)
	var points: Array[Vector2i] = []
	var at_sea: Array[bool] = []
	var area := viewport.get_visible_rect()
	var half := Vector2i((arena.position / Coast.CELL_PX).ceil())
	for y in range(-half.y, half.y):
		for x in range(-half.x, half.x):
			var way := (Vector2(x, y) + Vector2.ONE * 0.5) * Coast.CELL_PX
			if way.length() > DARK_LAND_M * Arena.PX_PER_M and area.has_point(arena.position + way):
				points.append(Vector2i((arena.position + way) * ratio))
				at_sea.append(Coast.is_sea(_kind(map, way)))
	var last := PackedInt32Array()
	var changed_at := PackedFloat32Array()
	last.resize(points.size())
	changed_at.resize(points.size())
	changed_at.fill(-INF)
	# Per la terra e per il mare.
	var changes: Array[int] = [0, 0]
	var blinks: Array[int] = [0, 0]
	for step in roundi(SEA_WATCH_S / SEA_STEP_S):
		arena.advance(SEA_STEP_S)
		var image := await _capture(viewport)
		var now := step * SEA_STEP_S
		for i in points.size():
			var colour := int(image.get_pixelv(points[i]).to_rgba32())
			if step > 0 and colour != last[i]:
				changes[int(at_sea[i])] += 1
				blinks[int(at_sea[i])] += int(now - changed_at[i] < SEA_STILL_S)
				changed_at[i] = now
			last[i] = colour
	for i in 2:
		print("%s in %.0f s: %d cambi su %d quadretti, %d cambiati due volte in meno di %.1f s" % [
				["TERRA", "MARE"][i], SEA_WATCH_S, changes[i], at_sea.count(i == 1), blinks[i], SEA_STILL_S])
	if 0 in changes or blinks != [0, 0]:
		_fail("il mare o la terra al buio sono fermi o lampeggiano")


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
func _measure_edge(image: Image, center: Vector2, ratio: Vector2, middle: float) -> float:
	const MARGIN_PX := 8.0
	const STEP_PX := 0.25
	var half := (_warmth(image, center, ratio, middle - MARGIN_PX)
			+ _warmth(image, center, ratio, middle + MARGIN_PX)) / 2.0
	var radius := middle - MARGIN_PX
	while radius < middle + MARGIN_PX and _warmth(image, center, ratio, radius) > half:
		radius += STEP_PX
	return radius


func _warmth(image: Image, center: Vector2, ratio: Vector2, radius: float) -> float:
	const SAMPLES := 720
	var total := 0.0
	for i in SAMPLES:
		var angle := deg_to_rad(lerpf(EDGE_SIDES.x, EDGE_SIDES.y, float(i) / SAMPLES))
		var pixel := image.get_pixelv(Vector2i((center + Vector2.from_angle(angle) * radius) * ratio))
		total += pixel.r - pixel.b
	return total / SAMPLES


## Quanti pixel dell'immagine fa un'unità della base. Tra larghezza e altezza cambia di pochissimo: la base è a unità
## intere.
func _ratio(viewport: SubViewport) -> Vector2:
	return Vector2(viewport.size) / viewport.get_visible_rect().size


func _fail(message: String) -> void:
	printerr("ERRORE: ", message)
	_failed = true
