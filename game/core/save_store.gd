class_name SaveStore
extends RefCounted
## Legge e scrive la partita in corso, il profilo e lo storico.
## Ogni file contiene {version, data} e si sostituisce solo quando quello nuovo è completo.

const VERSION := 1
const RUN_FILE := "partita.dat"
const PROFILE_FILE := "profilo.dat"
const HISTORY_FILE := "storico.dat"
const TEMP_SUFFIX := ".tmp"
const HISTORY_MAX := 50
## Byte con cui store_var scrive la lunghezza del contenuto.
const LENGTH_BYTES := 4

## Perché l'ultima load_run() non ha potuto leggere la partita. Vuoto se è riuscita o se non c'era.
var last_error := ""

var _dir: String


func _init(dir := "user://") -> void:
	_dir = dir


## `d` è il risultato di RunState.to_dict().
func save_run(d: Dictionary) -> void:
	_write(RUN_FILE, d)


## La partita salvata, {} se manca o non è valida.
func load_run() -> Dictionary:
	last_error = ""
	if not FileAccess.file_exists(_path(RUN_FILE)):
		return {}
	var data: Variant = _read(RUN_FILE)
	if data == null:
		last_error = "file rovinato o di un'altra versione"
		return {}
	var problem := _run_problem(data)
	if not problem.is_empty():
		last_error = problem
		return {}
	return data


func clear_run() -> void:
	if FileAccess.file_exists(_path(RUN_FILE)):
		DirAccess.remove_absolute(_path(RUN_FILE))


## {diary: Array, settings: Dictionary}. Ciò che manca o non si legge è vuoto.
func profile() -> Dictionary:
	var result := {diary = [], settings = {}}
	var data: Variant = _read(PROFILE_FILE)
	if data is Dictionary:
		for key: String in result:
			if typeof(data.get(key)) == typeof(result[key]):
				result[key] = data[key]
	return result


func save_profile(d: Dictionary) -> void:
	_write(PROFILE_FILE, d)


## Le ultime partite finite, dalla più vecchia.
func history() -> Array:
	var data: Variant = _read(HISTORY_FILE)
	return data if data is Array else []


func append_history(entry: Dictionary) -> void:
	var entries := history()
	entries.append(entry)
	_write(HISTORY_FILE, entries.slice(-HISTORY_MAX))


func _path(file: String) -> String:
	return _dir.path_join(file)


func _write(file: String, data: Variant) -> void:
	var temp := _path(file + TEMP_SUFFIX)
	var f := FileAccess.open(temp, FileAccess.WRITE)
	if f == null:
		push_error("%s: %s" % [temp, error_string(FileAccess.get_open_error())])
		return
	var written := f.store_var({version = VERSION, data = data})
	f.close()
	var error := DirAccess.rename_absolute(temp, _path(file)) if written else ERR_FILE_CANT_WRITE
	if error != OK:
		push_error("%s: %s" % [_path(file), error_string(error)])


## I dati di un file, null se manca, è rovinato o ha un'altra versione.
func _read(file: String) -> Variant:
	var f := FileAccess.open(_path(file), FileAccess.READ)
	# La lunghezza si controlla prima: in un file rovinato può valere qualsiasi cosa.
	if f == null or f.get_length() < LENGTH_BYTES or f.get_32() != f.get_length() - LENGTH_BYTES:
		return null
	f.seek(0)
	var content: Variant = f.get_var()
	if not content is Dictionary or not is_same(content.get("version"), VERSION):
		return null
	return content.get("data")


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
				or (expected is Dictionary and not value.has_all(expected.keys())):
			return "%s manca o non è valido" % field
	return ""
