class_name Play
extends Control
## La schermata di gioco: preparazione e combattimento. Collega comandi, regole e grafica.
## Chi la usa imposta `controller`, con la partita in fase prep o combat, prima di aggiungerla.
## Avviata da sola crea una partita di prova, che non si salva:
## godot --path game res://ui/play.tscn -- --round=15

signal menu_requested
signal settings_requested
## Il momento di fine round è passato e la partita aspetta un'altra schermata: card, won o lost.
signal left(phase: StringName)

enum Moment { PREP, START, FIGHT, END }

## Quanto dura la lettura di "Round 7" prima che il tempo parta, e quella dell'esito.
const START_S := 1.3
const END_S := 2.2
const TIDE_S := 2.0
## Fino a quando, nel primo combattimento, resta scritto come funziona.
const HINT_S := 8.0
## Quanto ci mette la luce ad accendersi o a spegnersi.
const LAMP_S := 0.8
## La scritta sfuma negli ultimi istanti.
const BANNER_FADE_S := 0.3
## Cambiato pannello, per un attimo non si tocca nulla: sotto il dito c'è un altro pulsante.
const GUARD_S := 0.35

var controller: RunController
var ticker := Ticker.new()

var _moment := Moment.PREP
## Tempo passato dall'inizio del momento.
var _moment_t := 0.0
## Il combattimento mostrato: resta anche dopo che RunController l'ha chiuso.
var _combat: Combat
var _banner_left := 0.0
var _guard_left := 0.0

@onready var arena: Arena = $Arena
@onready var _hud: Hud = %Hud
@onready var _crew: Crew = %Crew
@onready var _panel: ControlPanel = %Panel


func _ready() -> void:
	if controller == null:
		_start_debug_run()
	# Il tempo dell'arena lo dà advance(): in pausa si ferma anche la nebbia.
	arena.set_process(false)
	%PauseTitle.text = Db.text("gioco.pausa")
	%PauseNote.text = Db.text("gioco.pausa.nota")
	%Resume.text = Db.text("gioco.riprendi")
	%Settings.text = Db.text("gioco.impostazioni")
	%Menu.text = Db.text("gioco.menu")
	%Speed1.text = Db.text("gioco.velocita") % 1
	%Speed2.text = Db.text("gioco.velocita") % 2
	%PauseButton.pressed.connect(pause)
	%Speed2.button_pressed = ticker.speed == 2
	%Speed1.pressed.connect(func() -> void: ticker.speed = 1)
	%Speed2.pressed.connect(func() -> void: ticker.speed = 2)
	%Resume.pressed.connect(_resume)
	%Settings.pressed.connect(settings_requested.emit)
	%Menu.pressed.connect(menu_requested.emit)
	_panel.light_moved.connect(arena.set_light)
	_panel.light_chosen.connect(_commit_light)
	_panel.buy_requested.connect(_buy)
	_panel.ignite_requested.connect(_ignite)
	_panel.card_opened.connect(_show_card)
	controller.changed.connect(_refresh)
	%Space.item_rect_changed.connect(_place_arena)
	get_viewport().size_changed.connect(_update_safe_margins)
	_update_safe_margins()
	show_phase()


func _process(delta: float) -> void:
	advance(delta)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_GO_BACK_REQUEST:
			if is_node_ready():
				pause()


## Mostra la fase in cui è la partita, prep o combat. Va chiamato dopo averla cambiata da fuori.
func show_phase() -> void:
	var fighting := controller.state.phase == &"combat"
	_moment = Moment.START if fighting else Moment.PREP
	_moment_t = 0.0
	_refresh()
	_prepare_hint()
	_guard_left = GUARD_S
	%Guard.visible = true
	_panel.show_fight(fighting)
	var top_slot: Control = _hud.get_node("%Slot")
	top_slot.visible = not fighting
	%Controls.reparent(_panel.get_node("%Slot") if fighting else top_slot, false)
	if fighting:
		_combat = controller.combat
		arena.bind(_combat)
		# Un combattimento ripreso ha già i suoi nemici in campo.
		arena.sync(1.0)
		arena.set_light(0.0)
		_say(Db.text("gioco.inizio") % controller.state.round, "", START_S)
	else:
		arena.show_preview(RoundGen.preview(controller.state))
		arena.set_light(controller.state.light)


## Fa scorrere il tempo. Lo chiama _process(): si può anche dare a mano.
func advance(delta: float) -> void:
	if ticker.paused:
		return
	_moment_t += delta
	_update_hint()
	match _moment:
		Moment.START:
			arena.set_light(_combat.light * ease(minf(1.0, _moment_t / LAMP_S), 0.4))
			if _moment_t >= START_S:
				_moment = Moment.FIGHT
		Moment.FIGHT:
			_fight(delta)
		Moment.END:
			if not _combat.won:
				arena.set_light(_combat.light * maxf(0.0, 1.0 - _moment_t / LAMP_S))
			if _moment_t >= END_S:
				_leave_round()
	arena.advance(delta)
	_hud.advance(delta)
	_panel.advance(delta)
	_banner_left = maxf(0.0, _banner_left - delta)
	%BannerBox.modulate.a = minf(1.0, _banner_left / BANNER_FADE_S)
	if _banner_left == 0.0:
		_say("", "", 0.0)
	_guard_left -= delta
	%Guard.visible = _guard_left > 0.0


## Ferma tutto, salva e apre il menu di pausa. Chiamarla più volte è come chiamarla una.
func pause() -> void:
	_commit_light()
	if not ticker.paused:
		controller.save_fight()
	ticker.paused = true
	%Pause.visible = true


## Tiene il contenuto lontano da fotocamera e angoli: sinistra, alto, destra, basso.
func apply_safe_margins(margins: Vector4) -> void:
	set_margins(%Safe, margins)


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


## I margini di questo telefono. Sul computer l'area sicura riguarda lo schermo, non la finestra: non serve.
static func device_margins(item: CanvasItem) -> Vector4:
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	return safe_margins(DisplayServer.get_display_safe_area(), item.get_window().size, item.get_viewport_rect().size)


## Una partita plausibile in preparazione al round dato, senza salvataggi: per prove e immagini.
static func debug_controller(round_number: int) -> RunController:
	var result := RunController.new()
	result.start(3)
	var s := result.state
	s.char_order = [&"becchino", &"veggente", &"guardiano"] as Array[StringName]
	s.round = round_number
	s.phase = &"prep"
	var level := floori(float(round_number) / Db.rules().partita.round_per_blocco)
	for id: StringName in s.upgrades:
		s.upgrades[id] = level
	if round_number > 5:
		s.cards.append(&"epitaffio")
		s.growth[&"becchino"] = 0.8
	if round_number > 10:
		s.cards.append(&"debito")
		s.growth[&"veggente"] = 0.7
		s.growth[&"guardiano"] = 0.5
	s.char_card = [&"fame_di_terra", &"sguardo_lungo", &"cristallo"][s.char_order.find(s.active())]
	s.hp = s.max_hp()
	s.oil = 60
	s.light = 5.0
	return result


func _fight(delta: float) -> void:
	var alpha := ticker.advance(_combat, delta)
	var events := _combat.events.duplicate()
	_combat.events.clear()
	arena.react(events)
	for event in events:
		if event.type == &"tide":
			_say(Db.text("gioco.marea"), "", TIDE_S)
	arena.sync(alpha)
	_hud.show_state(_combat.state)
	_crew.show_state(_combat.state)
	_panel.show_upgrades(_combat.state)
	if _combat.finished:
		_end_round()


## Chiude subito il round, così è già salvato, e poi lascia il tempo di leggere com'è andata.
func _end_round() -> void:
	var s := controller.state
	var number := s.round
	var hp := Hud.shown(s.hp)
	var oil := s.oil
	_moment = Moment.END
	_moment_t = 0.0
	# La partita è già alla preparazione dopo, ma finché non se ne vede il pannello non si compra.
	_panel.lock_upgrades()
	controller.finish_combat()
	if not _combat.won:
		_say(Db.text("gioco.persa"), Db.text("gioco.inizio") % number, END_S)
		return
	var gains := PackedStringArray()
	if s.oil > oil:
		gains.append(Db.text("gioco.guadagno.olio") % (s.oil - oil))
	if Hud.shown(s.hp) > hp:
		gains.append(Db.text("gioco.guadagno.salute") % (Hud.shown(s.hp) - hp))
	var title := Db.text("gioco.vinta") if s.phase == &"won" else Db.text("gioco.superato") % number
	_say(title, ", ".join(gains), END_S)


func _leave_round() -> void:
	if controller.state.phase == &"prep":
		show_phase()
	else:
		_moment = Moment.PREP
		left.emit(controller.state.phase)


func _refresh() -> void:
	if controller.state == null:
		return
	# Si legge ancora com'è finito il round: quello nuovo compare dopo.
	if _moment == Moment.END:
		_hud.show_totals(controller.state)
		return
	_hud.show_state(controller.state)
	_crew.show_state(controller.state)
	_panel.show_state(controller.state)


func _resume() -> void:
	ticker.paused = false
	%Pause.visible = false


## Salva la luce scelta con il cursore, se non è già quella della partita.
func _commit_light() -> void:
	# Fuori dalla preparazione il cursore è nascosto, ma un secondo dito può averlo ancora in mano.
	if _moment == Moment.PREP and controller.state != null \
			and not is_equal_approx(_panel.light_m(), controller.state.light):
		controller.set_light(_panel.light_m())


func _buy(id: StringName, from_level: int) -> void:
	if _moment == Moment.END:
		return
	_commit_light()
	if controller.buy(id, from_level) and _moment == Moment.PREP:
		arena.set_light(controller.state.light)


func _ignite() -> void:
	_commit_light()
	if controller.ignite():
		show_phase()


## Mostra l'effetto di una carta sopra il pannello, o lo chiude con &"".
func _show_card(id: StringName) -> void:
	%CardInfo.visible = id != &""
	if id != &"":
		%CardName.text = Db.text("carte.%s.nome" % id)
		%CardEffect.text = Db.card_effect(id)
	_update_hint()


func _say(title: String, detail: String, seconds: float) -> void:
	%Banner.text = title
	%Detail.text = detail
	_banner_left = seconds
	%BannerBox.modulate.a = 1.0


## Al primo round, in poche parole, cosa fare. La scritta sta dal lato opposto a chi arriva.
## In preparazione, con Occhi chiusi, il lato non si deve capire: resta sempre in basso.
func _prepare_hint() -> void:
	var s := controller.state
	var hint: Label = %Hint
	var side := 0.0
	if s.phase == &"combat":
		hint.text = Db.text("gioco.guida.combattimento") % Db.text("personaggi.%s.nome" % s.active())
		side = RoundGen.generate(s).groups[0].side
	else:
		var preview := RoundGen.preview(s)
		hint.text = Db.text("gioco.guida.preparazione")
		if not preview.is_empty():
			hint.text = Db.text("gioco.guida.occhi") + " " + hint.text
			side = preview.side
	var on_top: bool = sin(side) > 0.0
	hint.anchor_top = 0.0 if on_top else 1.0
	hint.anchor_bottom = hint.anchor_top
	hint.offset_top = 0.0
	hint.offset_bottom = 0.0
	hint.grow_vertical = Control.GROW_DIRECTION_END if on_top else Control.GROW_DIRECTION_BEGIN
	_update_hint()


func _update_hint() -> void:
	%Hint.visible = controller.state.round == 1 and not %CardInfo.visible and (_moment == Moment.PREP
			or _moment == Moment.FIGHT and _moment_t < HINT_S)


## Il faro sta al centro dello spazio libero, su un pixel intero.
func _place_arena() -> void:
	arena.global_position = %Space.get_global_rect().get_center().floor()


func _update_safe_margins() -> void:
	apply_safe_margins(device_margins(self))


func _start_debug_run() -> void:
	var round_number := 1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--round="):
			round_number = clampi(arg.trim_prefix("--round=").to_int(), 1, Db.rules().partita.round_totali)
	controller = debug_controller(round_number)
	menu_requested.connect(func() -> void: get_tree().quit())
	left.connect(func(phase: StringName) -> void:
		# Le altre schermate qui non ci sono: prende la prima carta, o ricomincia.
		if phase == &"card":
			controller.choose_card(controller.state.offered[0])
			show_phase()
		else:
			get_tree().reload_current_scene())
