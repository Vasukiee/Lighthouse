class_name ResultScreen
extends Control
## La fine della partita, o di una notte: fin dove si è arrivati e perché, sotto l'isola com'è rimasta. Chi la usa
## imposta `state`, `discoveries` e `achievements` prima di aggiungerla.
## Prima finisce la scena, se non è finita; poi l'isola sale e compare il resoconto. Un tocco salta tutto.

signal retry_requested
signal menu_requested
## Solo dopo una notte.
signal campaign_requested
## Solo dopo una notte vinta, se ce n'è un'altra.
signal next_requested
## Solo dopo una mappa.
signal maps_requested

const ENTRY: PackedScene = preload("res://ui/entry.tscn")
## Oltre questo numero di scoperte si dicono solo le prime due e quante sono le altre.
const MAX_NAMES := 3
const WARM_TITLE := Color(1, 0.941, 0.784)
const COLD_TITLE := Color(0.80, 0.86, 0.89)

const ARENA: PackedScene = preload("res://view/arena.tscn")
## Quanto ci mette l'isola a salire, e tutto il resoconto a comparire: le scritte affiorano nell'ultimo tratto, per
## non passare sopra il disegno.
const RISE_S := 0.55
const FADE_S := 0.45
const REVEAL_S := 0.8
## Se l'isola è già al suo posto il resoconto affiora e basta.
const QUICK_S := 0.3
## Appena aperta la schermata un tocco non salta nulla, e appena saltato non preme nulla.
const GUARD_S := 0.35
## L'isola sale a passi di un quadretto: a metà la terra sfarfallerebbe.
const STEP_PX := 2.0
## Quanto sta in alto il faro, dal bordo della schermata: meno se c'è molto da leggere.
const TOWER_Y := Vector2(54, 118)
## Dal faro a sotto la scogliera, e da lì in giù la pagina che copre il mare. All'alba il disegno arriva più in basso.
const CLIFF_PX := 138.0
const FADE_ABOVE_WON := 6.0
const FADE_ABOVE_LOST := 26.0
const FADE_PX := 34.0

var state: RunState
## Chi si è scoperto o conosciuto meglio in questa partita, nell'ordine del bestiario.
var discoveries: Array[StringName] = []
## Gli obiettivi riusciti in questa partita.
var achievements: Array[StringName] = []
## Solo dopo una mappa: le sfide riuscite adesso per la prima volta.
var fresh_challenges: Array[StringName] = []
## Vero se questa notte, persa senza scorta, adesso la permette: una riga lo dice a chi ricomincia sempre da qui.
var aid_available := false
## Il campo della partita appena finita, con la sua scena in `field.ending`. Senza, la schermata se ne fa uno.
## In ogni caso diventa suo.
var field: Arena
## Con meno lampi: vale per il campo che la schermata si fa da sola.
var gentle := false

## Dove sta il faro finché dura la scena, e dove lo vuole il resoconto, sullo schermo.
var _from := Vector2.ZERO
var _to_y := 0.0
## Vero se l'isola è al suo posto fin dall'inizio.
var _in_place := false
var _opened_s := 0.0
## Da quanto è finita la scena.
var _reveal_s := 0.0
var _guard_left := 0.0

@onready var _cover: Control = %Cover


func _ready() -> void:
	var won := state.phase == &"won"
	%Title.add_theme_color_override("font_color", WARM_TITLE if won else COLD_TITLE)
	var rounds := state.total_rounds()
	%Title.text = Db.text("gioco.vinta" if won else "gioco.persa")
	# Dopo l'ultima notte della campagna la riga è un'altra.
	var victory := "fine.vinta.ultima" if Expert.base(state.night) == Nights.total() else "fine.vinta"
	%Round.text = Db.text(victory) % rounds if won else Db.text("fine.round") % [state.round, rounds]
	%Aid.text = Db.text("fine.scorta")
	%Aid.visible = aid_available
	%Discoveries.text = _discoveries_line()
	%Discoveries.visible = not discoveries.is_empty()
	%AchievementsTitle.text = Db.text("fine.obiettivi")
	%AchievementsTitle.visible = not achievements.is_empty()
	%Achievements.visible = not achievements.is_empty()
	for id in achievements:
		var cell: HBoxContainer = %Achievement.duplicate()
		cell.get_node("Icon").texture = load("res://art/icona_%s.png" % id)
		cell.get_node("Name").text = Db.text("obiettivi.%s.nome" % id)
		cell.visible = true
		%Achievements.add_child(cell)
	_show_challenges()
	%DamageTitle.text = Db.text("fine.danno")
	%EnemyTitle.text = Db.text("fine.nemico")
	%CardsTitle.text = Db.text("fine.carte" if state.artifact == &"" else "fine.carte.artefatto")
	_show_buttons(won)
	_show_damage()
	_show_enemy()
	if state.artifact != &"":
		_add_entry(state.artifact, Db.text("artefatti.%s.nome" % state.artifact), Db.text("fine.artefatto"),
				Db.text("artefatti.%s.effetto" % state.artifact))
	for id: StringName in state.stats.cards_taken:
		_add_entry(id, Db.text("carte.%s.nome" % id), "", Db.card_effect(id))
	_take_field()
	_connect_layout()
	_place()


func _process(delta: float) -> void:
	advance(delta)


## Fa scorrere la scena, poi la comparsa. Lo chiama _process(): si può anche dare a mano.
func advance(delta: float) -> void:
	_opened_s += delta
	field.advance(delta)
	field.ending.advance(delta)
	if is_shown():
		_guard_left -= delta
	elif field.ending.done:
		_reveal_s += delta
	_show_reveal()


## Vero quando il resoconto si vede tutto.
func is_shown() -> bool:
	return field.ending.done and _reveal_s >= _reveal_length()


## Va subito al resoconto. Per un attimo non si tocca nulla: sotto il dito è comparso un pulsante.
func skip() -> void:
	if is_shown():
		return
	field.ending.finish()
	_reveal_s = _reveal_length()
	_guard_left = GUARD_S
	_show_reveal()


func _reveal_length() -> float:
	return QUICK_S if _in_place else REVEAL_S


## Il campo sta dietro a tutto. Quello della partita resta dov'era: la scena continua da lì.
func _take_field() -> void:
	if field == null:
		field = ARENA.instantiate()
		add_child(field)
		Ending.still(field, state, gentle)
		_in_place = field.ending.done
		_center_field()
	else:
		_from = field.global_position if field.is_inside_tree() else field.position
		if field.get_parent() != null:
			field.get_parent().remove_child(field)
		add_child(field)
	move_child(field, 0)
	field.set_process(false)
	field.global_position = _from


## Le righe vanno a capo quando la larghezza è decisa: ogni volta che cambia qualcosa si rifà il conto.
func _connect_layout() -> void:
	var bar: VScrollBar = %Scroll.get_v_scroll_bar()
	item_rect_changed.connect(_place)
	%Column.minimum_size_changed.connect(_place)
	%Rows.minimum_size_changed.connect(_place)
	%Scroll.item_rect_changed.connect(_show_shades)
	bar.changed.connect(_show_shades)
	bar.value_changed.connect(_show_shades.unbind(1))
	get_viewport().size_changed.connect(_on_screen_resized)
	_cover.gui_input.connect(_on_cover_input)


func _on_screen_resized() -> void:
	_center_field()
	_place()


## Il centro dello schermo, su un pixel intero.
func _center_field() -> void:
	_from = (get_viewport_rect().size / 2.0).floor()


## Decide quanto sale l'isola: dipende da quanto c'è da leggere. Il campo e la pagina scura coprono tutto lo
## schermo, anche fuori dall'area sicura.
func _place() -> void:
	var column: Control = %Column
	var picture: Control = %Picture
	var page: MarginContainer = column.get_parent()
	var others: float = column.get_combined_minimum_size().y - picture.get_combined_minimum_size().y \
			- %Scroll.get_combined_minimum_size().y + %Rows.get_combined_minimum_size().y
	var free := size.y - page.get_theme_constant("margin_top") - page.get_theme_constant("margin_bottom") - others
	# Per difetto: un pixel di troppo e comparirebbe la barra che scorre.
	var tower_y := STEP_PX * floorf(clampf(free - CLIFF_PX - STEP_PX, TOWER_Y.x, TOWER_Y.y) / STEP_PX)
	picture.custom_minimum_size.y = tower_y + CLIFF_PX + STEP_PX
	_to_y = global_position.y + tower_y
	var screen := get_viewport_rect()
	for whole: Control in [%PageFade, _cover]:
		whole.global_position = screen.position
		whole.size = screen.size
	var from_px := _to_y + CLIFF_PX - (FADE_ABOVE_WON if state.phase == &"won" else FADE_ABOVE_LOST)
	%PageFade.material.set_shader_parameter("from_px", from_px)
	%PageFade.material.set_shader_parameter("to_px", from_px + FADE_PX)
	_show_reveal()


func _show_reveal() -> void:
	var length := _reveal_length()
	var risen := 1.0 if _in_place else smoothstep(0.0, RISE_S, _reveal_s)
	var steps := roundf((_from.y - _to_y) * risen / STEP_PX)
	field.global_position = Vector2(_from.x, _from.y - STEP_PX * steps)
	%Recap.modulate.a = smoothstep(maxf(0.0, length - FADE_S), length, _reveal_s)
	_cover.visible = not is_shown() or _guard_left > 0.0


## Il mouse basta: sul telefono lo simula il dito.
func _on_cover_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed \
			and _opened_s >= GUARD_S:
		skip()


## In cima e in fondo a ciò che scorre il testo sfuma, finché da quella parte ce n'è ancora.
func _show_shades() -> void:
	var scroll: ScrollContainer = %Scroll
	var bar := scroll.get_v_scroll_bar()
	var place := scroll.get_global_rect()
	%ShadeAbove.visible = bar.value > 1.0
	%ShadeBelow.visible = bar.value + bar.page < bar.max_value - 1.0
	for shade: TextureRect in [%ShadeAbove, %ShadeBelow]:
		shade.size = Vector2(place.size.x - bar.size.x - scroll.get_theme_constant("scrollbar_h_separation"),
				shade.texture.get_height())
		shade.global_position = place.position
	%ShadeBelow.global_position.y = place.end.y - %ShadeBelow.size.y


func _show_buttons(won: bool) -> void:
	var is_night := state.is_night()
	var is_map := state.is_map()
	%Menu.text = Db.text("fine.menu")
	%Campaign.text = Db.text("campagna.torna")
	%Retry.text = Db.text("fine.nuova" if won and state.night == 0 else "fine.riprova")
	%Next.text = Db.text("campagna.successiva")
	%Maps.text = Db.text("mappe.torna")
	%Menu.visible = not is_night and not is_map
	%Maps.visible = is_map
	%Campaign.visible = is_night
	%Retry.visible = not (is_night and won)
	%Next.visible = is_night and won and Expert.base(state.night) < Nights.count()
	if not (%Retry.visible or %Next.visible):
		%Campaign.theme_type_variation = &"Primary"
	%Menu.pressed.connect(menu_requested.emit)
	%Maps.pressed.connect(maps_requested.emit)
	%Campaign.pressed.connect(campaign_requested.emit)
	%Retry.pressed.connect(retry_requested.emit)
	%Next.pressed.connect(next_requested.emit)


## Le sfide della mappa riuscite in questa partita, con un segno su quelle nuove, e il premio se è la prima vittoria.
func _show_challenges() -> void:
	var done: Array[StringName] = []
	if state.is_map():
		done = Maps.challenges(Maps.id_of(state.night)).filter(func(challenge: StringName) -> bool:
			return Maps.progress(state, challenge).state == Maps.DONE)
	%ChallengesTitle.text = Db.text("mappe.fine.sfide")
	%ChallengesTitle.visible = not done.is_empty()
	%Challenges.visible = not done.is_empty()
	for challenge in done:
		var is_new := challenge in fresh_challenges
		var line := Label.new()
		line.text = Db.text("mappe.sfida.%s" % challenge)
		if is_new:
			line.text = Db.text("mappe.fine.nuova") % line.text
			line.theme_type_variation = &"Warm"
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		%Challenges.add_child(line)
	%Prize.visible = state.is_map() and &"vinci" in fresh_challenges
	if %Prize.visible:
		var id := Maps.prize(Maps.id_of(state.night))
		var title := Db.text(("carte.%s.nome" if id in Db.ids(&"carte") else "artefatti.%s.nome") % id)
		%Prize.setup(load("res://art/icona_%s.png" % id), title)
		%Prize.add_line(Db.text("mappe.fine.premio") % title)


func _add_entry(id: StringName, title: String, tag: String, effect: String) -> void:
	var entry: Entry = ENTRY.instantiate()
	%Cards.add_child(entry)
	entry.setup(load("res://art/icona_%s.png" % id), title, tag)
	entry.add_line(effect)


## Le parti in percentuali intere, che insieme fanno 100. Tutte 0 se il totale è 0.
static func percentages(amounts: Array[float]) -> Array[int]:
	var total: float = amounts.reduce(func(sum: float, amount: float) -> float: return sum + amount, 0.0)
	var result: Array[int] = []
	for amount in amounts:
		result.append(floori(100.0 * amount / total) if total > 0.0 else 0)
	if total <= 0.0:
		return result
	# Ciò che avanza va a chi ha perso di più arrotondando.
	var by_rest: Array = range(amounts.size())
	by_rest.sort_custom(func(a: int, b: int) -> bool:
		return fposmod(100.0 * amounts[a] / total, 1.0) > fposmod(100.0 * amounts[b] / total, 1.0))
	var missing: int = 100 - result.reduce(func(sum: int, part: int) -> int: return sum + part, 0)
	for i in missing:
		result[by_rest[i]] += 1
	return result


func _discoveries_line() -> String:
	if discoveries.is_empty():
		return ""
	# Un nome di più parole non si spezza tra una riga e l'altra.
	var names := discoveries.map(func(id: StringName) -> String:
		return Db.text(Db.creature_path(id) + ".nome").replace(" ", "\u00a0"))
	var list := ", ".join(names)
	if names.size() > MAX_NAMES:
		list = Db.text("fine.bestiario.altre") % [names[0], names[1], names.size() - 2]
	return Db.text("fine.bestiario") % list


func _show_damage() -> void:
	var amounts: Array[float] = []
	for id in state.char_order:
		amounts.append(state.stats.damage_by_char.get(id, 0.0))
	var parts := percentages(amounts)
	for i in %Damage.get_child_count():
		var row: Control = %Damage.get_child(i)
		row.visible = i < parts.size()
		if not row.visible:
			continue
		row.get_node("Portrait").texture = Looks.portrait(state.char_order[i])
		row.get_node("Name").text = Db.text("personaggi.%s.nome" % state.char_order[i])
		row.get_node("Bar").value = parts[i]
		row.get_node("Amount").text = Db.text("fine.percento") % parts[i]


func _show_enemy() -> void:
	var taken: Dictionary = state.stats.damage_to_tower_by_enemy
	var entry: Entry = %Enemy
	if taken.is_empty():
		entry.setup(null, Db.text("fine.nessuno"))
		return
	var amounts: Array[float] = []
	for kind: StringName in taken:
		amounts.append(taken[kind])
	var worst := amounts.find(amounts.max())
	var worst_kind: StringName = taken.keys()[worst]
	entry.setup(EnemyView.eyes_texture(worst_kind), Db.text(Db.creature_path(worst_kind) + ".nome"),
			Db.text("fine.nemico.quota") % percentages(amounts)[worst])
