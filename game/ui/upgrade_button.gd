class_name UpgradeButton
extends Button
## Un potenziamento da comprare: livello, effetto di adesso e del livello dopo, costo.

## Il campo di potenziamenti.json che dice quanto dà ogni livello.
const FIELDS := {
	&"mura": &"salute", &"riparazione": &"salute", &"lente": &"raggio_m",
	&"sale": &"rallentamento", &"riserva": &"olio",
}
const DISABLED_ALPHA := 0.45

var id: StringName
## Il livello scritto sul pulsante.
var level := 0


func setup(new_id: StringName) -> void:
	id = new_id
	%Icon.texture = load("res://art/icona_%s.png" % id)
	%Title.text = Db.text("potenziamenti.%s.nome" % id)


func show_state(s: RunState) -> void:
	level = s.upgrades[id]
	var cost := s.upgrade_cost(id)
	%Level.text = Db.text("gioco.livello") % [level, Db.COST_COUNT]
	if cost < 0:
		%Cost.text = Db.text("gioco.massimo")
		%Effect.text = Db.text("gioco.%s.massimo" % id) % _amount(level)
	else:
		%Cost.text = Db.text("gioco.costo") % cost
		%Effect.text = Db.text("gioco.%s" % id) % [_amount(level), _amount(level + 1)]
	disabled = cost < 0 or cost > s.oil
	%Content.modulate.a = DISABLED_ALPHA if disabled else 1.0


## Cosa dà il potenziamento a un certo livello.
func _amount(at_level: int) -> String:
	var total: float = Db.upgrade(id)[FIELDS[id]] * at_level
	if id == &"lente":
		total += Db.rules().luce.regolabile_max_m
	elif id == &"sale":
		total *= 100.0
	return Db.number(total)
