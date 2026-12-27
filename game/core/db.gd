class_name Db
extends RefCounted
## Legge e verifica i dati di gioco (res://data/*.json).
## Tutto ciò che restituisce è in sola lettura. Le percentuali sono frazioni: 0.3 = 30%.

const DATA_DIR := "res://data"
const KINDS: Array[StringName] = [&"personaggi", &"nemici", &"boss", &"potenziamenti", &"carte"]
const COST_COUNT := 5
## Quanti personaggi riguarda ogni tipo di carta.
const CARD_MEMBERS := {&"personaggio": 1, &"sincronia": 2, &"patto": 0}

## JSON legge ogni numero come float: questi campi tornano int, tutti gli altri restano float.
const INT_FIELDS: Array[String] = [
	"salute", "danno", "danno_minimo", "corazza", "costi", "olio", "recupero", "iniziale", "fine_round",
	"round_totali", "round_per_blocco", "round_senza_olio", "dal_round", "dal_colpo", "peso", "numero",
	"nemici", "nemici_extra", "figli", "gruppi", "tipi_max", "nuovi_max", "colpi_di_seguito",
	"colpi_fissare", "ogni_uccisi",
]
## Campi che contengono id o nomi fissi: diventano StringName.
const NAME_FIELDS: Array[String] = ["id", "tipo", "di", "figlio", "bersaglio", "forma", "dimensione", "movimento"]

const CREATURE_FIELDS: Array[String] = [
	"salute", "velocita", "danno", "intervallo_s", "olio", "occhi",
]
const REQUIRED := {
	&"personaggi": ["danno", "colpi_s", "bersaglio", "abilita", "crescita", "passiva"],
	&"nemici": CREATURE_FIELDS,
	&"boss": CREATURE_FIELDS,
	&"potenziamenti": ["costi"],
	&"carte": ["tipo", "di"],
}
const EYE_FIELDS: Array[String] = ["colore", "forma", "numero", "dimensione", "movimento"]
## Servono solo ai nemici estratti nei round, non a quelli generati da altri.
const DRAWN_FIELDS: Array[String] = ["dal_round", "peso", "limitato"]
const RULE_SECTIONS: Array[String] = [
	"partita", "faro", "olio", "luce", "crescita", "limiti", "nemici", "boss", "composizione", "marea",
]
const TEXTS := {
	&"personaggi": ["nome", "ruolo", "abilita", "crescita", "passiva"],
	&"nemici": ["nome", "aspetto", "comportamento"],
	&"boss": ["nome", "aspetto", "comportamento"],
	&"potenziamenti": ["nome", "effetto"],
	&"carte": ["nome", "effetto"],
}

static var _original: Dictionary = _load_all()
static var _data: Dictionary = _original
static var _ids: Dictionary = _collect_ids()


static func rules() -> Dictionary:
	return _data[&"regole"]


static func character(id: StringName) -> Dictionary:
	return _entry(&"personaggi", id)


static func enemy(id: StringName) -> Dictionary:
	return _entry(&"nemici", id)


static func boss(id: StringName) -> Dictionary:
	return _entry(&"boss", id)


static func upgrade(id: StringName) -> Dictionary:
	return _entry(&"potenziamenti", id)


static func card(id: StringName) -> Dictionary:
	return _entry(&"carte", id)


## Gli id di un gruppo di dati (vedi KINDS), nell'ordine del file.
static func ids(kind: StringName) -> Array[StringName]:
	return _ids[kind]


static func text(key: String) -> String:
	var texts: Dictionary = _data[&"testi"]
	if key not in texts:
		push_error("testo mancante: " + key)
		return key
	return texts[key]


## Elenca i problemi trovati nei dati. Vuoto se è tutto a posto.
static func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	for section in RULE_SECTIONS:
		if rules().get(section, {}).is_empty():
			problems.append("regole.%s: nessun valore" % section)
	for kind in KINDS:
		if ids(kind).is_empty():
			problems.append("%s: nessuna voce" % kind)
		for id in ids(kind):
			var entry := _entry(kind, id)
			var path := "%s.%s" % [kind, id]
			_check_fields(entry, REQUIRED[kind], path, problems)
			for field: String in TEXTS[kind]:
				if "%s.%s" % [path, field] not in _data[&"testi"]:
					problems.append("testi: manca %s.%s" % [path, field])
			if "occhi" in entry:
				_check_fields(entry.occhi, EYE_FIELDS, path + ".occhi", problems)
			if "figlio" in entry and entry.figlio not in ids(&"nemici"):
				problems.append("%s: nemico sconosciuto: %s" % [path, entry.figlio])
	_check_drawn_enemies(problems)
	_check_costs(problems)
	_check_cards(problems)
	return problems


## Cambia un valore fino al prossimo reset(). Esempio: "personaggi.becchino.danno".
static func override(path: String, value: Variant) -> void:
	var keys := path.split(".")
	var changed := _data.duplicate(true)
	var parent: Variant = changed
	for i in keys.size() - 1:
		parent = parent.get(keys[i]) if parent is Dictionary else null
	var field := keys[-1]
	if keys.size() < 2 or not parent is Dictionary or field not in parent:
		push_error("percorso sconosciuto: " + path)
		return
	var converted: Variant = _convert(value, field)
	if not _same_type(converted, parent[field]):
		push_error("tipo non valido: %s = %s" % [path, value])
		return
	parent[field] = converted
	_freeze(changed)
	_data = changed


## Torna ai valori dei file.
static func reset() -> void:
	_data = _original


static func _entry(kind: StringName, id: StringName) -> Dictionary:
	var table: Dictionary = _data[kind]
	if id not in table:
		push_error("%s: id sconosciuto: %s" % [kind, id])
		return {}
	return table[id]


static func _load_all() -> Dictionary:
	var all := {}
	for file: StringName in [&"regole", &"testi"] + KINDS:
		all[file] = _convert(_read(DATA_DIR.path_join(file + ".json")), "")
	_freeze(all)
	return all


static func _read(path: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		push_error("%s:%d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return {}
	if not json.data is Dictionary:
		push_error("%s: non contiene un oggetto" % path)
		return {}
	return json.data


static func _collect_ids() -> Dictionary:
	var all := {}
	for kind in KINDS:
		var list: Array[StringName] = []
		for id: String in _original[kind]:
			list.append(StringName(id))
		list.make_read_only()
		all[kind] = list
	return all


## Dà a un valore il tipo previsto dal nome del suo campo.
static func _convert(value: Variant, field: String) -> Variant:
	match typeof(value):
		TYPE_DICTIONARY:
			var result := {}
			for key: String in value:
				result[key] = _convert(value[key], key)
			return result
		TYPE_ARRAY:
			return _convert_array(value, field)
		TYPE_INT, TYPE_FLOAT:
			if field in INT_FIELDS:
				return int(value) if value == floorf(value) else value
			return float(value)
		TYPE_STRING:
			return StringName(value) if field in NAME_FIELDS else value
	return value


static func _convert_array(values: Array, field: String) -> Array:
	var items := values.map(func(item: Variant) -> Variant: return _convert(item, field))
	if field in NAME_FIELDS:
		return Array(items, TYPE_STRING_NAME, &"", null)
	if items.is_empty():
		return items
	# Un array con tipi misti resta senza tipo: sarà validate() a segnalarlo.
	var type := typeof(items[0])
	if items.all(func(item: Variant) -> bool: return typeof(item) == type):
		return Array(items, type, &"", null)
	return items


static func _same_type(a: Variant, b: Variant) -> bool:
	const NUMBERS := [TYPE_INT, TYPE_FLOAT]
	return typeof(a) == typeof(b) or (typeof(a) in NUMBERS and typeof(b) in NUMBERS)


static func _freeze(value: Variant) -> void:
	if value is Dictionary:
		for key: Variant in value:
			_freeze(value[key])
		value.make_read_only()
	elif value is Array:
		value.make_read_only()


static func _check_fields(entry: Dictionary, fields: Array, path: String, problems: PackedStringArray) -> void:
	for field: String in fields:
		if field not in entry:
			problems.append("%s: manca %s" % [path, field])


static func _check_drawn_enemies(problems: PackedStringArray) -> void:
	var spawned: Array[StringName] = []
	for table: Dictionary in [_data[&"nemici"], _data[&"boss"]]:
		for entry: Dictionary in table.values():
			if "figlio" in entry:
				spawned.append(entry.figlio)
	for id in ids(&"nemici"):
		if id not in spawned:
			_check_fields(enemy(id), DRAWN_FIELDS, "nemici.%s" % id, problems)


static func _check_costs(problems: PackedStringArray) -> void:
	for id in ids(&"potenziamenti"):
		var costs: Array = upgrade(id).get("costi", [])
		var valid := func(cost: Variant) -> bool: return cost is int and cost > 0
		if costs.size() != COST_COUNT or not costs.all(valid):
			problems.append("potenziamenti.%s: servono %d costi interi e positivi" % [id, COST_COUNT])


static func _check_cards(problems: PackedStringArray) -> void:
	for id in ids(&"carte"):
		var entry := card(id)
		var path := "carte.%s" % id
		var members: Array = entry.get("di", [])
		for member: StringName in members:
			if member not in ids(&"personaggi"):
				problems.append("%s: personaggio sconosciuto: %s" % [path, member])
		if "tipo" not in entry:
			continue
		if entry.tipo not in CARD_MEMBERS:
			problems.append("%s: tipo sconosciuto: %s" % [path, entry.tipo])
		elif members.size() != CARD_MEMBERS[entry.tipo]:
			problems.append("%s: numero di personaggi sbagliato" % path)
		if entry.size() <= REQUIRED[&"carte"].size():
			problems.append("%s: nessun numero" % path)
