class_name SaveStore
extends RefCounted
## Legge e scrive le partite in corso, il profilo e lo storico. La partita libera, la notte della campagna, la
## rivincita e la mappa stanno in quattro file: `kind` dice quale, vedi RunState.Kind.
## Ogni file contiene {version, data} e si sostituisce solo quando quello nuovo è completo.

const RUN_FILE := "partita.dat"
const NIGHT_FILE := "notte.dat"
const VIGIL_FILE := "veglia.dat"
const MAP_FILE := "mappa.dat"
const PROFILE_FILE := "profilo.dat"
const HISTORY_FILE := "storico.dat"
## La versione di ogni file. Cambia solo quando quelli di prima non si possono più usare.
const VERSIONS := {RUN_FILE: 2, NIGHT_FILE: 1, VIGIL_FILE: 1, MAP_FILE: 1, PROFILE_FILE: 1, HISTORY_FILE: 1}
const TEMP_SUFFIX := ".tmp"
const HISTORY_MAX := 50
## Byte con cui store_var scrive la lunghezza del contenuto.
const LENGTH_BYTES := 4
const PHASES: Array[StringName] = [&"order", &"card", &"prep", &"combat", &"won", &"lost"]

## Perché l'ultima load_run() non ha potuto leggere la partita. Vuoto se è riuscita, se non c'era o
## se è di una versione precedente: quello lo dice `run_outdated`.
var last_error := ""
## Vero se l'ultima load_run() ha trovato una partita di una versione precedente: non si può continuare.
var run_outdated := false

var _dir: String
## File → la partita che load_run() ha rifatto per verificarne il combattimento, e i dati da cui l'ha rifatta.
## Non c'è se non serviva, o se take_rebuilt() l'ha già consegnata.
var _rebuilt: Dictionary[String, RunController] = {}
var _rebuilt_from: Dictionary[String, Dictionary] = {}


func _init(dir := "user://") -> void:
	_dir = dir


## `d` è il risultato di RunState.to_dict(). In combattimento è quello ad "Accendi", con in più
## fight = {tick: passo raggiunto, purchases: ciò che si è fatto fin lì, vedi RunController}.
func save_run(d: Dictionary) -> void:
	_write(_run_file(RunState.kind_of(d.get(&"night", 0), d.get(&"vigil", Vigil.empty_run()))), d)


## La partita salvata, {} se manca o non è valida. Gli stessi dati non si verificano due volte.
func load_run(kind: int = RunState.Kind.FREE) -> Dictionary:
	last_error = ""
	run_outdated = false
	var file := _run_file(kind)
	if not FileAccess.file_exists(_path(file)):
		return {}
	var content := _read_content(file)
	var version: Variant = content.get("version")
	var data: Variant = content.get("data") if is_same(version, VERSIONS[file]) else null
	if data == null:
		run_outdated = version is int and version >= 1 and version < VERSIONS[file]
		if not run_outdated:
			last_error = "file rovinato o di un'altra versione"
		return {}
	if data is Dictionary:
		RunState.fill_later(data)
	if file in _rebuilt and data is Dictionary and data == _rebuilt_from[file]:
		return data
	_rebuilt.erase(file)
	var problem := _run_problem(data)
	# Ripresa dal file sbagliato, poi si salverebbe nell'altro.
	if problem.is_empty() and RunState.kind_of(data.night, data.vigil) != kind:
		problem = "è di un altro tipo"
	if problem.is_empty() and "fight" in data:
		var rebuilt := _rebuild_fight(data)
		if rebuilt == null:
			problem = "fight: valore impossibile"
		else:
			_rebuilt[file] = rebuilt
			_rebuilt_from[file] = data.duplicate(true)
	if not problem.is_empty():
		last_error = problem
		return {}
	return data


## Consegna la partita rifatta dall'ultima load_run(), null se non c'è. Una volta sola: chi la prende
## la fa andare avanti.
func take_rebuilt(kind: int = RunState.Kind.FREE) -> RunController:
	var file := _run_file(kind)
	var result: RunController = _rebuilt.get(file)
	_rebuilt.erase(file)
	return result


func clear_run(kind: int = RunState.Kind.FREE) -> void:
	var path := _path(_run_file(kind))
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


## {bestiary, counted, counted_night, counted_map, achievements, nemesi, veglia, campagna, mappe, settings, tutorial_seen}: le voci del bestiario,
## l'ultimo combattimento contato di ogni tipo di partita (vedi Bestiary), gli obiettivi (vedi Achievements), le
## Nemesi incontrate (vedi Nemeses) e riaffrontate (vedi Vigil), i progressi della campagna (vedi Campaign), le sfide delle mappe (vedi Maps), le impostazioni e se il tutorial è già stato visto. Ciò che manca o non
## si legge è vuoto o falso.
func profile() -> Dictionary:
	var data: Variant = _read(PROFILE_FILE)
	if not data is Dictionary:
		data = {}
	var saved_settings: Variant = data.get("settings")
	return {
		bestiary = Bestiary.read_entries(data),
		counted = Bestiary.read_counted(data),
		counted_night = Bestiary.read_counted(data, RunState.Kind.NIGHT),
		counted_map = Bestiary.read_counted(data, RunState.Kind.MAP),
		achievements = Achievements.read(data),
		nemesi = Nemeses.read(data),
		veglia = Vigil.read(data),
		campagna = Campaign.read(data),
		mappe = Maps.read(data),
		settings = saved_settings if saved_settings is Dictionary else {},
		tutorial_seen = is_same(data.get("tutorial_seen"), true),
	}


## Falso se non si è potuto scrivere: resta quello di prima.
func save_profile(d: Dictionary) -> bool:
	return _write(PROFILE_FILE, d)


## Le ultime partite libere finite, dalla più vecchia.
func history() -> Array:
	var data: Variant = _read(HISTORY_FILE)
	return data if data is Array else []


## Se l'ultima voce è della stessa partita, con lo stesso `seed`, ne prende il posto: la sua fine si è rifatta.
func append_history(entry: Dictionary) -> void:
	var entries := history()
	if "seed" in entry and not entries.is_empty() and entries[-1] is Dictionary and is_same(entries[-1].get("seed"), entry.seed):
		entries.pop_back()
	entries.append(entry)
	_write(HISTORY_FILE, entries.slice(-HISTORY_MAX))


static func _run_file(kind: int) -> String:
	return {RunState.Kind.FREE: RUN_FILE, RunState.Kind.NIGHT: NIGHT_FILE, RunState.Kind.VIGIL: VIGIL_FILE,
			RunState.Kind.MAP: MAP_FILE}[kind]


func _path(file: String) -> String:
	return _dir.path_join(file)


## Falso se non si è potuto scrivere: resta il file di prima.
func _write(file: String, data: Variant) -> bool:
	var temp := _path(file + TEMP_SUFFIX)
	var f := FileAccess.open(temp, FileAccess.WRITE)
	if f == null:
		push_error("%s: %s" % [temp, error_string(FileAccess.get_open_error())])
		return false
	var content := {version = VERSIONS[file], data = data}
	f.store_var(content)
	f.close()
	return _replace(file, content)


## Mette il temporaneo al posto del file solo se contiene davvero `content`.
## Si rilegge perché con il disco pieno né store_var né get_error segnalano nulla.
func _replace(file: String, content: Dictionary) -> bool:
	var temp := _path(file + TEMP_SUFFIX)
	var expected := var_to_bytes(content)
	var written := FileAccess.get_file_as_bytes(temp)
	if written.size() != LENGTH_BYTES + expected.size() or written.decode_u32(0) != expected.size() \
			or written.slice(LENGTH_BYTES) != expected:
		push_error("%s: scrittura incompleta, resta il file di prima" % _path(file))
		DirAccess.remove_absolute(temp)
		return false
	var error := DirAccess.rename_absolute(temp, _path(file))
	if error != OK:
		push_error("%s: %s" % [_path(file), error_string(error)])
	return error == OK


## I dati di un file, null se manca, è rovinato o ha un'altra versione.
func _read(file: String) -> Variant:
	var content := _read_content(file)
	return content.get("data") if is_same(content.get("version"), VERSIONS[file]) else null


## Tutto ciò che c'è in un file, {} se manca o è rovinato.
func _read_content(file: String) -> Dictionary:
	var f := FileAccess.open(_path(file), FileAccess.READ)
	# La lunghezza si controlla prima: in un file rovinato può valere qualsiasi cosa.
	if f == null or f.get_length() < LENGTH_BYTES or f.get_32() != f.get_length() - LENGTH_BYTES:
		return {}
	f.seek(0)
	var content: Variant = f.get_var()
	return content if content is Dictionary else {}


## Cosa impedisce di riprendere una partita, "" se è a posto.
static func _run_problem(data: Variant) -> String:
	if not data is Dictionary:
		return "i dati non sono una partita"
	var model := RunState.new_run(0)
	for field in RunState.FIELDS:
		var expected: Variant = model.get(field)
		var value: Variant = data.get(field)
		if typeof(value) != typeof(expected) \
				or (expected is Array and not expected.is_same_typed(value)) \
				or (expected is Dictionary and not _same_entries(value, expected)):
			return "%s manca o non è valido" % field
	return _value_problem(data)


## Vero se `value` ha tutte le chiavi di `expected`, con valori dello stesso tipo.
static func _same_entries(value: Dictionary, expected: Dictionary) -> bool:
	return expected.keys().all(func(key: Variant) -> bool:
		return key in value and typeof(value[key]) == typeof(expected[key]))


## Quale valore, pur del tipo giusto, è impossibile in una partita. "" se vanno tutti bene.
static func _value_problem(data: Dictionary) -> String:
	# Prima di tutto: con NAN ogni confronto è falso.
	if not _is_finite(data):
		return "un numero non è finito"
	# Senza la sua notte di una partita non si sa più nulla.
	if data.night < 0 or data.night > Nights.count() and not Maps.is_map(data.night) and not Expert.is_on(data.night):
		return "night: valore impossibile"
	var cards: Array = data.cards + data.seen_cards + data.offered + data.stats.cards_taken
	if data.char_card != &"":
		cards.append(data.char_card)
	var no_pacts: bool = Nights.rule(data.night, &"senza_patti") != null
	var light_modes := Nights.light_modes(data.night)
	var no_artifacts: bool = Nights.rule(data.night, &"niente_artefatti") != null
	var valid := {
		aid = data.night in range(1, Nights.count() + 1) or not data.aid,
		map = Maps.is_possible(data),
		round = data.round >= 1 and data.round <= Nights.rounds(data.night),
		phase = data.phase in PHASES,
		char_order = data.phase == &"order" or (Nights.is_team(data.char_order, data.night) if data.vigil.nemesis == &"" else Vigil.is_team(data)),
		boss_order = _is_permutation(data.boss_order, Db.ids(&"boss")) if data.night == 0 \
				else data.boss_order == Nights.bosses(data.night),
		cards = cards.all(func(id: Variant) -> bool:
			# Una carta che riguarda chi non è in squadra non si può proporre, quindi nemmeno avere.
			return id is StringName and id in Db.ids(&"carte") and Maps.may_offer(data.unlocked, data.night, id) and not (no_pacts and Db.card(id).tipo == &"patto") \
					and Db.card(id).di.all(func(hero: StringName) -> bool: return hero in data.char_order)),
		# Senza proposte non si potrebbe scegliere, e la partita resterebbe ferma lì.
		offered = data.phase != &"card" or not data.offered.is_empty(),
		redrawn = data.phase != &"order" or not data.redrawn,
		upgrades = Db.ids(&"potenziamenti").all(func(id: StringName) -> bool:
			return data.upgrades[id] >= 0 \
					and data.upgrades[id] <= (Db.COST_COUNT if id in Nights.upgrades(data.night) else 0)),
		growth = Db.ids(&"personaggi").all(func(id: StringName) -> bool:
			return data.growth[id] >= 0.0 and data.growth[id] <= 1.0),
		hp = data.hp > 0.0 or data.phase in [&"won", &"lost"],
		oil = data.oil >= 0,
		eyes = data.eyes >= 0,
		eyes_back = data.eyes_back >= 0,
		hero_upgrades = _are_hero_upgrades_possible(data),
		standing_order = Orders.is_standing_possible(data.standing_order, _active_in(data)),
		nemeses = Nemeses.is_possible(data),
		duel = Nemeses.is_duel_possible(data, _active_in(data)),
		vigil = Vigil.is_possible(data),
		stats = _are_stats_possible(data.stats, data.night),
		# A notte vinta la luce accesa è già anche l'ultima usata.
		light_mode = data.light_mode in (light_modes if data.phase == &"won" else Expert.lights(data.night, data.lights_used)),
		artifact = data.artifact == &"" or (not no_artifacts and data.artifact in Db.ids(&"artefatti") \
				and Maps.may_offer(data.unlocked, data.night, data.artifact)),
		offered_artifacts = data.offered_artifacts.is_empty() or (not no_artifacts and _is_artifact_offer_possible(data)),
		seen_artifacts = data.seen_artifacts.is_empty() \
				or (not no_artifacts and _are_different(data.seen_artifacts, Db.ids(&"artefatti"))),
		lights_used = data.lights_used.size() < maxi(1, data.round) \
				and data.lights_used.all(func(mode: StringName) -> bool: return mode in light_modes) \
				and not Expert.has_repeats(data.night, data.lights_used),
	}
	for field: String in valid:
		if not valid[field]:
			return "%s: valore impossibile" % field
	return ""


## Vero se l'offerta di artefatti è di quelle che il mare può fare.
static func _is_artifact_offer_possible(data: Dictionary) -> bool:
	var rules: Dictionary = Db.rules().artefatti
	return data.phase == &"prep" and data.round in rules.ai_round \
			and data.offered_artifacts.size() == rules.proposte and data.artifact not in data.offered_artifacts \
			and _are_different(data.offered_artifacts, Db.ids(&"artefatti"))


## Vero se `ids` sono tutti tra quelli ammessi, una volta ciascuno.
static func _are_different(ids: Array, allowed: Array[StringName]) -> bool:
	return ids.all(func(id: StringName) -> bool: return id in allowed and ids.count(id) == 1)


## Chi combatte in questa partita, &"" finché si scelgono l'ordine o la carta.
static func _active_in(data: Dictionary) -> StringName:
	@warning_ignore("integer_division")
	var block: int = (data.round - 1) / Db.rules().partita.round_per_blocco
	# Con un round o un ordine impossibile qui non c'è nessuno: a rifiutarli ci pensano le loro righe.
	if data.phase in [&"order", &"card"] or block < 0 or block >= data.char_order.size() \
			or data.char_order[block] not in Db.ids(&"personaggi"):
		return &""
	return data.char_order[block]


## Vero se ci sono solo i potenziamenti dell'eroe esistenti, con livelli possibili, e comprati solo per chi è
## attivo: finché si scelgono l'ordine o la carta non se ne può avere nessuno.
static func _are_hero_upgrades_possible(data: Dictionary) -> bool:
	var active := _active_in(data)
	return data.hero_upgrades.keys().all(func(id: Variant) -> bool:
		if not id is StringName or id not in Db.ids(&"potenziamenti_eroe"):
			return false
		var highest := Db.HERO_COST_COUNT if Db.hero_upgrade(id).eroe == active else 0
		return data.hero_upgrades[id] >= 0 and data.hero_upgrades[id] <= highest)


## Vero se dentro le statistiche ci sono solo id, round e numeri possibili. Combattendo ci si scrive
## sopra: anche un elenco vuoto, ma di un altro tipo, darebbe un errore di script.
static func _are_stats_possible(stats: Dictionary, night: int) -> bool:
	var times: Dictionary = stats.kill_times
	if stats.upgrades_bought.is_typed() or stats.cards_taken.is_typed() or times.is_typed():
		return false
	for number: Variant in times:
		if not number is int or number < 1 or number > Nights.rounds(night) \
				or not times[number] is Array or times[number].is_typed() or not times[number].all(_is_amount):
			return false
	return stats.upgrades_bought.all(func(id: Variant) -> bool:
				return id is StringName and id in _purchasable(night)) \
			and _are_totals(stats.damage_by_char, Db.ids(&"personaggi")) \
			and _are_totals(stats.damage_to_tower_by_enemy, Db.ids(&"nemici") + Db.ids(&"boss") + Db.nemesis_ids())


## Vero se `totals` dà a ciascun id, tra quelli in `ids`, una quantità.
static func _are_totals(totals: Dictionary, ids: Array[StringName]) -> bool:
	return not totals.is_typed() and totals.values().all(_is_amount) \
			and totals.keys().all(func(id: Variant) -> bool: return id is StringName and id in ids)


## Ciò che si può comprare in questa notte, per il faro e per gli eroi.
static func _purchasable(night: int) -> Array[StringName]:
	return Nights.upgrades(night) + Db.ids(&"potenziamenti_eroe")


static func _is_amount(value: Variant) -> bool:
	return (value is float or value is int) and value >= 0


## La partita con il combattimento rifatto, null se è impossibile. Se dopo un bilanciamento non torna, riparte da
## "Accendi": vedi RunController.restore().
static func _rebuild_fight(data: Dictionary) -> RunController:
	var fight: Variant = data.fight
	if data.phase != &"combat" or not fight is Dictionary or not fight.get("tick") is int \
			or not fight.get("purchases") is Array:
		return null
	var earliest := 0
	for action: Variant in fight.purchases:
		if not action is Dictionary or not action.get("tick") is int or action.tick < earliest \
				or ("kind" not in action and (not action.get("id") is StringName or action.id not in _purchasable(data.night))):
			return null
		earliest = action.tick
	if fight.purchases.filter(func(action: Dictionary) -> bool: return is_same(action.get("kind"), RunController.ARTIFACT)).size() > 1:
		return null
	var rebuilt := RunController.new()
	return rebuilt if fight.tick >= earliest and rebuilt.restore(data) else null


static func _is_permutation(ids: Array[StringName], expected: Array[StringName]) -> bool:
	return ids.size() == expected.size() and expected.all(func(id: StringName) -> bool: return id in ids)


## Falso se dentro `value`, a qualsiasi profondità, c'è un NAN o un infinito.
static func _is_finite(value: Variant) -> bool:
	if value is float:
		return is_finite(value)
	if value is Dictionary:
		return value.values().all(_is_finite)
	return not value is Array or value.all(_is_finite)
