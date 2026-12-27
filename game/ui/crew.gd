class_name Crew
extends HBoxContainer
## I tre personaggi nell'ordine scelto, con le barre di crescita. Chi è attivo è in evidenza.

const SUPPORT_ALPHA := 0.6

## Id → la sua casella.
var cells: Dictionary[StringName, PanelContainer] = {}


func show_state(s: RunState) -> void:
	cells.clear()
	for i in s.char_order.size():
		var id := s.char_order[i]
		var cell: PanelContainer = get_child(i)
		cells[id] = cell
		var is_active := id == s.active()
		cell.theme_type_variation = &"Active" if is_active else &"Cell"
		cell.modulate.a = 1.0 if is_active else SUPPORT_ALPHA
		cell.get_node("Rows/Top/Portrait").texture = load("res://art/%s.png" % id)
		cell.get_node("Rows/Top/Name").text = Db.text("personaggi.%s.nome" % id)
		cell.get_node("Rows/Growth").value = s.growth[id]
		# Per difetto: 100% vuol dire piena davvero.
		cell.get_node("Rows/Growth/Amount").text = Db.text("gioco.%s" % Db.character(id).crescita.id) \
				% floori(s.growth[id] * 100.0 + Combat.EPSILON)
