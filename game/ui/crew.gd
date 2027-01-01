class_name Crew
extends HBoxContainer
## I personaggi della squadra, da uno a quattro, nell'ordine scelto, con le barre di crescita. Chi è attivo è
## in evidenza. Toccandone uno, su tutta la casella, si chiede la sua scheda.

signal opened(id: StringName)

const SUPPORT_ALPHA := 0.72
const ROWS := "Content/Rows"
## Oltre questo numero le caselle sono strette: ci sta il nome breve, senza ritratto.
const WIDE := 3

## Id → la sua casella.
var cells: Dictionary[StringName, Button] = {}
## Id → la crescita che si legge adesso.
var _shown: Dictionary[StringName, float] = {}
## Ciò da cui dipende tutto il resto delle caselle, vedi _key().
var _shown_key := []


func _ready() -> void:
	for cell: Button in get_children():
		cell.get_node("%s/Top/Texts/Open" % ROWS).text = Db.text("scheda.apri")
		cell.pressed.connect(func() -> void: opened.emit(cells.find_key(cell)))


func show_state(s: RunState) -> void:
	cells.clear()
	_shown.clear()
	_shown_key = _key(s)
	for i in get_child_count():
		var cell: Button = get_child(i)
		cell.visible = i < s.char_order.size()
		if not cell.visible:
			continue
		var id := s.char_order[i]
		cells[id] = cell
		_shown[id] = s.growth[id]
		var is_active := id == s.active()
		cell.theme_type_variation = &"ActiveCell" if is_active else &"TapCell"
		var rows := cell.get_node(ROWS)
		rows.get_node("Top/Portrait").texture = Looks.portrait(id)
		rows.get_node("Top/Portrait").visible = s.char_order.size() <= WIDE
		rows.get_node("Top/Texts/Name").text = short_name(id, s.char_order.size())
		# In una rivincita non cresce nessuno.
		rows.get_node("Growth").visible = not s.is_vigil()
		rows.get_node("Growth").value = s.growth[id]
		rows.get_node("Growth/Amount").text = growth_text(s, id)
		# La casella resta piena anche per chi aiuta: attenuata sembrerebbe un pulsante spento.
		for path: String in ["Top/Portrait", "Top/Texts/Name", "Growth"]:
			rows.get_node(path).modulate.a = 1.0 if is_active else SUPPORT_ALPHA


func _key(s: RunState) -> Array:
	return [s.char_order.duplicate(), s.active(), s.is_vigil()]


## Da chiamare a ogni fotogramma di un combattimento: lì di solito cambiano solo le barre, e si riscrive solo ciò che cambia.
func show_growth(s: RunState) -> void:
	if _key(s) != _shown_key:
		show_state(s)
		return
	for id in cells:
		if s.growth[id] != _shown[id]:
			_shown[id] = s.growth[id]
			var growth := cells[id].get_node(ROWS + "/Growth")
			growth.value = s.growth[id]
			growth.get_node("Amount").text = growth_text(s, id)


## Il nome che sta in una casella quando la squadra è di `count`.
static func short_name(id: StringName, count: int) -> String:
	return Db.text("personaggi.%s.%s" % [id, "nome" if count <= WIDE else "breve"])


## La barra di crescita a parole. Per difetto: 100% vuol dire piena davvero.
static func growth_text(s: RunState, id: StringName) -> String:
	return Db.text("gioco.%s" % Db.character(id).crescita.id) % floori(s.growth[id] * 100.0 + Combat.EPSILON)
