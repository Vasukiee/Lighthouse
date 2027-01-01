class_name TestCase
extends RefCounted
## Base dei test: raccoglie i controlli eseguiti e quelli falliti.

var checks := 0
var failures: Array[String] = []
var expected_errors: Array[String] = []
var _temp_dir := ""


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and not _temp_dir.is_empty():
		_remove_dir(_temp_dir)


func eq(actual: Variant, expected: Variant, msg := "") -> void:
	# Tipi non confrontabili darebbero un errore di script: valgono come diversi.
	var same := is_same(actual, expected)
	if not same and _comparable(actual, expected):
		same = actual == expected
	_check(same, "atteso %s, ottenuto %s" % [var_to_str(expected), var_to_str(actual)], msg)


func near(actual: float, expected: float, tol := 0.001, msg := "") -> void:
	_check(absf(actual - expected) <= tol, "atteso %s ± %s, ottenuto %s" % [expected, tol, actual], msg)


func ok(cond: bool, msg := "") -> void:
	_check(cond, "condizione falsa", msg)


## Dichiara un errore atteso: il test fallisce se nessun errore contiene `text`.
func expect_error(text: String) -> void:
	expected_errors.append(text)


## Una cartella vuota solo per questo test, cancellata alla fine. Mai i salvataggi veri.
func temp_dir() -> String:
	if _temp_dir.is_empty():
		_temp_dir = "user://test_%d_%d" % [OS.get_process_id(), get_instance_id()]
		DirAccess.make_dir_recursive_absolute(_temp_dir)
	return _temp_dir


## I boss che questa partita libera avrebbe avuto prima che arrivasse il Relitto, nello stesso ordine: nel suo round ci sono
## solo i suoi, e molte regole si provano con le creature di sempre.
static func without_wreck(s: RunState) -> Array[StringName]:
	return RunState.shuffled(Db.first_bosses(), s.rng("boss"))


static func _remove_dir(path: String) -> void:
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)


func _comparable(a: Variant, b: Variant) -> bool:
	const NUMBERS := [TYPE_INT, TYPE_FLOAT]
	const STRINGS := [TYPE_STRING, TYPE_STRING_NAME]
	var ta := typeof(a)
	var tb := typeof(b)
	return ta == tb or (ta in NUMBERS and tb in NUMBERS) or (ta in STRINGS and tb in STRINGS)


func _check(passed: bool, detail: String, msg: String) -> void:
	checks += 1
	if not passed:
		failures.append(detail if msg.is_empty() else "%s: %s" % [msg, detail])
