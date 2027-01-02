class_name UnlocksScreen
extends Control
## Ciò che si è appena aperto, vedi Campaign.unlocks(): un disegno, il nome e dove trovarlo. Si dice una volta sola.
## Chi lo usa imposta `unlocks` prima di aggiungerlo.

signal closed

const FONT: Font = preload("res://ui/caratteri/titoli.res")
const PICTURE_PX := Vector2(66.0, 100.0)
## Quante volte è più grande che sulla scala la porta dell'Esperto.
const DOOR_TIMES := 2.0

var unlocks: Array[StringName] = []


func _ready() -> void:
	%Title.text = Db.text("sbloccato.titolo")
	%Close.text = Db.text("sbloccato.chiudi")
	%Close.pressed.connect(closed.emit)
	for id in unlocks:
		if id == Campaign.EXPERT:
			_add(_door(), Db.text("campagna.esperto"), Db.text("sbloccato.esperto"))
		else:
			_add(_portrait(id), Db.text("personaggi.%s.nome" % id), Db.text("sbloccato.eroe"))


func _add(picture: Control, title: String, note: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	picture.custom_minimum_size = PICTURE_PX
	row.add_child(picture)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(texts)
	for line: String in [title, note]:
		var label := Label.new()
		label.text = line
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texts.add_child(label)
	var name_label: Label = texts.get_child(0)
	name_label.theme_type_variation = &"Warm"
	name_label.add_theme_font_override("font", FONT)
	name_label.add_theme_font_size_override("font_size", 32)
	%List.add_child(row)


func _portrait(id: StringName) -> Control:
	var portrait := TextureRect.new()
	portrait.texture = Looks.portrait(id)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return portrait


## La stessa porta che si trova sulla scala.
func _door() -> Control:
	var door := Control.new()
	door.draw.connect(func() -> void:
		var width := SkullDoor.DOOR[0].length() * SkullDoor.PIXEL
		door.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * DOOR_TIMES)
		SkullDoor.draw(door, Vector2(floorf((door.size.x / DOOR_TIMES - width) / 2.0), door.size.y / DOOR_TIMES), false))
	return door
