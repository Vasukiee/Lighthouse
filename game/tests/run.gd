extends SceneTree
## Esegue i metodi test_* dei file tests/test_*.gd.
## Uso: godot --headless --path game -s tests/run.gd -- [opzioni] [filtro]
##   --file=NOME     solo questo file
##   --dir=CARTELLA  dove cercare i file, al posto di res://tests
##   --limit=SECONDI tempo massimo per ogni test, al posto di 120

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


## Tempo in più, in secondi, prima di chiudere un processo bloccato.
const GRACE := 1.0

var _log := ErrorLog.new()
var _executed := 0
var _failed := 0
var _dir := "res://tests"
var _limit := 120.0
## Il test in corso e il suo inizio in secondi. Li legge anche _watch(), da un altro thread.
var _current := ""
var _started := 0.0
var _stopping := false
var _mutex := Mutex.new()


func _initialize() -> void:
	# Il gioco si ferma a 60 fotogrammi al secondo: senza schermo sarebbe solo attesa.
	Engine.max_fps = 0
	OS.add_logger(_log)
	var filter := ""
	var only_file := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--file="):
			only_file = arg.trim_prefix("--file=")
		elif arg.begins_with("--dir="):
			_dir = arg.trim_prefix("--dir=")
		elif arg.begins_with("--limit="):
			_limit = arg.trim_prefix("--limit=").to_float()
		else:
			filter = arg
	var watcher := Thread.new()
	watcher.start(_watch)
	for file in DirAccess.get_files_at(_dir):
		if file.begins_with("test_") and file.ends_with(".gd") and file not in NOT_TESTS \
				and (only_file.is_empty() or file == only_file):
			await _run_file(file, filter)
	_mutex.lock()
	_stopping = true
	_mutex.unlock()
	watcher.wait_to_finish()
	OS.remove_logger(_log)
	_print_summary()
	# Di un file solo il filtro può non trovare nulla: il totale lo giudica chi li lancia tutti.
	var nothing_run := _executed == 0 and only_file.is_empty()
	if nothing_run:
		print("ERRORE: nessun test eseguito")
	quit(1 if _failed > 0 or nothing_run else 0)


## Gira in un thread: un test che non lascia mai il controllo si ferma solo chiudendo il processo.
func _watch() -> void:
	while true:
		OS.delay_msec(20)
		_mutex.lock()
		var stopping := _stopping
		var stuck := _current if not _current.is_empty() and _elapsed() > _limit + GRACE else ""
		_mutex.unlock()
		if stopping:
			return
		if not stuck.is_empty():
			_report(stuck, [_never_ended()])
			_print_summary()
			OS.kill(OS.get_process_id())
			return


func _set_current(full_name: String) -> void:
	_mutex.lock()
	_current = full_name
	_started = Time.get_ticks_msec() / 1000.0
	_mutex.unlock()


func _elapsed() -> float:
	return Time.get_ticks_msec() / 1000.0 - _started


func _never_ended() -> String:
	return "mai concluso: superato il limite di %s s" % _limit


func _print_summary() -> void:
	print("%d test eseguiti, %d falliti" % [_executed, _failed])


func _run_file(file: String, filter: String) -> void:
	_log.take()
	var script := load(_dir.path_join(file)) as GDScript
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
	_set_current(full_name)
	_call_test(test, method, state)
	# Un errore dopo un await interrompe il test senza mai concluderlo.
	while not state.done and _elapsed() <= _limit and _unexpected(_log.peek(), test).is_empty():
		await process_frame
	_set_current("")
	var errors := _log.take()
	var problems := test.failures.duplicate()
	for error in _unexpected(errors, test):
		problems.append("errore di Godot: " + error)
	for text in test.expected_errors:
		if not errors.any(func(e: String) -> bool: return text in e):
			problems.append("errore atteso mai arrivato: " + text)
	if not state.done and _unexpected(errors, test).is_empty():
		problems.append(_never_ended())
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
