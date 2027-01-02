class_name UpgradeButton
extends Button
## Un potenziamento da comprare, del faro o dell'eroe: livello, effetto di adesso e del livello dopo, costo.

## I campi dei potenziamenti del faro e dell'eroe che dicono quanto dà ogni livello.
const FIELDS := {
	&"mura": [&"salute"], &"riparazione": [&"salute"], &"lente": [&"raggio_m"],
	&"sale": [&"rallentamento"], &"riserva": [&"olio"],
}
const HERO_FIELDS := {
	&"pala_affilata": [&"bonus_danno"], &"fossa_profonda": [&"durata_s", &"nemici"], &"anime_inquiete": [&"per_morte"],
	&"sguardo_ardente": [&"bonus_danno"], &"pupilla_fissa": [&"per_colpo"], &"memoria": [&"quota_mantenuta"],
	&"lampada_rovente": [&"bonus_danno"], &"raggio_lungo": [&"nemici_extra", &"mezza_larghezza_m"],
	&"fuoco_vivo": [&"per_nemico"],
	&"bisturi_affilato": [&"bonus_danno"], &"filo_doppio": [&"ripara", &"tetto"], &"sangue_freddo": [&"al_secondo"],
	&"punta_dentata": [&"bonus_danno"], &"lenza_corta": [&"attesa_s"], &"mani_callose": [&"per_scatto"],
	&"orecchio_teso": [&"bonus_danno"], &"stoppino_bagnato": [&"attesa_s"], &"abitudine": [&"per_morte"],
}
## Questi si leggono in percentuale.
const SHARES: Array[StringName] = [&"rallentamento", &"bonus_danno", &"per_morte", &"per_colpo", &"per_nemico", &"al_secondo",
	&"per_scatto"]
const DISABLED_ALPHA := 0.6

var id: StringName
## Il livello scritto sul pulsante, -1 finché non c'è scritto nulla.
var level := -1

## Terzo occhio cambia quanto dà Memoria: anche allora i testi si riscrivono.
var _with_third_eye := false


func setup(new_id: StringName) -> void:
	id = new_id
	level = -1
	%Icon.texture = load("res://art/icona_%s.png" % id)
	%Title.text = Db.text(("potenziamenti_eroe.%s.nome" if _is_hero() else "potenziamenti.%s.nome") % id)


## I testi si riscrivono solo quando cambia ciò da cui dipendono.
func show_state(s: RunState) -> void:
	var third_eye := s.has_card(&"terzo_occhio")
	if level != s.upgrade_level(id) or _with_third_eye != third_eye:
		level = s.upgrade_level(id)
		_with_third_eye = third_eye
		_write_texts(s)
	enable(s.can_buy(id))


func enable(on: bool) -> void:
	if disabled != on:
		return
	disabled = not on
	%Content.modulate.a = 1.0 if on else DISABLED_ALPHA


func _write_texts(s: RunState) -> void:
	if not _is_sold(s):
		%Level.text = Db.text("gioco.non_in_vendita")
		%Cost.text = ""
		%Effect.text = ""
		return
	%Level.text = Db.text("gioco.livello") % [level, Db.HERO_COST_COUNT if _is_hero() else Db.COST_COUNT]
	# I potenziamenti del danno dicono la stessa cosa.
	var path := "gioco.danno" if HERO_FIELDS.get(id) == [&"bonus_danno"] else "gioco.%s" % id
	var cost := s.upgrade_cost(id)
	if cost < 0:
		%Cost.text = Db.text("gioco.massimo")
		%Effect.text = Db.text(path + ".massimo") % _amounts(s, level)
	else:
		%Cost.text = Db.text("gioco.costo.occhi" if _is_hero() else "gioco.costo") % cost
		%Effect.text = Db.text(path) % (_amounts(s, level) + _amounts(s, level + 1))


func _is_hero() -> bool:
	return id in HERO_FIELDS


## Falso per ciò che la notte non vende: il posto resta, spento.
func _is_sold(s: RunState) -> bool:
	return _is_hero() or id in Nights.upgrades(s.night)


## Cosa dà il potenziamento a un certo livello.
func _amounts(s: RunState, at_level: int) -> Array[String]:
	if id == &"memoria":
		# Con Terzo occhio e il tetto, sommare i livelli non direbbe quanto resta davvero.
		return [Db.number(Abilities.focus_kept_at(s, at_level) * 100.0)]
	var result: Array[String] = []
	var data := Db.hero_upgrade(id) if _is_hero() else Db.upgrade(id)
	for field: StringName in (HERO_FIELDS if _is_hero() else FIELDS)[id]:
		var total: float = data[field] * at_level
		if id == &"lente":
			total += Db.rules().luce.modi.larga.raggio_m
		result.append(Db.number(total * 100.0 if field in SHARES else total))
	return result
