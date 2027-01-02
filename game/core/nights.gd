class_name Nights
extends RefCounted
## Le notti della campagna, da 1 in su: quanto durano, chi ci combatte e cosa cambia. Le descrive notti.json.
## La notte 0 è la partita libera, che non ha niente di suo.


## Quante notti si possono giocare.
static func count() -> int:
	return Db.night_count()


## Quante ne avrà la campagna intera.
static func total() -> int:
	return Db.rules().campagna.notti


## Un boss chiude ogni blocco di round.
static func rounds(night: int) -> int:
	var rules: Dictionary = Db.rules().partita
	return rules.round_totali if night == 0 else bosses(night).size() * rules.round_per_blocco


## Quanti eroi si portano: uno per blocco di round.
@warning_ignore("integer_division")
static func places(night: int) -> int:
	return rounds(night) / Db.rules().partita.round_per_blocco


## Gli eroi tra cui si sceglie la squadra.
static func heroes(night: int) -> Array[StringName]:
	return Db.ids(&"personaggi") if night == 0 else Db.night(night).eroi


## Tutte le squadre permesse. Lo stesso gruppo in un altro ordine è un'altra squadra.
static func teams(night: int) -> Array[Array]:
	return _arrangements(heroes(night), places(night)).filter(is_team.bind(night))


## Quelli che devono esserci per forza. Vuoto se si sceglie tra tutti.
static func required(night: int) -> Array[StringName]:
	return _list(night, "obbligati")


## Vero se `ids` è una squadra: gli eroi giusti di numero, ognuno una volta sola, con quelli obbligati. Con i turni
## decisi ce n'è una sola.
static func is_team(ids: Array[StringName], night: int) -> bool:
	var turns: Variant = rule(night, &"turni_decisi")
	if turns != null:
		return ids == turns
	if not required(night).all(func(id: StringName) -> bool: return id in ids):
		return false
	return ids.size() == places(night) and ids.all(func(id: StringName) -> bool:
		return id in heroes(night) and ids.count(id) == 1)


## I boss nell'ordine in cui arrivano, uno per blocco. Vuoto per la partita libera: li mescola il seme.
static func bosses(night: int) -> Array[StringName]:
	return [] as Array[StringName] if night == 0 else Db.night(night).boss


## Quelli che nell'ultimo round arrivano insieme al boss del blocco. Vuoto se quello è solo.
static func together(night: int) -> Array[StringName]:
	return _list(night, "insieme")


## Le luci che si possono scegliere, dalla più stretta alla più larga.
static func light_modes(night: int) -> Array[StringName]:
	var fixed: Variant = rule(night, &"luce_fissa")
	return Db.LIGHT_MODES.filter(func(mode: StringName) -> bool: return fixed == null or mode in fixed)


## Vero se una delle luci che si possono scegliere accende questa fascia. Il buio c'è sempre.
static func can_light(night: int, band: StringName) -> bool:
	return band == Bands.DARK or light_modes(night).any(func(mode: StringName) -> bool: return band in Bands.lit_in(mode))


## I potenziamenti del faro in vendita: non quello vietato, né quelli che non farebbero nulla. La Riserva agisce
## sull'olio di fine round, la Lente sulla sola Larga.
static func upgrades(night: int) -> Array[StringName]:
	return Db.ids(&"potenziamenti").filter(func(id: StringName) -> bool:
		match id:
			&"mura":
				return rule(night, &"niente_mura") == null
			&"riserva":
				return rule(night, &"dispensa") == null
			&"lente":
				return &"larga" in light_modes(night)
		return true)


## Quanto sono forti i nemici comuni in quel round, contato in round della partita libera. Una notte va da `da`, al
## primo, fino a `a`, all'ultimo, sempre con lo stesso passo.
static func enemy_level(night: int, number: int) -> float:
	if night == 0:
		return number
	var entry := Db.night(night)
	return entry.da + (entry.a - entry.da) * (number - 1) / float(rounds(night) - 1)


## Quanto cresce la salute dei nemici comuni a ogni round. Nella partita libera dipende anche dalla squadra, vedi SeaMood.
static func health_growth(s: RunState) -> float:
	var usual: float = Db.rules().nemici.crescita_salute[growth_key(s.night)]
	return SeaMood.growth(s, usual) if s.kind() == RunState.Kind.FREE else usual


## Quale crescita dei nemici vale, tra quelle scritte nelle regole: nella partita libera sono meno e più robusti.
static func growth_key(night: int) -> String:
	return "libera" if night == 0 else "campagna"


## La difficoltà da mostrare, da 1 a 5. 0 per la partita libera.
static func moons(night: int) -> int:
	return 0 if night == 0 else Db.night(night).lune


## Il valore di una regola speciale, `missing` se la notte non ce l'ha.
static func rule(night: int, id: StringName, missing: Variant = null) -> Variant:
	return missing if night == 0 else Db.night(night).regole.get(id, missing)


static func rule_ids(night: int) -> Array[StringName]:
	var result: Array[StringName] = []
	if night != 0:
		result.assign(Db.night(night).regole.keys())
	return result


## Un elenco facoltativo di una notte.
static func _list(night: int, field: String) -> Array[StringName]:
	var none: Array[StringName] = []
	return none if night == 0 else Db.night(night).get(field, none)


## Tutti i modi di metterne in fila `size`, sempre nella stessa sequenza.
static func _arrangements(ids: Array[StringName], size: int) -> Array[Array]:
	if size == 0:
		return [[] as Array[StringName]]
	var result: Array[Array] = []
	for id in ids:
		var others: Array[StringName] = ids.filter(func(other: StringName) -> bool: return other != id)
		for rest: Array[StringName] in _arrangements(others, size - 1):
			var whole: Array[StringName] = [id]
			whole.append_array(rest)
			result.append(whole)
	return result
