class_name ArtifactOffer
extends VBoxContainer
## Gli artefatti lasciati dal mare, al posto dei comandi: sopra si vedono ancora gli occhi della prima ondata. Un
## tocco seleziona, il pulsante conferma. L'ultima riga tiene quello che si ha, o rinuncia.

## &"" se non se ne prende nessuno.
signal chosen(id: StringName)

const ENTRY: PackedScene = preload("res://ui/entry.tscn")

## Quanto è alto almeno un riquadro: anche "Lascia perdere" si deve toccare bene.
const ENTRY_PX := 58.0

## Id dell'artefatto, o &"" per tenere il proprio → il suo riquadro.
var entries: Dictionary[StringName, Entry] = {}

var _selected := &""
## Ciò che si riceve lasciandoli tutti, vuoto per chi ne ha già uno.
var _gift := ""


func _ready() -> void:
	%Title.text = Db.text("offerta.titolo")
	%Guide.text = Db.text("offerta.guida")
	%Confirm.pressed.connect(func() -> void: chosen.emit(_selected))


func show_state(s: RunState) -> void:
	for entry: Entry in entries.values():
		entry.free()
	entries.clear()
	_gift = ""
	for id in s.offered_artifacts:
		_add_entry(id, id, _name(id), Db.text("artefatti.%s.effetto" % id))
	if s.artifact == &"":
		_gift = _gift_text(s)
		_add_entry(&"", &"", Db.text("offerta.lascia"), _gift)
	else:
		_add_entry(&"", s.artifact, Db.text("offerta.tieni") % _name(s.artifact), Db.text("artefatti.%s.effetto" % s.artifact))
	%Confirm.text = Db.text("offerta.scegli")
	%Confirm.disabled = true


## `icon` è l'artefatto da disegnare, &"" se nessuno.
func _add_entry(id: StringName, icon: StringName, title: String, effect: String) -> void:
	var entry: Entry = ENTRY.instantiate()
	entry.custom_minimum_size.y = ENTRY_PX
	%List.add_child(entry)
	entry.setup(load("res://art/icona_%s.png" % icon) if icon != &"" else null, title)
	entry.add_line(effect)
	entry.tappable = true
	entry.tapped.connect(_select.bind(id, title))
	entries[id] = entry


func _select(id: StringName, title: String) -> void:
	_selected = id
	for other in entries:
		entries[other].mark(other == id)
	%Confirm.disabled = false
	if id != &"":
		%Confirm.text = Db.text("offerta.prendi") % title
	else:
		%Confirm.text = Db.text("offerta.conferma.lascia") % _gift if _gift != "" else Db.text("offerta.conferma.tieni")


## Della salute si dice quanta ne entra davvero, come si vedrà sulla barra.
static func _gift_text(s: RunState) -> String:
	var gift := Artifacts.left_gift(s)
	var amount: int = gift.amount
	if gift.loot == &"salute":
		amount = Hud.shown(minf(s.max_hp(), s.hp + amount)) - Hud.shown(s.hp)
	return Db.text("gioco.guadagno.%s" % gift.loot) % amount


static func _name(id: StringName) -> String:
	return Db.text("artefatti.%s.nome" % id)
