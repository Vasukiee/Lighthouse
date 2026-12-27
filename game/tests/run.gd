extends SceneTree
## Esegue i metodi test_* dei file tests/test_*.gd.
## Uso: godot --headless --path game -s tests/run.gd -- [filtro]

const TESTS_DIR := "res://tests"
const NOT_TESTS := ["test_case.gd"]


## Raccoglie gli errori registrati da Godot. Può essere chiamato da altri thread.
class ErrorLog extends Logger:
	var _mutex := Mutex.new()
	var _errors: Array[String] = []

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		_mutex.lock()
		_errors.append("%s (%s:%d)" % [code if rationale.is_empty() else rationale, file, line])
		_mutex.unlock()

	func peek() -> Array[String]:
		_mutex.lock()
		var copy := _errors.duplicate()
		_mutex.unlock()
		return copy

	func take() -> Array[String]:
		_mutex.lock()
		var taken := _errors
		_errors = []
		_mutex.unlock()
		return taken


var _log := ErrorLog.new()
var _executed := 0
var _failed := 0


func _initialize() -> void:
	OS.add_logger(_log)
	var args := OS.get_cmdline_user_args()
	var filter := args[0] if args.size() > 0 else ""
	for file in DirAccess.get_files_at(TESTS_DIR):
		if file.begins_with("test_") and file.ends_with(".gd") and file not in NOT_TESTS:
			await _run_file(file, filter)
	OS.remove_logger(_log)
	print("%d test eseguiti, %d falliti" % [_executed, _failed])
	if _executed == 0:
		print("ERRORE: nessun test eseguito")
	quit(0 if _failed == 0 and _executed > 0 else 1)


func _run_file(file: String, filter: String) -> void:
	_log.take()
	var script := load(TESTS_DIR.path_join(file)) as GDScript
	var instance: Object = script.new() if script != null and script.can_instantiate() else null
	var load_errors := _log.take()
	if not instance is TestCase or not load_errors.is_empty():
		load_errors.push_front("il file non si carica o non estende TestCase")
		_report(file, load_errors)
		return
	for method in script.get_script_method_list():
		var full_name := "%s:%s" % [file.get_basename(), method.name]
		if method.name.begins_with("test_") and (filter.is_empty() or filter in full_name):
			await _run_test(script, method.name, full_name)


func _run_test(script: GDScript, method: String, full_name: String) -> void:
	var test: TestCase = script.new()
	var state := {done = false}
	_call_test(test, method, state)
	# Un errore dopo un await interrompe il test senza mai concluderlo.
	while not state.done and _unexpected(_log.peek(), test).is_empty():
		await process_frame
	var errors := _log.take()
	var problems := test.failures.duplicate()
	for error in _unexpected(errors, test):
		problems.append("errore di Godot: " + error)
	for text in test.expected_errors:
		if not errors.any(func(e: String) -> bool: return text in e):
			problems.append("errore atteso mai arrivato: " + text)
	if test.checks == 0:
		problems.append("nessun controllo eseguito")
	_report(full_name, problems)


func _call_test(test: TestCase, method: String, state: Dictionary) -> void:
	await test.call(method)
	state.done = true


func _unexpected(errors: Array[String], test: TestCase) -> Array[String]:
	return errors.filter(func(e: String) -> bool:
		return not test.expected_errors.any(func(text: String) -> bool: return text in e))


func _report(full_name: String, problems: Array[String]) -> void:
	_executed += 1
	if problems.is_empty():
		print("ok       ", full_name)
		return
	_failed += 1
	print("FALLITO  ", full_name)
	for problem in problems:
		print("         ", problem)
