class_name CampaignScreen
extends Control
## La pagina della campagna: la scala del faro, un gradino per notte, e sotto il riquadro della notte scelta.
## Chi la usa imposta `profile`, `run`, `unreadable`, `outdated` e, se vuole, `first_night` prima di aggiungerla.

## Comincia una notte da capo. Se ce n'era una in corso si sa già che andrà persa.
## Qui e sotto le notti sono numeri di partita, vedi Expert.
signal night_requested(night: int, aid: bool)
signal continue_requested
signal diary_requested
signal closed
## Il faro mette, o toglie, l'aspetto delle ossa: chi tiene il profilo lo segna e poi chiama refresh_tower().
signal bones_requested(on: bool)
## Il riquadro in basso è cambiato: sotto il dito c'è altro.
signal page_changed

const PORTRAIT_SIZE := Vector2(44, 60)

## Il risultato di SaveStore.profile().
var profile := {}
## La notte in corso, {} se non c'è.
var run := {}
## C'era una notte in corso, ma non si legge.
var unreadable := false
## C'era una notte in corso, ma con le regole di una versione precedente. Finché NIGHT_FILE resta alla sua prima
## versione, vedi SaveStore.VERSIONS, non succede mai.
var outdated := false
## La notte su cui aprirsi. Con 0, o se è chiusa, quella in corso; se non c'è, quella da giocare.
var first_night := 0
## La notte scelta: è quella raccontata nel riquadro.
var night := 1

## Finché non si tocca un altro gradino, la notte da giocare sta a metà della scala che si vede.
var _just_opened := true
## Vero se la scala è quella dell'Esperto.
var _shows_expert := false

@onready var _scroll: ScrollContainer = %Scroll


func _ready() -> void:
	%Title.text = Db.text("campagna.titolo")
	%Back.text = Db.text("campagna.indietro")
	%Diary.text = Db.text("campagna.diario")
	%Difficulty.text = Db.text("campagna.difficolta")
	%AidTitle.text = Db.text("campagna.scorta")
	%No.text = Db.text("campagna.conferma.no")
	%Notice.text = Db.text("campagna.versione" if outdated else "campagna.illeggibile")
	%Notice.visible = unreadable or outdated
	%Back.pressed.connect(closed.emit)
	%Diary.pressed.connect(diary_requested.emit)
	%Continue.pressed.connect(continue_requested.emit)
	%Start.pressed.connect(_ask)
	%Restart.pressed.connect(_ask)
	%Yes.pressed.connect(_start)
	%No.pressed.connect(close_confirm)
	%Aid.toggled.connect(func(_on: bool) -> void: _show_aid())
	%Normal.text = Db.text("campagna.normale")
	%Expert.text = Db.text("campagna.esperto")
	%Modes.visible = Campaign.is_expert_open(profile)
	%Normal.pressed.connect(_change_mode)
	%Expert.pressed.connect(_change_mode)
	%Tower.pressed.connect(func() -> void: bones_requested.emit(not Looks.bones))
	refresh_tower()
	%Stair.chosen.connect(_choose)
	_show_night(_opening_night())
	# Quando il riquadro cresce la scala si accorcia: il gradino scelto resta in vista.
	_scroll.resized.connect(_keep_in_sight, CONNECT_DEFERRED)


## Il pulsante dice com'è il faro che si avrebbe toccandolo.
func refresh_tower() -> void:
	%Tower.text = Db.text("campagna.faro.prima" if Looks.bones else "campagna.faro.ossa")


## Chiude la richiesta di conferma. Falso se non era aperta.
func close_confirm() -> bool:
	if not %Confirm.visible:
		return false
	_show_confirm(false)
	return true


func _is_running() -> bool:
	return not run.is_empty()


func _opening_night() -> int:
	if first_night > 0 and Campaign.is_open(profile, first_night):
		return first_night
	if _is_running():
		return run.night
	# Chi ha cominciato a vincere in Esperto riparte dalla prima che gli manca.
	var left := range(Expert.FIRST, Expert.FIRST + Nights.count()).filter(func(number: int) -> bool:
		return Campaign.is_open(profile, number) and not Campaign.is_won(profile, number))
	if not (left.is_empty() or profile.campagna.vinte[Campaign.EXPERT].is_empty()):
		return left[0]
	return mini(Campaign.current(profile), Nights.count())


func _choose(new_night: int) -> void:
	if new_night == night:
		close_confirm()
		return
	_just_opened = false
	_show_night(new_night)
	_show_confirm(false)


## La stessa notte nell'altra difficoltà.
func _change_mode() -> void:
	var other: int = Expert.number(Expert.base(night)) if %Expert.button_pressed else Expert.base(night)
	if other != night and not Campaign.is_open(profile, other):
		other = Expert.number(1) if %Expert.button_pressed else 1
	_choose(other)
	_keep_in_sight.call_deferred()


func _show_night(new_night: int) -> void:
	night = new_night
	var is_expert := Expert.is_on(night)
	if %Stair.steps.is_empty() or is_expert != _shows_expert:
		_shows_expert = is_expert
		%Stair.setup(profile, run, is_expert)
	%Normal.set_pressed_no_signal(not is_expert)
	%Expert.set_pressed_no_signal(is_expert)
	%TowerRow.visible = is_expert and Campaign.has_bones(profile)
	var is_this: bool = _is_running() and run.night == night
	%Stair.choose(night)
	%Night.text = Db.text("campagna.durata") % [Expert.base(night), Nights.rounds(night)]
	%Moons.count = Nights.moons(night)
	# Le lune dicono quanto è difficile in Normale.
	%Moons.visible = not is_expert
	%Difficulty.visible = not is_expert
	_show_heroes()
	%BossesTitle.text = BossRow.title(night)
	%Bosses.show_bosses(Nights.bosses(night), Nights.together(night))
	var rules := Play.rule_lines(night)
	%Rules.text = "\n".join(rules)
	%Rules.visible = not rules.is_empty()
	%AidRow.visible = Campaign.may_have_aid(profile, night)
	# Chi la sta già usando la tiene anche ricominciando, come con "Riprova".
	%Aid.button_pressed = is_this and run.get("aid", false)
	_show_aid()
	%Start.visible = not is_this
	%Start.text = Db.text("campagna.rigioca" if Campaign.is_won(profile, night) else "campagna.comincia")
	%Continue.visible = is_this
	%Restart.visible = is_this
	%Restart.text = Db.text("campagna.da_capo")
	if is_this:
		%Continue.text = Db.text("campagna.continua") % [run.round, Nights.rounds(night)]


func _show_aid() -> void:
	var aid: Dictionary = Db.rules().campagna.scorta
	%Aid.text = Db.text("impostazioni.si" if %Aid.button_pressed else "impostazioni.no")
	# Con il faro ferito si comincia con una parte della salute, anche di quella in più.
	var health: float = aid.salute * Nights.rule(night, &"faro_ferito", 1.0)
	%AidNote.text = Db.text("campagna.scorta.nota") % [roundi(health), aid.olio]
	if _is_running() and run.night == night and not run.get("aid", false):
		%AidNote.text += " " + Db.text("campagna.scorta.da_capo")


func _ask() -> void:
	if not _is_running():
		_start()
		return
	%ConfirmTitle.text = Db.text("campagna.conferma.stessa" if run.night == night else "campagna.conferma.altra")
	%ConfirmNote.text = Db.text("campagna.conferma.nota" + _suffix(run.night)) % [Expert.base(run.night), run.round]
	%Yes.text = Db.text("campagna.da_capo") if run.night == night \
			else Db.text("campagna.conferma.si" + _suffix(night)) % Expert.base(night)
	_show_confirm(true)


## Come finisce la chiave di un testo che per l'Esperto è un altro.
static func _suffix(number: int) -> String:
	return ".esperto" if Expert.is_on(number) else ""


func _show_confirm(asking: bool) -> void:
	%Confirm.visible = asking
	%Details.visible = not asking
	page_changed.emit()


func _start() -> void:
	night_requested.emit(night, %AidRow.visible and %Aid.button_pressed)


## Gli eroi della notte. Chi non può mancare sta per primo, staccato da quelli tra cui si sceglie.
func _show_heroes() -> void:
	for child in %Heroes.get_children():
		%Heroes.remove_child(child)
		child.queue_free()
	var teams := Nights.teams(night)
	# Con una squadra sola non si sceglie niente: si vede com'è, nel suo ordine.
	var required: Array[StringName] = Nights.required(night) if teams.size() > 1 else teams[0]
	var others := Nights.heroes(night).filter(func(id: StringName) -> bool: return id not in required)
	for id in required:
		_add_portrait(id)
	if not (required.is_empty() or others.is_empty()):
		var plus := Label.new()
		plus.text = "+"
		plus.theme_type_variation = &"Warm"
		%Heroes.add_child(plus)
	for id: StringName in others:
		_add_portrait(id)
	var free_places := Nights.places(night) - required.size()
	if others.size() <= free_places:
		%HeroesTitle.text = Db.text("campagna.eroi")
		return
	var choice := Db.text("campagna.scelta.%d" % free_places)
	if required.is_empty():
		%HeroesTitle.text = Db.text("campagna.eroi.scelta") % choice
		return
	var names := required.map(func(id: StringName) -> String: return Db.text("personaggi.%s.nome" % id))
	%HeroesTitle.text = Db.text("campagna.eroi.obbligati") % [Play.listed(names), choice]


func _add_portrait(id: StringName) -> void:
	var portrait := TextureRect.new()
	portrait.texture = Looks.portrait(id)
	portrait.custom_minimum_size = PORTRAIT_SIZE
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	%Heroes.add_child(portrait)


func _keep_in_sight() -> void:
	var step: Control = %Stair.steps[Expert.base(night)]
	if _just_opened:
		_scroll.scroll_vertical = roundi(step.position.y + step.size.y / 2.0 - _scroll.size.y / 2.0)
	else:
		_scroll.ensure_control_visible(step)
