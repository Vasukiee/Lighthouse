class_name TestCase
extends RefCounted
## Base dei test: raccoglie i controlli eseguiti e quelli falliti.

var checks := 0
var failures: Array[String] = []
var expected_errors: Array[String] = []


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
