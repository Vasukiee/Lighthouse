class_name HeroTile
extends Button
## Una casella con un ritratto, nella scelta della squadra: un eroe da toccare o uno dei posti da riempire.

const EMPTY_ALPHA := 0.45


## `id` &"" lascia il posto vuoto. `caption` sta sopra il ritratto, `label` sotto; vuoti non occupano spazio.
func show_hero(id: StringName, caption: String, label: String, chosen: bool) -> void:
	theme_type_variation = &"ActiveCell" if chosen else &"TapCell"
	%Portrait.texture = null if id == &"" else load("res://art/%s.png" % id)
	for part: Array in [[%Caption, caption], [%Name, label]]:
		part[0].text = part[1]
		part[0].visible = part[1] != ""
	%Caption.theme_type_variation = &"Warm" if chosen else &"Small"


## Il numero nell'angolo del ritratto: in che posto è. "" se non è scelto.
func show_place(text: String) -> void:
	%Place.text = text
