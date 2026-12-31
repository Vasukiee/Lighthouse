class_name MapsScreen
extends Control
## Le mappe: l'elenco, e la pagina di quella toccata con la sua regola, i boss, le sfide e il premio.
## Chi la usa imposta `profile`, `run`, `unreadable` e, se vuole, `first_map` prima di aggiungerla.

## Comincia una mappa da capo. Se ce n'era una in corso si sa già che andrà persa.
signal map_requested(id: StringName)
signal continue_requested
signal closed
## Dall'elenco a una mappa, o il contrario, o è comparsa una domanda: sotto il dito c'è altro.
signal page_changed

const ENTRY: PackedScene = preload("res://ui/entry.tscn")
const MARKS_GAP_PX := 8


## Il segno di una sfida: una spunta se è riuscita, un riquadro vuoto se manca. La forma basta anche senza il colore.
class Mark extends Control:
	const DONE_COLOUR := Color(0.949, 0.706, 0.361)
	const MISSING_COLOUR := Color(0.38, 0.467, 0.533)
	const PIXEL := 2.0
	const SIDE := 8
	## Un segno per quadretto.
	const DONE: Array[String] = [
		"......##",
		".....###",
		"....###.",
		"##.###..",
		"#####...",
		".###....",
		"..#.....",
		"........",
	]
	const MISSING: Array[String] = [
		"........",
		".######.",
		".#....#.",
		".#....#.",
		".#....#.",
		".#....#.",
		".######.",
		"........",
	]

	var done := false

	@warning_ignore("shadowed_variable")
	func _init(challenge: String, done: bool) -> void:
		self.done = done
		mouse_filter = MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(SIDE, SIDE) * PIXEL
		accessibility_name = "%s: %s" % [challenge, Db.text("impostazioni.si" if done else "impostazioni.no")]

	func _draw() -> void:
		var shape := DONE if done else MISSING
		for y in SIDE:
			for x in SIDE:
				if shape[y][x] == "#":
					draw_rect(Rect2(Vector2(x, y) * PIXEL, Vector2(PIXEL, PIXEL)), DONE_COLOUR if done else MISSING_COLOUR)


## Il risultato di SaveStore.profile().
var profile := {}
## La partita in corso su una mappa, {} se non c'è.
var run := {}
## Ce n'era una, ma non si può riprendere.
var unreadable := false
## La mappa su cui aprirsi, &"" per l'elenco.
var first_map := &""
## La mappa che si vede, &"" se si vede l'elenco.
var shown := &""
## Id della mappa → il suo riquadro nell'elenco.
var entries: Dictionary[StringName, Entry] = {}


func _ready() -> void:
	%Notice.text = Db.text("mappe.illeggibile")
	%Notice.visible = unreadable
	%Note.text = Db.text("mappe.nota")
	%BossesTitle.text = Db.text("mappe.boss")
	%ChallengesTitle.text = Db.text("mappe.sfide")
	%PrizeTitle.text = Db.text("mappe.premio")
	%Start.text = Db.text("mappe.comincia")
	%Restart.text = Db.text("mappe.ricomincia")
	%Back.text = Db.text("mappe.indietro")
	%No.text = Db.text("mappe.conferma.no")
	%Start.pressed.connect(_ask)
	%Continue.pressed.connect(continue_requested.emit)
	%Restart.pressed.connect(_ask)
	%Back.pressed.connect(func() -> void:
		if not go_back():
			closed.emit())
	%Yes.pressed.connect(func() -> void: map_requested.emit(shown))
	%No.pressed.connect(go_back)
	for id in Maps.ids():
		_add_map(id)
	_show(first_map)


## Chiude la domanda, o torna dalla mappa all'elenco. Falso se si vedeva già l'elenco.
func go_back() -> bool:
	if %Confirm.visible:
		_show_confirm(false)
	elif shown != &"":
		_show(&"")
	else:
		return false
	return true


## Quante sfide ci sono in tutte le mappe.
static func challenge_count() -> int:
	var total := 0
	for id in Maps.ids():
		total += Maps.challenges(id).size()
	return total


## Quante ne sono riuscite.
static func done_count(profile_data: Dictionary) -> int:
	var total := 0
	for id in Maps.ids():
		total += Maps.challenges(id).filter(func(challenge: StringName) -> bool:
			return Maps.is_done(profile_data, id, challenge)).size()
	return total


static func map_name(id: StringName) -> String:
	return Db.text("mappe.%s.nome" % id)


static func _is_card(id: StringName) -> bool:
	return id in Db.ids(&"carte")


static func _prize_name(id: StringName) -> String:
	return Db.text("%s.%s.nome" % ["carte" if _is_card(id) else "artefatti", id])


static func _prize_effect(id: StringName) -> String:
	return Db.card_effect(id) if _is_card(id) else Db.text("artefatti.%s.effetto" % id)


func _is_running(id: StringName) -> bool:
	return not run.is_empty() and Maps.id_of(run.night) == id


func _add_map(id: StringName) -> void:
	var prize := Maps.prize(id)
	var entry: Entry = ENTRY.instantiate()
	%List.add_child(entry)
	entries[id] = entry
	entry.setup(load("res://art/icona_%s.png" % prize), map_name(id),
			Db.text("mappe.premio.vinto" if Maps.is_won(profile, id) else "mappe.premio.riga") % _prize_name(prize))
	if _is_running(id):
		entry.mark(true, Db.text("ordine.round") % run.round)
	var marks := HBoxContainer.new()
	marks.name = "Marks"
	marks.mouse_filter = MOUSE_FILTER_IGNORE
	marks.add_theme_constant_override("separation", MARKS_GAP_PX)
	for challenge in Maps.challenges(id):
		marks.add_child(_mark(id, challenge))
	# Tra il nome e il premio.
	var tag: Control = entry.get_node("%Tag")
	tag.add_sibling(marks)
	tag.get_parent().move_child(marks, tag.get_index())
	entry.tappable = true
	entry.tapped.connect(_show.bind(id))


func _mark(id: StringName, challenge: StringName) -> Mark:
	return Mark.new(Db.text("mappe.sfida.%s" % challenge), Maps.is_done(profile, id, challenge))


## La pagina di una mappa, o l'elenco con &"".
func _show(id: StringName) -> void:
	shown = id
	var is_list := id == &""
	%Title.text = Db.text("mappe.titolo") if is_list else map_name(id)
	%Note.visible = is_list
	%ListScroll.visible = is_list
	var is_this := not is_list and _is_running(id)
	%Start.visible = not is_list and not is_this
	%Continue.visible = is_this
	%Restart.visible = is_this
	if not is_list:
		_show_map(id)
	if is_this:
		%Continue.text = Db.text("mappe.riprendi") % [run.round, Nights.rounds(run.night)]
	_show_confirm(false)


func _show_map(id: StringName) -> void:
	%MapScroll.scroll_vertical = 0
	%Motto.text = Db.text("mappe.%s.motto" % id)
	var night := Maps.number(id)
	%Rules.text = "\n".join(Play.rule_lines(night))
	%Bosses.show_bosses(Nights.bosses(night), Nights.together(night))
	for row in %Challenges.get_children():
		%Challenges.remove_child(row)
		row.queue_free()
	for challenge in Maps.challenges(id):
		_add_challenge(id, challenge)
	_show_prize(id)


func _add_challenge(id: StringName, challenge: StringName) -> void:
	var row := HBoxContainer.new()
	row.name = String(challenge)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", MARKS_GAP_PX)
	var mark := _mark(id, challenge)
	mark.name = "Mark"
	mark.size_flags_vertical = SIZE_SHRINK_BEGIN
	row.add_child(mark)
	var label := Label.new()
	label.text = Db.text("mappe.sfida.%s" % challenge)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_constant_override("line_spacing", -2)
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(label)
	%Challenges.add_child(row)


func _show_prize(id: StringName) -> void:
	for old in %Prize.get_children():
		%Prize.remove_child(old)
		old.queue_free()
	var prize := Maps.prize(id)
	var won := Maps.is_won(profile, id)
	var entry: Entry = ENTRY.instantiate()
	%Prize.add_child(entry)
	entry.setup(load("res://art/icona_%s.png" % prize),
			Db.text("mappe.premio.vinto") % _prize_name(prize) if won else _prize_name(prize))
	entry.add_line(_prize_effect(prize), &"")
	entry.add_line(Db.text("mappe.premio.nota.vinto" if won else "mappe.premio.nota"))


func _ask() -> void:
	if run.is_empty():
		map_requested.emit(shown)
		return
	var is_this := _is_running(shown)
	%ConfirmTitle.text = Db.text("mappe.conferma.stessa" if is_this else "mappe.conferma.altra")
	%ConfirmNote.text = Db.text("mappe.conferma.nota") % [map_name(Maps.id_of(run.night)), run.round]
	%Yes.text = Db.text("mappe.ricomincia" if is_this else "mappe.comincia")
	_show_confirm(true)


## La domanda prende il posto della pagina.
func _show_confirm(asking: bool) -> void:
	%Confirm.visible = asking
	%Buttons.visible = not asking
	%Motto.visible = shown != &"" and not asking
	%MapScroll.visible = shown != &"" and not asking
	page_changed.emit()
