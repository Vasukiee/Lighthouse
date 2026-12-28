class_name Crew
extends HBoxContainer
## I tre personaggi nell'ordine scelto, con le barre di crescita. Chi è attivo è in evidenza.
## Toccandone uno, su tutta la casella, si chiede la sua scheda.

signal opened(id: StringName)

const SUPPORT_ALPHA := 0.6
const ROWS := "Content/Rows"

## Id → la sua casella.
var cells: Dictionary[StringName, Button] = {}


func _ready() -> void:
	for cell: Button in get_children():
		cell.get_node("%s/Top/Texts/Open" % ROWS).text = Db.text("scheda.apri")
		cell.pressed.connect(func() -> void: opened.emit(cells.find_key(cell)))


func show_state(s: RunState) -> void:
	cells.clear()
	for i in s.char_order.size():
		var id := s.char_order[i]
		var cell: Button = get_child(i)
		cells[id] = cell
		var is_active := id == s.active()
		cell.theme_type_variation = &"ActiveCell" if is_active else &"TapCell"
		var rows := cell.get_node(ROWS)
		rows.get_node("Top/Portrait").texture = load("res://art/%s.png" % id)
		rows.get_node("Top/Texts/Name").text = Db.text("personaggi.%s.nome" % id)
		rows.get_node("Growth").value = s.growth[id]
		rows.get_node("Growth/Amount").text = growth_text(s, id)
		# La casella resta piena anche per chi aiuta: attenuata sembrerebbe un pulsante spento.
		for path: String in ["Top/Portrait", "Top/Texts/Name", "Growth"]:
			rows.get_node(path).modulate.a = 1.0 if is_active else SUPPORT_ALPHA


## La barra di crescita a parole. Per difetto: 100% vuol dire piena davvero.
static func growth_text(s: RunState, id: StringName) -> String:
	return Db.text("gioco.%s" % Db.character(id).crescita.id) % floori(s.growth[id] * 100.0 + Combat.EPSILON)
