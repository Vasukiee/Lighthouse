class_name Play
extends Control
## La schermata di gioco: preparazione, con la scelta dell'artefatto quando il mare ne porta, e combattimento.
## Collega comandi, regole e grafica.
## Chi la usa imposta `controller`, con la partita in fase prep o combat, prima di aggiungerla.
## Avviata da sola crea una partita di prova, che non si salva:
## godot --path game res://ui/play.tscn -- --round=15

signal menu_requested
signal settings_requested
## Dalla pausa se ne vuole subito un'altra uguale, con altre ondate.
signal restart_requested
## Un eroe mette, o toglie, il suo aspetto nuovo: chi tiene il profilo lo segna e poi chiama refresh_looks().
signal look_requested(hero: StringName, on: bool)
## Il momento di fine round è passato e la partita aspetta un'altra schermata: card, won o lost, o prep se prima ci sono le
## navi da scegliere.
signal left(phase: StringName)
## Finita una rivincita o una Veglia, se ne vuole subito un'altra.
signal again_requested

## Argomento di avvio delle copie di prova, vedi Main.TEST_DIR.
const FORCED := "--nemesi="
const FORCED_BOSS := "--boss="

## Sul computer la colonna di testi e pulsanti non è più larga di così.
const WIDEST_PX := 480.0
enum Moment { PREP, START, FIGHT, END }

## Quanto dura la lettura di "Round 7" prima che il tempo parta, e quella dell'esito.
const START_S := 1.3
## Quanto resta scritto che arriva chi era sulla nave, da quando parte.
const AMBUSH_S := 1.6
## Quanto si legge almeno che la lampada si è spenta.
const DARK_S := 2.0
const END_S := 2.2
const TIDE_S := 2.0
## Quanto si legge che l'artefatto è scattato da solo.
const ALONE_S := 2.0
## Quanto ci mette la luce ad accendersi o a spegnersi.
const LAMP_S := 0.8
## In quanto il faro scivola al suo posto quando compare o sparisce la scelta tra due ondate, e di quanto alla volta.
const SLIDE_S := 0.35
const SLIDE_STEP_PX := 2.0
## La scritta sfuma negli ultimi istanti.
const BANNER_FADE_S := 0.3
## Cambiato pannello o chiusa una scheda, per un attimo non si tocca nulla: sotto il dito c'è un altro pulsante.
const GUARD_S := 0.35
## Un dito non è preciso: un tocco vale per il nemico colpibile più vicino, se è entro queste unità.
const FINGER_PX := 32.0
## Così vicino al centro del faro un tocco non indica una direzione.
const TOWER_PX := 10.0
## Aperta una Fossa con un tocco, per questi secondi veri un altro è lo stesso tocco dato due volte: non vale.
const DOUBLE_TAP_S := 0.5
## Un duello: in quanto tacciono mare e musica, quanto si legge il nome, e quanto si guarda la fine prima
## di dire com'è andata. Mentre dura non si va oltre questa velocità.
const HUSH_S := 0.6
const NAME_S := 2.0
const DUEL_END_S := 1.5
const DUEL_SPEED_MAX := 2
## Chi va toccato di preferenza e le figure della Riflessa sono alti, e la distanza si conta dal mezzo: vale anche un dito
## più lontano. Non il Lungo: un tocco sul faro, o appena accanto a lui, deve puntare lì e non su di lui.
const NEMESIS_PX := 48.0
## Finita la partita: quanto resta tutto fermo, quanto ci mette a sparire il pannello in basso, e quando comincia la
## scena. Prima, se è appena morto un boss, lo si guarda morire.
const STILL_S := 0.45
const PANEL_S := 0.3
const SCENE_AT_S := 0.85
## Un tocco salta la scena solo dopo un attimo: chi stava dando ordini tocca ancora.
const SKIP_AFTER_S := 0.35
## Le fusa del gatto, vedi TowerCat.
const PURRING := &"uovo_fusa"
## Finita la scena sparisce anche la barra in alto, e poi si lascia la schermata.
const HUD_S := 0.25

var controller: RunController
var ticker := Ticker.new()
## Chi suona: lo imposta chi usa la schermata, prima di aggiungerla. Senza, si gioca in silenzio.
var sfx: Sfx
## La musica: come `sfx`. La schermata la usa solo per i duelli.
var music: Music

var _moment := Moment.PREP
## Tempo passato dall'inizio del momento.
var _moment_t := 0.0
## Il combattimento mostrato: resta anche dopo che RunController l'ha chiuso.
var _combat: Combat
var _banner_left := 0.0
## Com'è finito il round: titolo e dettaglio, vuoti se non c'è altro da dire. Un boss prima lo si guarda morire:
## `_verdict_at` è quando si dice, dall'inizio del momento.
var _verdict := PackedStringArray()
var _verdict_at := 0.0
## La scena con cui finisce la partita, null finché si gioca. Dopo quanto comincia, dall'inizio del momento, e da
## quanto è finita.
var _ending: Ending
var _ending_at := 0.0
var _over_s := 0.0
var _guard_left := 0.0
## Chiesto se ricominciare, per quanto un tocco non conta ancora come un sì: può essere lo stesso dato due volte.
var _asked_left := 0.0
## Vero se si vede già che la Fossa appena chiesta non si aprirà: il passo dopo lo conferma e basta.
var _refusal_shown := false
## Vero da quando il giocatore chiede la Fossa a quando il passo dopo risponde.
var _fossa_asked := false
var _double_tap_left := 0.0
## La velocità di prima del duello, 0 se non c'è un duello.
var _speed_before := 0
## Il tempo di chi balla quando non c'è musica.
var _dance_s := 0.0
## La luce sul Banco che balla.
var _mirror: MirrorLight
## Il coro dei Naufraghi.
var _shanty := Shanty.new()
## La musica della Nenia.
var _carousel := Carousel.new()
## Il suggerimento che il duello dà in questo passo, e per quanti secondi veri si legge ancora l'ultimo comparso.
var _hint := &""
var _hint_left := 0.0
## Quanto manca perché il faro sia al suo posto, e da dove è partito: vedi _show_choices().
var _slide_left := 0.0
var _slide_from := Vector2.ZERO
## Quanto è più alta la parte in basso per le scelte della mappa.
var _choices_height := 0.0
## Vero da quando il faro ha un posto: prima non c'è da dove scivolare.
var _is_placed := false
var _sea_ships := SeaShips.new()
var _sea_eyes := SeaEyes.new(true)
var _cat := TowerCat.new()
## La carta o l'artefatto di cui si legge l'effetto, &"" se nessuno.
var _info := &""

## Vero se nessuna Veglia è ancora stata completata: la prima dà la luce, e lo si dice.
var is_first_vigil := false
## Vero se la larva è già stata scoperta, vedi PauseVisitor.
var knows_larva := false

@onready var arena: Arena = $Arena
@onready var notice: Notice = %Notice
@onready var _hud: Hud = %Hud
@onready var _crew: Crew = %Crew
@onready var _panel: ControlPanel = %Panel
@onready var _sheet: CharacterSheet = %Sheet
@onready var _offer: ArtifactOffer = %Offer
@onready var _bottom: Control = %Bottom


func _ready() -> void:
	if controller == null:
		_start_debug_run()
	# Il tempo dell'arena lo dà advance(): in pausa si ferma anche la nebbia.
	arena.set_process(false)
	var night := controller.state.night
	var rules := rule_lines(night)
	%PauseNight.visible = night != 0
	%PauseNight.text = _place_name(night)
	%PauseRules.visible = not rules.is_empty()
	%PauseRules.text = "\n".join(rules)
	%Resume.text = Db.text("gioco.riprendi")
	%Restart.text = Db.text("gioco.ricomincia")
	%RestartYes.text = Db.text("gioco.ricomincia")
	%RestartNo.text = Db.text("gioco.ricomincia.no")
	_ask_restart(false)
	%Settings.text = Db.text("gioco.impostazioni")
	%Menu.text = Db.text("gioco.menu")
	%PauseButton.pressed.connect(pause)
	%Again.text = Db.text("veglia.ancora")
	%Again.pressed.connect(again_requested.emit)
	%ToBestiary.text = Db.text("bestiario.titolo")
	%ToBestiary.pressed.connect(_leave_round)
	if controller.state.is_vigil():
		# Senza niente da comprare il pannello è basso, e il campo più grande.
		_bottom.custom_minimum_size.y = 0.0
	if OilLamp.is_on(controller.state):
		# Le luci con il prezzo sono più alte. Lo spazio c'è sempre, così il faro non si sposta da una pagina all'altra.
		_bottom.custom_minimum_size.y += ControlPanel.PAID_LIGHT_PX - ControlPanel.LIGHT_PX
	for speed in Ticker.SPEEDS:
		var button: Button = get_node("%%Speed%d" % speed)
		button.text = Db.text("gioco.velocita") % speed
		button.button_pressed = ticker.speed == speed
		button.pressed.connect(func() -> void: ticker.speed = speed)
	%PauseVisitor.box = %PauseTitle
	%Resume.pressed.connect(_resume)
	%Restart.pressed.connect(_ask_restart.bind(true))
	%RestartNo.pressed.connect(_ask_restart.bind(false))
	%RestartYes.pressed.connect(func() -> void:
		if _asked_left <= 0.0:
			restart_requested.emit())
	%Settings.pressed.connect(settings_requested.emit)
	%Menu.pressed.connect(menu_requested.emit)
	_panel.light_chosen.connect(_choose_light)
	_panel.light_previewed.connect(arena.show_band_names.unbind(1))
	_panel.buy_requested.connect(_buy)
	_panel.ignite_requested.connect(_ignite)
	_panel.card_opened.connect(_show_card)
	_panel.fossa_requested.connect(_press_ability)
	_panel.auto_requested.connect(_give_order.bind({kind = &"auto"}))
	_panel.artifact_pressed.connect(_tap_artifact)
	%Waves.chosen.connect(_choose_wave)
	arena.add_child(_sea_ships)
	# Come il mare, in pausa si fermano.
	_sea_eyes.set_process(false)
	add_child(_sea_eyes)
	move_child(_sea_eyes, arena.get_index() + 1)
	arena.upgrades.get_node("Barrels").add_child(_cat)
	_cat.purred.connect(_play_sound.bind(PURRING))
	_cat.hushed.connect(func() -> void:
		if sfx != null:
			sfx.stop(PURRING))
	_offer.chosen.connect(_choose_artifact)
	%Space.gui_input.connect(_on_field_input)
	%Sides.gui_input.connect(_on_side_input)
	%Skip.gui_input.connect(_on_skip_input)
	_crew.opened.connect(_open_sheet)
	_sheet.closed.connect(_guard)
	_sheet.look_requested.connect(look_requested.emit)
	controller.changed.connect(_refresh)
	controller.achieved.connect(func(id: StringName) -> void: notice.waiting.append(id))
	%Space.item_rect_changed.connect(_place_arena)
	get_viewport().size_changed.connect(_update_safe_margins)
	_update_safe_margins()
	show_phase()


func _process(delta: float) -> void:
	advance(delta)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			if is_node_ready():
				pause()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if is_node_ready():
				_go_back()
		NOTIFICATION_WM_CLOSE_REQUEST:
			# Chiusa la finestra non si torna: gli ordini dati dall'ultimo salvataggio andrebbero persi.
			if is_node_ready() and controller.state != null:
				controller.save_fight()


## Mostra la fase in cui è la partita, prep o combat. Va chiamato dopo averla cambiata da fuori.
func show_phase() -> void:
	var fighting := controller.state.phase == &"combat"
	_moment = Moment.START if fighting else Moment.PREP
	_moment_t = 0.0
	_fossa_asked = false
	_refresh()
	_guard()
	_panel.show_fight(fighting)
	_panel.show_artifact(controller.combat, not fighting)
	_offer.visible = _is_choosing()
	_show_choices()
	%Rows.visible = not _offer.visible
	if _offer.visible:
		_offer.show_state(controller.state)
	var top_slot: Control = _hud.get_node("%Slot")
	top_slot.visible = not fighting
	%Controls.reparent(_panel.get_node("%Slot") if fighting else top_slot, false)
	var duel := controller.combat as Duel if fighting else null
	if duel == null:
		_leave_duel()
	if fighting:
		_combat = controller.combat
		arena.bind(_combat)
		# Un combattimento ripreso ha già i suoi nemici in campo.
		arena.sync(1.0)
		arena.set_light(0.0)
		_panel.refuse_fossa(&"")
		_panel.show_orders(_combat, false)
		if duel != null:
			# Ripreso da un salvataggio: niente campana, e niente che dica che cosa sta per succedere.
			_enter_duel(0.0)
			return
		_play_sound(&"campana")
		var title := Db.text("gioco.inizio") % controller.state.round
		if _is_ambush():
			_say(title, Db.text("mappe.navi.agguato.arrivo"), START_S + AMBUSH_S)
		else:
			_say(title, "", START_S)
	else:
		var s := controller.state
		_show_preview()
		arena.set_bands(s.light, Abilities.home_bands(s, s.active()))


func _show_preview() -> void:
	arena.show_preview(RoundGen.preview(controller.state), Maps.has_two_waves(controller.state))
	_place_sea_eyes()


## La scelta tra due ondate e la riga delle navi ci sono solo in preparazione, dopo la scelta dell'artefatto. Tolgono spazio al
## campo: quando compaiono o spariscono il faro scivola al suo posto nuovo, invece di saltarci.
func _show_choices() -> void:
	var s := controller.state
	var is_open := _moment == Moment.PREP and not _offer.visible
	%Waves.visible = is_open and Maps.has_two_waves(s)
	%Ships.visible = is_open and ShipRow.is_needed(s)
	_show_sea()
	_sea_ships.visible = _moment == Moment.PREP
	_sea_ships.show_state(s)
	# Un'altezza decisa qui: se dipendesse dalla pagina aperta, il faro si sposterebbe a ogni linguetta.
	var height := 0.0
	for row: Container in [%Waves, %Ships]:
		if row.visible:
			row.show_state(s)
			height += row.get_combined_minimum_size().y + %Rows.get_theme_constant("separation")
	if height != _choices_height:
		_bottom.custom_minimum_size.y += height - _choices_height
		_choices_height = height
		if _is_placed:
			_slide_left = SLIDE_S
			_slide_from = arena.global_position


## Che cosa pensa il mare della squadra, in preparazione. Sta sull'acqua, sopra i comandi: lì non toglie spazio al faro, che così
## resta fermo. Si fa da parte se lì si apre la descrizione di una carta o dell'artefatto.
func _show_sea() -> void:
	var s := controller.state
	%Sea.text = SeaMood.line(s.char_order, s.sea.seen) if s.kind() == RunState.Kind.FREE else ""
	%Sea.visible = _moment == Moment.PREP and not _offer.visible and not %CardInfo.visible and %Sea.text != ""
	_sea_eyes.level = s.sea.seen if _moment == Moment.PREP else 0


## Vero se chi era su una nave arriva appena si accende. Nel round del Relitto no: lì li manda lui.
func _is_ambush() -> bool:
	return _combat.wreck == null and not _combat is Duel and Ships.ambush(controller.state) > 0.0


func _choose_wave(heavy: bool) -> void:
	# Un secondo dito può avere ancora sotto il pulsante a combattimento cominciato.
	if _moment == Moment.PREP and controller.choose_wave(heavy):
		%Waves.show_state(controller.state)
		_show_preview()


## Fa scorrere il tempo. Lo chiama _process(): si può anche dare a mano.
func advance(delta: float) -> void:
	# Anche in pausa: conta il tempo del dito, non quello del gioco.
	_double_tap_left -= delta
	_asked_left -= delta
	# La scheda ferma il gioco per conto suo: chiuderla non toglie una pausa.
	if ticker.paused or _sheet.visible:
		return
	_moment_t += delta
	if _slide_left > 0.0:
		_slide_left = maxf(0.0, _slide_left - delta)
		_place_arena()
	match _moment:
		Moment.START:
			arena.set_light(_combat.light * ease(minf(1.0, _moment_t / LAMP_S), 0.4))
			if _moment_t >= START_S:
				_moment = Moment.FIGHT
				if _is_ambush():
					_play_sound(&"nave_agguato")
		Moment.FIGHT:
			_fight(delta)
		Moment.END when _ending == null and controller.state.is_vigil():
			if _moment_t >= _verdict_at:
				_go_on_after_duel()
		Moment.END when _ending == null:
			if _moment_t >= _verdict_at:
				_say_verdict()
			if _moment_t >= _verdict_at + END_S:
				if controller.state.phase == &"won":
					# Dopo un duello la fine della partita aspetta che si legga com'è andato.
					_moment_t = 0.0
					_play_sound(&"vittoria")
					_begin_ending()
				else:
					_leave_round()
	arena.advance(delta)
	_sea_eyes.gentle = arena.gentle
	_sea_eyes.advance(delta)
	_follow_dance(delta)
	if _moment != Moment.END:
		_cat.follow(controller.state, controller.combat)
	_cat.advance(delta)
	if _ending != null and _moment == Moment.END and not %After.visible:
		_advance_ending(delta)
	_hud.advance(delta)
	_panel.advance(delta)
	notice.advance(delta)
	_hint_left = maxf(0.0, _hint_left - delta)
	%DuelHint.visible = _hint_left > 0.0
	%DuelHint.modulate.a = minf(1.0, _hint_left / BANNER_FADE_S)
	_banner_left = maxf(0.0, _banner_left - delta)
	%BannerBox.modulate.a = minf(1.0, _banner_left / BANNER_FADE_S)
	if _banner_left == 0.0:
		_say("", "", 0.0)
	_guard_left -= delta
	%Guard.visible = _guard_left > 0.0


func _exit_tree() -> void:
	if _mirror != null:
		_mirror.clear()


## Il boss che balla e il coro dei Naufraghi, e i loro brani. Insieme non capitano; se capitasse, si sente quello del boss.
func _follow_dance(delta: float) -> void:
	_dance_s += delta
	if music != null:
		music.hushed = _combat != null and _combat.veil != null and _combat.veil.is_hushed()
	if _combat == null:
		if _mirror != null:
			_mirror.clear()
		if music != null:
			music.set_guest(&"")
		return
	var song_s := music.guest_s() if music != null else _dance_s
	var song := BossDance.follow(_combat, arena.views, song_s)
	if _mirror == null:
		_mirror = MirrorLight.new(arena)
	_mirror.advance(delta, _combat, arena.views, BossDance.turns(song, song_s), arena.gentle)
	var shanty := _shanty.follow(delta, _combat, arena.views, song_s) if song == &"" else &""
	if music == null:
		return
	var songs := _carousel.songs()
	var carousel := _carousel.follow(delta, _combat)
	if carousel != &"":
		music.set_guest(carousel, _carousel.parts())
		music.pitch_guest(_carousel.pitch())
		# Ha finito di cantare: la giostra riparte dal tema.
		if carousel == Carousel.SONG and _carousel.songs() > songs:
			music.seek_guest(0.0)
	elif shanty != &"":
		music.set_guest(shanty, _shanty.levels())
	else:
		music.set_guest(song)
	if song == BossDance.AT_SEA:
		var away_s := _combat.wreck.away_s() + ticker.ahead_s()
		var file_s := music.guest_file_s()
		var bar_s: float = _combat.wreck.ship.data.affonda.oblo_s
		var wanted_s := BossDance.in_step(file_s, away_s, bar_s, ticker.speed)
		if wanted_s != file_s:
			music.seek_guest(wanted_s)


## Ferma tutto, salva e apre il menu di pausa. Chiamarla più volte è come chiamarla una.
func pause() -> void:
	if not ticker.paused:
		controller.save_fight()
		# Solo la prima volta: con le Impostazioni sopra il mare si deve sentire.
		if sfx != null:
			sfx.paused = true
		%PauseVisitor.top = %Safe.get_child(0).global_position.y
		%PauseVisitor.start(knows_larva and not _is_dueling())
	ticker.paused = true
	_ask_restart(false)
	# Finita la partita prima si legge com'è andata.
	%Restart.visible = controller.state.phase not in [&"won", &"lost"]
	_show_pause_hints()
	_show_challenges()
	%Pause.visible = true


## Ricominciare butta via la partita: al posto dei pulsanti della pausa si chiede se è quello che si vuole.
func _ask_restart(asking: bool) -> void:
	_asked_left = GUARD_S
	%PauseTitle.text = Db.text("gioco.ricomincia.titolo" if asking else "gioco.pausa")
	%PauseNote.text = Db.text("gioco.ricomincia.nota" if asking else "gioco.pausa.nota")
	for button: Control in [%Resume, %Others, %Menu]:
		button.visible = not asking
	for button: Control in [%RestartYes, %RestartNo]:
		button.visible = asking


## Tiene il contenuto lontano da fotocamera e angoli: sinistra, alto, destra, basso.
func apply_safe_margins(margins: Vector4) -> void:
	set_margins(%Safe, margins)
	set_margins(_sheet.get_node("%Safe"), margins)


static func set_margins(box: MarginContainer, margins: Vector4) -> void:
	for i in 4:
		box.add_theme_constant_override("margin_" + ["left", "top", "right", "bottom"][i], ceili(margins[i]))


## Quanto l'area sicura è più piccola dello schermo, in unità della tela: sinistra, alto, destra, basso.
static func safe_margins(safe: Rect2i, screen: Vector2i, canvas: Vector2) -> Vector4:
	if not safe.has_area() or screen.x <= 0 or screen.y <= 0:
		return Vector4.ZERO
	var scaling := canvas / Vector2(screen)
	var start := Vector2(safe.position) * scaling
	var end := Vector2(screen - safe.end) * scaling
	return Vector4(start.x, start.y, end.x, end.y).max(Vector4.ZERO)


## I margini di questo telefono. Sul computer l'area sicura riguarda lo schermo, non la finestra: lì, se è larga, testi e
## pulsanti stanno in una colonna al centro.
static func device_margins(item: CanvasItem) -> Vector4:
	if not OS.has_feature("mobile"):
		var side := maxf(0.0, floorf((item.get_viewport_rect().size.x - WIDEST_PX) / 2.0))
		return Vector4(side, 0.0, side, 0.0)
	return safe_margins(DisplayServer.get_display_safe_area(), item.get_window().size, item.get_viewport_rect().size)


## Dove si sta giocando, come si legge in pausa.
static func _place_name(night: int) -> String:
	if Maps.is_map(night):
		return Db.text("mappe.%s.nome" % Maps.id_of(night))
	return Db.text("campagna.notte.esperto" if Expert.is_on(night) else "campagna.notte") % Expert.base(night)


## Le regole speciali di una notte, una per riga, come si leggono prima e durante. Che manchino gli artefatti non
## si dice: a chi comincia parlerebbe di una cosa mai vista.
static func rule_lines(night: int) -> PackedStringArray:
	var lines := PackedStringArray()
	if Maps.is_map(night):
		for i in Nights.rule_ids(night).size():
			lines.append(Db.text("mappe.%s.regola.%d" % [Maps.id_of(night), i + 1]))
		return lines
	if Expert.is_on(night):
		for rule: String in ["colpi", "luce", "boss", "squadre"]:
			# Con una luce sola non c'è niente da alternare, e con una squadra sola niente da scegliere.
			if not (rule == "luce" and Nights.light_modes(night).size() < 2 \
					or rule == "squadre" and Nights.teams(night).size() < 2):
				lines.append(Db.text("campagna.esperto.%s" % rule))
	var together := Nights.together(night).size()
	if together > 0:
		lines.append(Db.text("campagna.regola") % [
				Db.text("campagna.insieme.%d.nome" % (together + 1)), Db.text("campagna.insieme.effetto")])
	for id in Nights.rule_ids(night):
		if id != &"niente_artefatti":
			lines.append(Db.text("campagna.regola") % [Db.text("campagna.regola.%s.nome" % id), _rule_effect(night, id)])
	return lines


static func _rule_effect(night: int, id: StringName) -> String:
	var effect := Db.text("campagna.regola.%s.effetto" % id)
	var value: Variant = Nights.rule(night, id)
	match id:
		&"branco":
			return effect % listed(value.map(func(kind: StringName) -> String:
				return Db.text(Db.creature_path(kind) + ".plurale")))
		&"luce_fissa":
			return effect % listed(value.map(func(mode: StringName) -> String: return Db.text("luce.%s" % mode)), "o")
		&"turni_decisi":
			return effect % listed(value.map(func(hero: StringName) -> String: return Db.text("personaggi.%s.breve" % hero)))
		&"dispensa", &"niente_mura":
			return effect % Db.number(value)
		&"faro_ferito":
			return effect % Db.number(value * 100.0)
	return effect


## Un elenco a parole: "a, b e c".
static func listed(names: Array, last_joint := "e") -> String:
	var last: String = names[-1]
	return last if names.size() == 1 else "%s %s %s" % [", ".join(names.slice(0, -1)), last_joint, last]


## Una partita plausibile in preparazione al round dato, senza salvataggi: per prove e immagini. `team` deve
## essere una squadra di quella notte.
static func debug_controller(round_number: int, team: Array[StringName] = [&"becchino", &"veggente", &"guardiano"],
		night := 0) -> RunController:
	var result := RunController.new()
	result.start(3, night)
	var s := result.state
	s.offered.clear()
	s.char_order = team.duplicate()
	s.round = round_number
	s.phase = &"prep"
	var level := floori(float(round_number) / Db.rules().partita.round_per_blocco)
	for id in Nights.upgrades(night):
		s.upgrades[id] = level
	if round_number > 5:
		s.cards.append(Db.ids(&"carte").filter(func(id: StringName) -> bool:
			return Db.card(id).tipo == &"sincronia" and Db.card(id).di.all(
					func(hero: StringName) -> bool: return hero in team))[0])
		s.growth[team[0]] = 0.8
	var has_pacts := Nights.rule(night, &"senza_patti") == null
	if round_number > 10:
		if has_pacts:
			s.cards.append(&"debito")
		s.growth[team[1]] = 0.7
		s.growth[team[2]] = 0.5
	if round_number > 15:
		if has_pacts:
			s.cards.append(&"notte_corta")
		s.growth[team[3]] = 0.4
	s.char_card = {&"becchino": &"fame_di_terra", &"veggente": &"sguardo_lungo", &"guardiano": &"cristallo",
			&"cerusico": &"mano_ferma", &"pescatore": &"fiocina_passante", &"cieco": &"udito_fine"}[s.active()]
	s.hp = s.max_hp()
	s.oil = 60
	if &"media" in Nights.light_modes(night):
		s.light_mode = &"media"
	return result


func _fight(delta: float) -> void:
	var alpha := ticker.advance(_combat, delta)
	var events := _combat.events.duplicate()
	_combat.events.clear()
	arena.pace.speed = ticker.speed
	arena.react(events)
	if sfx != null:
		sfx.pace.speed = ticker.speed
		sfx.react(events, _combat)
	for event in events:
		match event.type:
			&"tide":
				_say(Db.text("gioco.marea"), "", TIDE_S)
			&"dark":
				_say(Db.text("mappe.navi.buio.arrivo"), "", maxf(DARK_S, event.duration_s))
			&"artifact":
				_panel.notify("", "")
				if event.alone:
					_say(Db.text("artefatti.%s.nome" % event.id), Db.text("gioco.artefatto.solo"), ALONE_S)
			&"open":
				_say_name()
				_play_theme()
			&"duel_end":
				_hint_left = 0.0
				if music != null:
					music.end_theme()
			&"fossa_empty":
				_panel.refuse_fossa(&"empty")
				_refusal_shown = false
				if _fossa_asked:
					_double_tap_left = DOUBLE_TAP_S
				_fossa_asked = false
			&"fossa":
				_panel.refuse_fossa(&"")
				_refusal_shown = false
				if _fossa_asked:
					_double_tap_left = DOUBLE_TAP_S
				_fossa_asked = false
			&"fossa_refused":
				if not _refusal_shown:
					_panel.refuse_fossa(event.why)
				_refusal_shown = false
				_fossa_asked = false
			&"hook_refused":
				_panel.refuse_fossa(event.why)
	arena.sync(alpha)
	_hud.show_state(_combat.state)
	_crew.show_growth(_combat.state)
	_panel.show_upgrades(_combat.state)
	_panel.show_orders(_combat, true)
	_panel.show_artifact(_combat, true)
	_follow_hint()
	controller.check_achievements()
	if _combat.finished:
		_end_round()


## Il mouse basta: sul telefono lo simula il dito.
func _on_field_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_tap_field(%Space.global_position + event.position - arena.global_position)


## Il campo continua ai lati della colonna, all'altezza dello spazio libero.
func _on_side_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return
	var at: Vector2 = event.position + %Sides.global_position
	var field: Rect2 = %Space.get_global_rect()
	if at.y < field.position.y or at.y >= field.end.y or at.x >= field.position.x and at.x < field.end.x:
		return
	event = event.duplicate()
	event.position = at - field.position
	_on_field_input(event)


## Un tocco sul campo, in unità dal centro del faro, dà un ordine a chi combatte.
func _tap_field(at: Vector2) -> void:
	if not _can_order():
		if _moment == Moment.PREP and not ticker.paused and not _sheet.visible:
			_cat.tap(at)
		return
	var near := _enemy_near(at)
	var order := {}
	match Orders.kind_for(_combat.state.active()):
		&"fossa":
			_ask_fossa(at)
			return
		&"amo":
			_ask_hook(near, at)
			return
		&"spegni":
			# La lampada ha il suo pulsante: un tocco nel buio non deve spegnerla per sbaglio.
			return
		&"target" when near != null:
			order = {kind = &"target", uid = near.uid}
			at = arena.views[near.uid].position
		&"direction" when near != null:
			order = {kind = &"direction", angle = near.angle}
		&"direction" when at.length() >= TOWER_PX:
			order = {kind = &"direction", angle = at.angle()}
	# Al buio la risposta è la stessa, che ci sia qualcuno o no.
	_mark_tap(_give_order(order), at)


## Chiede la Fossa vicino a un punto, in unità dal centro del faro. Se si sa già che non può aprirsi lo si
## vede subito, senza aspettare il passo. Il secondo di due tocchi in fretta si ignora, vedi DOUBLE_TAP_S.
func _ask_fossa(at: Vector2) -> void:
	if not _can_order() or _double_tap_left > 0.0:
		return
	var attacks := _combat.attacks
	var why := &""
	if not attacks.fossa_ready():
		why = &"recharge"
	elif not _is_dueling() and not _combat.enemies.any(attacks.can_trap):
		why = &"nobody"
	_refusal_shown = why != &""
	_panel.refuse_fossa(why)
	_mark_tap(why == &"", at)
	_fossa_asked = _give_order({kind = &"fossa", x = at.x / Arena.PX_PER_M, y = at.y / Arena.PX_PER_M})


## Il pulsante dell'abilità: la Fossa si apre, l'amo passa da automatico a manuale o torna indietro, la lampada si spegne.
func _press_ability() -> void:
	if Orders.kind_for(_combat.state.active()) == &"amo":
		if _can_order():
			_refusal_shown = false
			_panel.refuse_fossa(&"")
			_give_order({kind = &"auto"} if _combat.attacks.is_hook_by_hand() else {kind = &"amo", uid = 0})
	elif Orders.kind_for(_combat.state.active()) == &"spegni":
		if _can_order():
			var is_early := not _give_order({kind = &"spegni"}) and not _combat.attacks.is_lamp_off()
			_panel.refuse_fossa(&"recharge" if is_early else &"")
	else:
		_ask_fossa(Vector2.ZERO)


## Lancia l'amo a `near`. Un tocco a vuoto, o prima che sia pronto, non cambia niente: dice solo perché.
func _ask_hook(near: Enemy, at: Vector2) -> void:
	if _double_tap_left > 0.0:
		return
	if _is_dueling():
		# L'amo la tiene già: un tocco, dovunque, molla la lenza se è tesa.
		_mark_tap((_combat as Duel).line() == Sfuggita.TAUT, at if near == null else arena.views[near.uid].position)
		_give_order({kind = &"amo", uid = 0 if near == null else near.uid})
		return
	var unreached := _closest_to(at, func(_e: Enemy) -> bool: return true) if near == null else null
	if near != null and near.haul_t > Combat.EPSILON or unreached != null and unreached.haul_t > Combat.EPSILON:
		# La lenza la sta già tirando: toccarla ancora non è un errore.
		return
	var why := &""
	if near != null and not _combat.attacks.hook_ready():
		why = &"recharge"
	elif unreached != null:
		why = &"heavy" if unreached.kind == Wreck.SHIP and not unreached.is_sunk else &"far"
	elif near == null:
		why = &"nobody"
	_refusal_shown = why != &""
	_panel.refuse_fossa(why)
	_mark_tap(why == &"", at if near == null else arena.views[near.uid].position)
	if why == &"" and _give_order({kind = &"amo", uid = near.uid}):
		# Lanciato: a un secondo tocco in fretta non si risponde che si ricarica.
		_double_tap_left = DOUBLE_TAP_S


## Il segno di un tocco sul campo. Nel silenzio prima di un duello nessuno risponde.
func _mark_tap(obeyed: bool, at: Vector2) -> void:
	if not _combat is Duel or _is_dueling():
		arena.effects.add(&"order" if obeyed else &"refused", at)


## In combattimento usa l'artefatto, o dice perché adesso non serve. In preparazione dice cosa fa.
func _tap_artifact() -> void:
	var id := controller.state.artifact
	if _moment == Moment.PREP:
		var was_open := _info == id
		_panel.close_info()
		if not was_open:
			_show_info(id, Db.text("artefatti.%s.nome" % id),
					Db.text("artefatti.%s.effetto" % id) + " " + Db.text("gioco.artefatto.uso"))
		return
	if not _can_order():
		return
	if controller.use_artifact():
		_panel.show_artifact(_combat, true)
	elif not _combat.artifact_used:
		var why := Artifacts.why_not(_combat)
		if _combat is Duel and (id != &"catrame" or not _is_dueling()):
			why = "nemesi.artefatto"
		_panel.notify(Db.text("artefatti.%s.nome" % id), Db.text(why))
		_panel.show_orders(_combat, true)


func _is_choosing() -> bool:
	return controller.state.phase == &"prep" and not controller.state.offered_artifacts.is_empty()


func _choose_artifact(id: StringName) -> void:
	if _moment == Moment.PREP and controller.choose_artifact(id):
		_play_sound(&"carta")
		if Ships.offered(controller.state).is_empty():
			show_phase()
		else:
			left.emit(&"prep")


## Dà un ordine e ne mostra subito i segni. Falso se non si può.
func _give_order(order: Dictionary) -> bool:
	if not _can_order() or not controller.give_order(order):
		return false
	arena.show_orders()
	_panel.show_orders(_combat, true)
	return true


func _can_order() -> bool:
	return _moment == Moment.FIGHT and not ticker.paused and not _sheet.visible


## Il nemico colpibile più vicino a un punto, dove lo si vede. Null se è più lontano di un dito.
func _enemy_near(at: Vector2) -> Enemy:
	var preferred := (_combat as Duel).preferred_target() if _combat is Duel else null
	if preferred != null and preferred.uid in arena.views and _combat.attacks.can_hit(preferred) \
			and arena.views[preferred.uid].position.distance_to(at) <= NEMESIS_PX:
		return preferred
	var attacks := _combat.attacks
	var fishes := Orders.kind_for(_combat.state.active()) == &"amo" and not _combat is Duel
	return _closest_to(at, func(e: Enemy) -> bool: return attacks.can_hit(e) or fishes and attacks.can_fish(e))


## Il più vicino a un punto sotto il dito, tra quelli per cui `accepts` è vera.
func _closest_to(at: Vector2, accepts: Callable) -> Enemy:
	var result: Enemy = null
	var best := INF
	for e in _combat.enemies:
		if e.uid not in arena.views or not accepts.call(e):
			continue
		var distance := arena.views[e.uid].position.distance_to(at)
		var reach := NEMESIS_PX if e.kind == &"riflessa" else FINGER_PX
		if distance <= reach and distance <= best:
			best = distance
			result = e
	return result


## Chiude subito il round, così è già salvato, e poi lascia il tempo di leggere com'è andata.
func _end_round() -> void:
	var s := controller.state
	var number := s.round
	var hp := Hud.shown(s.hp)
	var oil := s.oil
	_moment = Moment.END
	_moment_t = 0.0
	# La partita è già alla preparazione dopo, ma finché non se ne vede il pannello non si compra.
	var duel := _combat as Duel
	var was_beaten: bool = duel != null and duel.nemesis in s.nemeses.beaten
	_panel.lock_upgrades()
	_panel.lock_orders()
	arena.effects.hide_orders()
	# Il combattimento non avanza più: ciò che durava sfuma adesso, non sparisce di colpo con il pannello nuovo.
	arena.effects.lasting = &""
	arena.effects.patching = false
	controller.finish_combat()
	if controller.state.is_vigil():
		_tell_vigil(duel, hp)
		return
	if controller.combat is Duel:
		_start_duel()
		return
	if duel != null:
		_tell_duel(duel, number, hp, oil, was_beaten)
		return
	if s.phase in [&"won", &"lost"]:
		_play_sound(&"vittoria" if s.phase == &"won" else &"sconfitta")
		_begin_ending()
		return
	var gains := PackedStringArray()
	if s.oil > oil:
		gains.append(Db.text("gioco.guadagno.olio") % (s.oil - oil))
	if Hud.shown(s.hp) > hp:
		gains.append(Db.text("gioco.guadagno.salute") % (Hud.shown(s.hp) - hp))
	var title := Db.text("gioco.superato") % number
	var detail := ", ".join(gains)
	# In alto il numero degli Occhi è già salito: qui si legge perché.
	if s.phase == &"card" and s.eyes_back > 0:
		detail += "\n" + Db.text("gioco.guadagno.occhi") % s.eyes_back
	_verdict = [title, detail.strip_edges()]
	_verdict_at = arena.deaths_left_s()
	if _verdict_at == 0.0:
		_say_verdict()


## Vero da quando si aprono gli occhi di una Nemesi. Prima niente deve dire che c'è.
func _is_dueling() -> bool:
	return _combat is Duel and (_combat as Duel).is_open()


## Il duello comincia nel buio, senza dirlo: il campo lascia finire di morire l'ultimo nemico, e la lampada resta com'è.
func _start_duel() -> void:
	_moment = Moment.FIGHT
	_moment_t = 0.0
	_fossa_asked = false
	_combat = controller.combat
	arena.bind(_combat)
	arena.sync(1.0)
	_panel.refuse_fossa(&"")
	_enter_duel(HUSH_S)


## Musica e mare tacciono, il gioco rallenta e gli avvisi aspettano.
func _hush(fade_s: float) -> void:
	if music != null:
		music.stop(fade_s)
	notice.postpone()
	if _speed_before == 0:
		_speed_before = ticker.speed
		_set_speed(1)


## Ciò che un duello cambia nella schermata, anche se lo si riprende a metà.
func _enter_duel(fade_s: float) -> void:
	_hush(fade_s)
	_hint = &""
	if _is_dueling():
		if _combat.t < NAME_S:
			_say_name()
		_play_theme()


## La velocità di prima, gli avvisi rimasti e la musica.
func _leave_duel() -> void:
	_hint_left = 0.0
	if _speed_before == 0:
		return
	var before := _speed_before
	_speed_before = 0
	_set_speed(before)
	notice.release()
	if music != null:
		music.start()


## La velocità scelta dal giocatore, che un duello mette da parte.
func chosen_speed() -> int:
	return _speed_before if _speed_before > 0 else ticker.speed


func _set_speed(speed: int) -> void:
	ticker.speed = speed
	for other in Ticker.SPEEDS:
		var button: Button = get_node("%%Speed%d" % other)
		button.visible = _speed_before == 0 or other <= DUEL_SPEED_MAX
		button.button_pressed = other == speed


func _say_name() -> void:
	_say(Db.text(Db.creature_path((_combat as Duel).nemesis) + ".nome"), "", NAME_S)


func _play_theme() -> void:
	if music != null:
		music.start_theme(controller.duel_theme(), (_combat as Duel).nemesis)


## Quando il duello dà un suggerimento lo si legge per i suoi secondi, che sono veri: a ×2 il duello li conta doppi.
func _follow_hint() -> void:
	var duel := _combat as Duel
	var now := duel.hint() if duel != null else &""
	if now == _hint:
		return
	_hint = now
	if now != &"":
		%DuelHint.text = _hint_text(duel, now)
		_hint_left = Db.duel_rules().suggerimento_s


static func _hint_text(duel: Duel, hint: StringName) -> String:
	return Db.text(Db.creature_path(duel.nemesis) + {&"primo": ".suggerimento", &"chiaro": ".suggerimento.chiaro"}[hint])


## In pausa si rileggono i suggerimenti già comparsi.
func _show_pause_hints() -> void:
	var lines := PackedStringArray()
	if _is_dueling() and not _combat.finished:
		for hint in (_combat as Duel).hints_shown():
			lines.append(_hint_text(_combat, hint))
	%PauseHints.text = "\n".join(lines)
	%PauseHints.visible = not lines.is_empty()


## Su una mappa in pausa si legge a che punto sono le sfide.
func _show_challenges() -> void:
	for label: Label in [%PauseChallengesTitle, %PauseChallenges]:
		label.visible = controller.state.is_map()
	if not controller.state.is_map():
		return
	%PauseChallengesTitle.text = Db.text("mappe.sfide")
	var lines := PackedStringArray()
	for challenge in Maps.challenges(Maps.id_of(controller.state.night)):
		lines.append(challenge_line(controller.state, challenge))
	%PauseChallenges.text = "\n".join(lines)


## Una sfida e a che punto è in questa partita. Il nome breve serve dove segue altro.
static func challenge_line(s: RunState, challenge: StringName) -> String:
	var path := "mappe.sfida.%s" % challenge
	var progress := Maps.progress(s, challenge)
	if progress.of > 0:
		var short := Db.text(path + ".breve")
		if progress.state == Maps.FAILED:
			return Db.text("mappe.sfida.fallita") % short
		return Db.text("mappe.sfida.conta") % [short, progress.count, progress.of]
	return Db.text("mappe.sfida.fallita") % Db.text(path) if progress.state == Maps.FAILED else Db.text(path)


## Com'è finito un duello. Anche se ha vinto lei il round è superato, e all'ultimo la partita è vinta.
func _tell_duel(duel: Duel, number: int, hp: int, oil: int, was_beaten: bool) -> void:
	var s := controller.state
	var end := "nemesi.vinto" if duel.won else "nemesi.perso"
	var lines := PackedStringArray([Db.text(end + ".round") % number])
	var gains := PackedStringArray()
	if s.oil > oil:
		gains.append(Db.text("gioco.guadagno.olio") % (s.oil - oil))
	if duel.won:
		gains.append(Db.text("nemesi.guadagno.occhi") % Db.duel_rules().valore_occhi)
	if Hud.shown(s.hp) > hp:
		gains.append(Db.text("gioco.guadagno.salute") % (Hud.shown(s.hp) - hp))
	if not gains.is_empty():
		lines.append(", ".join(gains))
	if s.phase == &"card" and s.eyes_back > 0:
		lines.append(Db.text("gioco.guadagno.occhi") % s.eyes_back)
	if duel.won and not was_beaten:
		var hero := Db.text("personaggi.%s.nome" % Db.nemesis(duel.nemesis).eroe)
		lines.append(Db.text("nemesi.vinto.aspetto") % (hero[0].to_lower() + hero.substr(1)))
		var left := Db.vigil_ids().filter(func(id: StringName) -> bool: return id not in s.nemeses.beaten)
		if s.nemeses.beaten.is_empty():
			lines.append(Db.text("veglia.annuncio"))
		elif left == [duel.nemesis]:
			lines.append(Db.text("veglia.annuncio.tutte"))
	_verdict = [Db.text(end), "\n".join(lines)]
	notice.release()
	_verdict_at = maxf(DUEL_END_S, arena.deaths_left_s())


## Com'è finito un duello di una rivincita o di una Veglia. Se ne segue un altro la partita è già quella dopo.
func _tell_vigil(duel: Duel, hp: int) -> void:
	var s := controller.state
	var order: Array = s.vigil.order
	_verdict_at = maxf(DUEL_END_S, arena.deaths_left_s())
	if s.phase == &"combat":
		var gained := Hud.shown(s.hp) - hp
		_verdict = [Db.text("nemesi.vinto"), Db.text("gioco.guadagno.salute") % gained if gained > 0 else ""]
		return
	%AfterTitle.text = Db.text("nemesi.perso" if not duel.won else "nemesi.vinto" if order.is_empty() else "veglia.finita")
	%AfterDetail.visible = not order.is_empty()
	if duel.won and is_first_vigil:
		%AfterDetail.text = Db.text("veglia.luce.annuncio")
	elif duel.won:
		%AfterDetail.text = Db.text("veglia.salute") % [Hud.shown(s.hp), Hud.shown(s.max_hp())]
	else:
		%AfterDetail.text = Db.text("veglia.battute") % [s.vigil.place, order.size()]


## Detto com'è andata: il duello dopo, l'alba di una Veglia completata, o subito il riquadro della fine.
func _go_on_after_duel() -> void:
	var s := controller.state
	if s.phase == &"combat":
		_say_verdict()
		if _moment_t >= _verdict_at + END_S:
			_start_duel()
			_refresh()
	elif s.phase == &"won" and not s.vigil.order.is_empty():
		_moment_t = 0.0
		_play_sound(&"vittoria")
		_begin_ending()
	elif not %After.visible:
		_show_after()


func _show_after() -> void:
	%Skip.visible = false
	_bottom.modulate.a = 1.0
	%Rows.modulate.a = 0.0
	%After.visible = true
	_guard()


## Tutto resta com'è, e nessuna scritta copre il campo: com'è andata lo si vede, poi lo dice il resoconto.
func _begin_ending() -> void:
	_cat.leave()
	_verdict.clear()
	_say("", "", 0.0)
	_show_card(&"")
	notice.hold()
	# Vinta a lampada spenta, la lampada si riaccende.
	_ending = Ending.open(arena, controller.state, _combat.light if controller.state.phase == &"lost" else arena.lamp_m())
	_ending_at = arena.deaths_left_s() + SCENE_AT_S
	%Skip.visible = true


func _advance_ending(delta: float) -> void:
	var since := _moment_t - _ending_at
	_bottom.modulate.a = 1.0 - clampf((since + SCENE_AT_S - STILL_S) / PANEL_S, 0.0, 1.0)
	if since < 0.0:
		if _ending.kind == Ending.Kind.FALL:
			arena.calm = minf(1.0, -since / SCENE_AT_S)
		return
	_ending.advance(delta)
	if not _ending.done and not _ending.is_waiting():
		return
	_over_s += delta
	_hud.modulate.a = 1.0 - clampf(_over_s / HUD_S, 0.0, 1.0)
	if _over_s >= HUD_S:
		_leave_round()


func _on_skip_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		return
	if _moment == Moment.END and _moment_t >= _ending_at + SKIP_AFTER_S:
		finish_ending()
		_leave_round()


## Salta la scena, se è in corso: il campo resta come l'avrebbe lasciato.
func finish_ending() -> void:
	if _ending != null:
		_bottom.modulate.a = 0.0
		_hud.modulate.a = 0.0
		_ending.finish()


## Quanto passa dalla fine di una partita alla schermata dopo, se nessuno la salta e nessun boss sta morendo.
static func ending_s(kind: Ending.Kind) -> float:
	return SCENE_AT_S + Ending.LENGTHS[kind] + HUD_S


func _say_verdict() -> void:
	if not _verdict.is_empty():
		_hud.show_totals(controller.state)
		_say(_verdict[0], _verdict[1], END_S)
	_verdict.clear()


func _leave_round() -> void:
	# Dopo l'alba di una Veglia non c'è un resoconto: si sceglie qui.
	if _ending != null and controller.state.is_vigil() and not %After.visible:
		_show_after()
		return
	if controller.state.phase == &"prep" and Ships.offered(controller.state).is_empty():
		show_phase()
	else:
		_moment = Moment.PREP
		left.emit(controller.state.phase)


func _refresh() -> void:
	# Appena ricominciata la partita libera non ha ancora una squadra, e questa schermata sta per andarsene.
	if controller.state == null or controller.state.char_order.is_empty():
		return
	# Si legge ancora com'è finito il round: quello nuovo compare dopo.
	if _moment == Moment.END:
		# Dopo un duello la salute torna con le parole: prima si vede il faro a zero.
		if not _combat is Duel:
			_hud.show_totals(controller.state)
		return
	arena.upgrades.show_levels(controller.state.upgrades)
	_hud.show_state(controller.state)
	_crew.show_state(controller.state)
	_panel.show_state(controller.state)


## Il gesto "indietro" chiude la scheda, se è davanti a tutto. Mentre si sceglie un artefatto porta al menu, come
## nella scelta della carta. Altrimenti mette in pausa.
func _go_back() -> void:
	if _sheet.visible and not ticker.paused:
		_sheet.close()
	elif _offer.visible and not ticker.paused:
		# Mentre la notifica gira tra i nodi non se ne possono togliere.
		menu_requested.emit.call_deferred()
	else:
		pause()


func _open_sheet(id: StringName) -> void:
	# A fine round la partita è già a quello dopo, ma le caselle mostrano ancora chi ha combattuto.
	if _moment == Moment.END:
		return
	_sheet.open(controller.state, id, controller.combat)


## Ridisegna i ritratti con gli aspetti di adesso.
func refresh_looks() -> void:
	_crew.show_state(controller.state)
	_sheet.refresh_looks()


## Per un attimo non si tocca nulla.
func _guard() -> void:
	_guard_left = GUARD_S
	%Guard.visible = true


func _resume() -> void:
	ticker.paused = false
	if sfx != null:
		sfx.paused = false
	%PauseVisitor.stop()
	%Pause.visible = false


func _choose_light(mode: StringName) -> void:
	# Fuori dalla preparazione i pulsanti sono nascosti, ma un secondo dito può averne ancora uno sotto.
	if _moment == Moment.PREP and controller.set_light(mode):
		# Anche le fasce di casa possono dipendere dalla luce.
		arena.set_bands(controller.state.light, Abilities.home_bands(controller.state, controller.state.active()))


func _buy(id: StringName, from_level: int) -> void:
	if _moment == Moment.END:
		return
	if not controller.buy(id, from_level):
		return
	_play_sound(&"acquisto")
	if _moment == Moment.PREP:
		arena.set_light(controller.state.light)


func _play_sound(id: StringName) -> void:
	if sfx != null:
		sfx.play(id)


func _ignite() -> void:
	if controller.ignite():
		show_phase()


## Mostra l'effetto di una carta sopra il pannello, o lo chiude con &"".
func _show_card(id: StringName) -> void:
	if id == &"":
		_show_info(id, "", "")
	else:
		_show_info(id, Db.text("carte.%s.nome" % id), Db.card_effect(id))


func _show_info(id: StringName, title: String, effect: String) -> void:
	_info = id
	%CardInfo.visible = id != &""
	_show_sea()
	%CardName.text = title
	%CardEffect.text = effect


func _say(title: String, detail: String, seconds: float) -> void:
	%Banner.text = title
	%Detail.text = detail
	_banner_left = seconds
	%BannerBox.modulate.a = 1.0


## Il faro sta al centro dello spazio libero, su un pixel intero.
func _place_arena() -> void:
	var to: Vector2 = %Space.get_global_rect().get_center().floor()
	var left := smoothstep(0.0, 1.0, _slide_left / SLIDE_S)
	# A quadretti interi, come il disegno: a metà la terra sfarfallerebbe.
	arena.global_position = to + ((_slide_from - to) * left / SLIDE_STEP_PX).round() * SLIDE_STEP_PX
	_is_placed = true
	arena.room_px = %Space.size.y / 2.0
	_sea_ships.fit(arena.room_px)
	_place_sea_eyes()


## Lontano dagli occhi di chi arriva: quelli del Relitto, al largo, possono finire negli angoli.
func _place_sea_eyes() -> void:
	var taken: Array[Rect2] = []
	taken.assign(arena.preview_rects().map(func(rect: Rect2) -> Rect2: return Rect2(rect.position - global_position, rect.size)))
	_sea_eyes.float_on(Rect2(%Space.global_position - global_position, %Space.size), taken)


func _update_safe_margins() -> void:
	apply_safe_margins(device_margins(self))


## Per le prove: la Nemesi chiesta all'avvio con --nemesi=ID, &"" se non se n'è chiesta nessuna.
static func forced_nemesis(args := OS.get_cmdline_user_args()) -> StringName:
	return _asked(FORCED, Db.nemesis_ids(), args)


## Lo stesso per il boss chiesto con --boss=ID.
static func forced_boss(args := OS.get_cmdline_user_args()) -> StringName:
	return _asked(FORCED_BOSS, Db.ids(&"boss"), args)


static func _asked(prefix: String, ids: Array[StringName], args: PackedStringArray) -> StringName:
	for arg in args:
		var id := StringName(arg.trim_prefix(prefix))
		if arg.begins_with(prefix) and id in ids:
			return id
	return &""


func _start_debug_run() -> void:
	var round_number := 1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--round="):
			round_number = clampi(arg.trim_prefix("--round=").to_int(), 1, Db.rules().partita.round_totali)
	controller = debug_controller(round_number)
	var forced := forced_nemesis()
	if forced != &"":
		var hero: StringName = Db.nemesis(forced).eroe
		var team: Array[StringName] = [hero]
		team.append_array(Db.ids(&"personaggi").filter(func(id: StringName) -> bool: return id != hero).slice(0, 2))
		controller.state.char_order.assign(team)
		controller.state.round = 1
		controller.state.char_card = &""
		controller.state.cards.clear()
		controller.skip_to_duel()
	menu_requested.connect(func() -> void: get_tree().quit())
	left.connect(func(phase: StringName) -> void:
		# Le altre schermate qui non ci sono: prende la prima carta, o ricomincia.
		if phase == &"card":
			controller.choose_card(controller.state.offered[0])
			show_phase()
		else:
			get_tree().reload_current_scene())
