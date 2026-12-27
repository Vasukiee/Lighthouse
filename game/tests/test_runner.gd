extends TestCase
## Il runner stesso: lo si lancia sui file di runner_cases, con un limite di tempo breve.

const CASES := "res://tests/runner_cases"


func test_waiting_forever_fails() -> void:
	var result := _run("test_never_ends.gd")
	eq(result.code, 1)
	ok("FALLITO  test_never_ends:test_waits_forever" in result.output, result.output)
	ok("mai concluso" in result.output, result.output)
	ok("ok       test_never_ends:test_after" in result.output, "gli altri test girano: " + result.output)
	ok("2 test eseguiti, 1 falliti" in result.output, result.output)


func test_infinite_loop_fails() -> void:
	var result := _run("test_stuck.gd")
	ok(result.code != 0, "uscita 0")
	ok("FALLITO  test_stuck:test_loops_forever" in result.output, result.output)
	ok("mai concluso" in result.output, result.output)
	ok("1 test eseguiti, 1 falliti" in result.output, result.output)


## Un file in cui il filtro non trova nulla non è un errore: il totale lo giudica check.sh.
func test_file_without_matches() -> void:
	eq(_run("test_never_ends.gd", "nessuno").code, 0)


func test_no_tests_at_all() -> void:
	var result := _run("", "nessuno")
	eq(result.code, 1)
	ok("nessun test eseguito" in result.output, result.output)


## `timeout` chiude il processo se il runner non sa farlo da solo.
func _run(file: String, filter := "") -> Dictionary:
	var args: Array[String] = ["20", OS.get_executable_path(), "--headless", "--path",
			ProjectSettings.globalize_path("res://"), "-s", "tests/run.gd", "--", "--dir=" + CASES, "--limit=1"]
	if not file.is_empty():
		args.append("--file=" + file)
	if not filter.is_empty():
		args.append(filter)
	var output := []
	var code := OS.execute("timeout", args, output, true)
	return {code = code, output = output[0]}
