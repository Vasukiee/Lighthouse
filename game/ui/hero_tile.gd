class_name HeroTile
extends Button
## Una casella con un ritratto, nella scelta della squadra: un eroe da toccare o uno dei posti da riempire.

const EMPTY_ALPHA := 0.45
const SMALL_FONT: Font = preload("res://ui/caratteri/piccolo.res")
const SMALL_FONT_PX := 12
## Quanto resta del fondo di un posto pieno quando dietro c'è qualcosa da vedere. Di uno vuoto, niente.
const THIN_ALPHA := 0.25
const STATES: Array[StringName] = [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]

## Lascia vedere che cosa c'è dietro: restano il bordo e il ritratto.
var see_through := false


## `id` &"" lascia il posto vuoto. `caption` sta sopra il ritratto, `label` sotto; vuoti non occupano spazio.
func show_hero(id: StringName, caption: String, label: String, chosen: bool) -> void:
	theme_type_variation = &"ActiveCell" if chosen else &"TapCell"
	%Portrait.texture = null if id == &"" else Looks.portrait(id)
	for part: Array in [[%Caption, caption], [%Name, label]]:
		part[0].text = part[1]
		part[0].visible = part[1] != ""
	%Caption.theme_type_variation = &"Warm" if chosen else &"Small"
	if see_through:
		_thin_out(THIN_ALPHA if chosen else 0.0)


func _thin_out(alpha: float) -> void:
	for state in STATES:
		remove_theme_stylebox_override(state)
		var box := get_theme_stylebox(state).duplicate() as StyleBoxFlat
		if box != null:
			box.bg_color.a = alpha
			add_theme_stylebox_override(state, box)


## La sagoma di chi non si può ancora scegliere.
func show_shadow(id: StringName, label: String) -> void:
	show_hero(id, "", label, false)
	%Portrait.self_modulate = Color(0.0, 0.0, 0.0, EMPTY_ALPHA)


## In una fila stretta i nomi si scrivono più piccoli.
func shrink() -> void:
	%Name.add_theme_font_override(&"font", SMALL_FONT)
	%Name.add_theme_font_size_override(&"font_size", SMALL_FONT_PX)


## Il numero nell'angolo del ritratto: in che posto è. "" se non è scelto.
func show_place(text: String) -> void:
	%Place.text = text
