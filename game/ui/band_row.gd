class_name BandRow
extends PanelContainer
## Una fascia della luce scelta: se è accesa, quanto è forte e a chi serve. Spenta è attenuata, e dice
## cosa si perde. Il riquadro è sempre alto uguale.

const UNLIT_ALPHA := 0.72

## La fascia mostrata, una di Bands.ALL, o il buio.
var band := &""


func show_state(s: RunState) -> void:
	var is_dark := band == Bands.DARK
	var on := is_dark or band in Bands.lit_in(s.light_mode)
	var name_text := Db.text("fascia.%s" % band)
	theme_type_variation = &"LitBand" if on and not is_dark else &"DarkBand"
	%Name.text = Db.text("gioco.fascia") % [name_text, Db.number(s.light_strength())] if on \
			else Db.text("gioco.fascia.spenta") % name_text
	%Name.theme_type_variation = &"Warm" if on else &""
	for part: Control in [%Name, %Who]:
		part.modulate.a = 1.0 if on else UNLIT_ALPHA
	var lines := _who(s, on)
	for i in %Who.get_child_count():
		var label: Label = %Who.get_child(i)
		label.visible = i < lines.size()
		label.text = lines[i] if label.visible else ""


## Chi usa la fascia: prima chi ci sta di casa, poi chi ci arriva con una carta.
func _who(s: RunState, on: bool) -> PackedStringArray:
	var lines := PackedStringArray()
	for own: bool in [true, false]:
		for id in s.char_order:
			# Dove un'altra fascia fa le veci del Centro, chi ci sta di casa si legge lì.
			if band == &"centro" and Bands.stand_in(s) != &"":
				continue
			if band in Abilities.home_bands(s, id) and own == (Db.character(id).fascia == band):
				lines.append(_line(s, id, on))
	return lines


func _line(s: RunState, id: StringName, on: bool) -> String:
	var name_text := Db.text("personaggi.%s.breve" % id)
	if id == s.active():
		if on:
			var kind := "combatte"
			# Quiete guarda sempre e solo la fascia di casa, anche se una carta gli dà il bonus in un'altra.
			if Db.character(id).crescita.id == &"quiete":
				kind = "quiete" if Db.character(id).fascia == band else "solo_danno"
			elif Db.character(id).crescita.id == &"silenzio":
				# La forza scritta accanto al nome della fascia vale per il danno: la sua barra va al contrario.
				return Db.text("gioco.fascia.silenzio") % [name_text, Db.number(Abilities.home_damage(s, band) * 100.0),
						Db.number(Abilities.silence_by_light(s))]
			return Db.text("gioco.fascia." + kind) % [name_text, Db.number(Abilities.home_damage(s, band) * 100.0)]
		# La stessa cosa che dice la scheda accanto alla crescita.
		var still := Abilities.is_bar_still(s, Bands.lit_in(s.light_mode))
		# Con la Lanterna rossa in mano la barra può ancora salire: dipende da chi gioca.
		if still and s.artifact == &"lanterna_rossa":
			return Db.text("gioco.fascia.combatte.lanterna") % name_text
		return Db.text("gioco.fascia.combatte.ferma" if still else "gioco.fascia.combatte.spenta") % name_text
	if Db.character(id).passiva.id == &"rattoppo" and Abilities.is_passive_on(s, id):
		return Db.text("gioco.fascia.rattoppo") % name_text
	return Db.text("gioco.fascia.aiuta" if Abilities.is_passive_on(s, id) else "gioco.fascia.aiuta.spenta") % [
			name_text, Db.text("scheda.%s.nome" % Db.character(id).passiva.id)]
