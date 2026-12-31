class_name WaveRow
extends HBoxContainer
## Le due ondate tra cui si sceglie in preparazione: di ognuna gli occhi che si vedranno, quanti sono, e il nome di chi li
## porta quando si sa. La pesante ha il titolo più grosso. Dice cosa vuole il giocatore, non cambia la partita.

signal chosen(heavy: bool)

## L'ondata scelta adesso.
var _heavy := false


func _ready() -> void:
	%Light.get_node("Title").text = Db.text("mappe.onda.leggera")
	%Heavy.get_node("Title").text = Db.text("mappe.onda.pesante")
	for button: Button in [%Light, %Heavy]:
		button.toggled.connect(button.get_node("Mark/Fill").set_visible)
	%Light.pressed.connect(_choose.bind(false))
	%Heavy.pressed.connect(_choose.bind(true))


func show_state(s: RunState) -> void:
	_heavy = s.map.heavy
	(%Heavy if _heavy else %Light).button_pressed = true
	var waves := RoundGen.waves(s)
	_show_wave(%Light, waves[0])
	_show_wave(%Heavy, waves[1])


func _show_wave(button: Button, wave: Array) -> void:
	var cells := button.get_node("Creatures").get_children()
	for i in cells.size():
		cells[i].visible = i < wave.size()
		if not cells[i].visible:
			continue
		var entry: Dictionary = wave[i]
		cells[i].get_node("Top/Eyes").texture = EnemyView.eyes_texture(entry.eyes)
		cells[i].get_node("Top/Count").text = Db.text("mappe.onda.quanti") % entry.count
		cells[i].get_node("Name").text = short_name(entry.kind)


## Il nome che sta sotto gli occhi: solo la prima parola, "Granchio" per il Granchio campanaro.
static func short_name(kind: StringName) -> String:
	return Db.text("mappe.onda.ignoto") if kind == &"" else Db.text(Db.creature_path(kind) + ".nome").get_slice(" ", 0)


func _choose(heavy: bool) -> void:
	if heavy != _heavy:
		chosen.emit(heavy)
