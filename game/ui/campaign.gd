class_name CampaignScreen
extends Control
## La pagina della campagna: la scala del faro, un gradino per notte, e sotto il riquadro della notte scelta.
## Chi la usa imposta `profile`, `run`, `unreadable`, `outdated` e, se vuole, `first_night` prima di aggiungerla.

## Comincia una notte da capo. Se ce n'era una in corso si sa già che andrà persa.
signal night_requested(night: int, aid: bool)
signal continue_requested
signal diary_requested
signal closed
## Il riquadro in basso è cambiato: sotto il dito c'è altro.
signal page_changed

const PORTRAIT_SIZE := Vector2(44, 60)
const EYES_SIZE := Vector2(56, 40)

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

@onready var _scroll: ScrollContainer = %Scroll


func _ready() -> void:
	%Title.text = Db.text("campagna.titolo")
	%Back.text = Db.text("campagna.indietro")
	%Diary.text = Db.text("campagna.diario")
	%Difficulty.text = Db.text("campagna.difficolta")
	%HeroesTitle.text = Db.text("campagna.eroi")
	%AidTitle.text = Db.text("campagna.scorta")
	%No.text = Db.text("campagna.conferma.no")
	%Notice.text = Db.text("campagna.versione" if outdated else "campagna.illeggibile")
	%Notice.visible = unreadable or outdated
	%News.text = Db.text("campagna.prossima")
	%News.visible = Campaign.current(profile) > Nights.count()
	%Back.pressed.connect(closed.emit)
	%Diary.pressed.connect(diary_requested.emit)
	%Continue.pressed.connect(continue_requested.emit)
	%Start.pressed.connect(_ask)
	%Restart.pressed.connect(_ask)
	%Yes.pressed.connect(_start)
	%No.pressed.connect(close_confirm)
	%Aid.toggled.connect(func(_on: bool) -> void: _show_aid())
	%Stair.setup(profile, run)
	%Stair.chosen.connect(_choose)
	_show_night(_opening_night())
	# Quando il riquadro cresce la scala si accorcia: il gradino scelto resta in vista.
	_scroll.resized.connect(_keep_in_sight, CONNECT_DEFERRED)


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
	return run.night if _is_running() else mini(Campaign.current(profile), Nights.count())


func _choose(new_night: int) -> void:
	if new_night == night:
		close_confirm()
		return
	_just_opened = false
	_show_night(new_night)
	_show_confirm(false)


func _show_night(new_night: int) -> void:
	night = new_night
	var is_this: bool = _is_running() and run.night == night
	%Stair.choose(night)
	%Night.text = Db.text("campagna.durata") % [night, Nights.rounds(night)]
	%Moons.count = Nights.moons(night)
	_fill(%Heroes, Nights.heroes(night).map(func(id: StringName) -> Texture2D: return load("res://art/%s.png" % id)),
			PORTRAIT_SIZE)
	%BossesTitle.text = Db.text("campagna.boss.solo" if Nights.bosses(night).size() == 1 else "campagna.boss")
	_fill(%Bosses, Nights.bosses(night).map(EnemyView.eyes_texture), EYES_SIZE)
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
	%AidNote.text = Db.text("campagna.scorta.nota") % [aid.salute, aid.olio]
	if _is_running() and run.night == night and not run.get("aid", false):
		%AidNote.text += " " + Db.text("campagna.scorta.da_capo")


func _ask() -> void:
	if not _is_running():
		_start()
		return
	%ConfirmTitle.text = Db.text("campagna.conferma.stessa" if run.night == night else "campagna.conferma.altra")
	%ConfirmNote.text = Db.text("campagna.conferma.nota") % [run.night, run.round]
	%Yes.text = Db.text("campagna.da_capo") if run.night == night else Db.text("campagna.conferma.si") % night
	_show_confirm(true)


func _show_confirm(asking: bool) -> void:
	%Confirm.visible = asking
	%Details.visible = not asking
	page_changed.emit()


func _start() -> void:
	night_requested.emit(night, %AidRow.visible and %Aid.button_pressed)


## Una fila di disegni, tutti nello stesso spazio.
func _fill(row: Control, textures: Array, cell_size: Vector2) -> void:
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	for texture: Texture2D in textures:
		var cell := TextureRect.new()
		cell.texture = texture
		cell.custom_minimum_size = cell_size
		cell.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cell.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if row == %Heroes else TextureRect.STRETCH_KEEP_CENTERED
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(cell)


func _keep_in_sight() -> void:
	var step: Control = %Stair.steps[night]
	if _just_opened:
		_scroll.scroll_vertical = roundi(step.position.y + step.size.y / 2.0 - _scroll.size.y / 2.0)
	else:
		_scroll.ensure_control_visible(step)
