extends TestCase
## check.sh, con un finto `godot` che stampa risposte pronte.

const GOOD := 'echo "ok       $name:test_a"; echo "1 test eseguiti, 0 falliti"'
const NOTHING := 'echo "0 test eseguiti, 0 falliti"'


func test_all_pass() -> void:
	var result := _run_check(GOOD)
	var count := _test_files().size()
	eq(result.code, 0)
	ok(result.output.ends_with("%d test eseguiti, 0 falliti\n" % count), result.output)
	eq(result.output.count("test eseguiti"), 1, "un solo riepilogo")
	ok("importazione" not in result.output, "l'import riuscito non si vede")


func test_failure_is_shown() -> void:
	var result := _run_check('if [ $name = test_db ]; then echo "FALLITO  test_db:test_b"; echo "         atteso 1";'
			+ 'echo "2 test eseguiti, 1 falliti"; exit 1; fi; ' + GOOD)
	ok(result.code != 0, "uscita 0")
	ok("FALLITO  test_db:test_b\n         atteso 1\n" in result.output, result.output)
	ok("%d test eseguiti, 1 falliti" % (_test_files().size() + 1) in result.output, result.output)


## Un processo che muore senza riepilogo è un fallimento, e si vede cosa ha scritto.
func test_crash_is_a_failure() -> void:
	var result := _run_check('if [ $name = test_db ]; then echo "caduto qui"; exit 139; fi; ' + GOOD)
	ok(result.code != 0, "uscita 0")
	ok("caduto qui" in result.output, result.output)
	ok("FALLITO  test_db.gd" in result.output, result.output)
	ok(", 1 falliti" in result.output, result.output)


## Gli errori di un file che passa si vedono lo stesso, con il suo nome davanti; il resto no.
func test_errors_of_passing_files_are_shown() -> void:
	var noisy := 'if [ $name = test_db ]; then echo "SCRIPT ERROR: guaio"; echo "   at: riga"; echo "WARNING: perdita"; fi; '
	var result := _run_check(noisy + GOOD)
	eq(result.code, 0, result.output)
	ok("test_db.gd: SCRIPT ERROR: guaio\n" in result.output, result.output)
	ok("test_db.gd: WARNING: perdita\n" in result.output, result.output)
	ok("at: riga" not in result.output, result.output)
	# Di un file che fallisce si vede già tutto: non due volte.
	result = _run_check('if [ $name = test_db ]; then echo "ERROR: guaio"; exit 3; fi; ' + GOOD)
	eq(result.output.count("ERROR: guaio"), 1, result.output)


func test_filter() -> void:
	var only_db := 'case "$*" in *" -- "*mio_filtro*) ;; *) exit 9;; esac; if [ $name = test_db ]; then %s; else %s; fi'
	var result := _run_check(only_db % [GOOD, NOTHING], "mio_filtro")
	eq(result.code, 0, result.output)
	ok("1 test eseguiti, 0 falliti" in result.output, result.output)
	result = _run_check(NOTHING, "mio_filtro")
	ok(result.code != 0, "uscita 0 senza test")
	ok("nessun test eseguito" in result.output, result.output)


func test_import_output() -> void:
	var daemon := 'echo "ERROR: cannot connect to daemon at tcp:5037: Connection refused"'
	var result := _run_check(GOOD, "", 'echo "importazione"; ' + daemon)
	eq(result.code, 0)
	ok("importazione" not in result.output and "daemon" not in result.output, result.output)
	result = _run_check(GOOD, "", 'echo "importazione"; echo "SCRIPT ERROR: Parse Error"')
	ok("importazione" in result.output and "Parse Error" in result.output, result.output)
	result = _run_check(GOOD, "", 'echo "importazione"; exit 3')
	ok(result.code != 0, "import fallito, uscita 0")
	ok("importazione" in result.output, result.output)


func test_runs_in_parallel() -> void:
	# Ogni processo segna quanti ce ne sono in corso con lui.
	var log_path := ProjectSettings.globalize_path(temp_dir()).path_join("running")
	DirAccess.make_dir_absolute(log_path)
	var result := _run_check(('touch "%s/$$.on"; sleep 0.3; ls "%s" | grep -c on > "%s/$$.count";'
			+ 'rm "%s/$$.on"; ').replace("%s", log_path) + GOOD)
	eq(result.code, 0, result.output)
	var most := 0
	for file in DirAccess.get_files_at(log_path):
		most = maxi(most, int(FileAccess.get_file_as_string(log_path.path_join(file))))
		DirAccess.remove_absolute(log_path.path_join(file))
	DirAccess.remove_absolute(log_path)
	ok(most > 1 and most <= 8, "%d processi insieme" % most)


func _test_files() -> Array:
	return Array(DirAccess.get_files_at("res://tests")).filter(func(file: String) -> bool:
		return file.begins_with("test_") and file.ends_with(".gd") and file != "test_case.gd")


## Esegue check.sh. `tests` e `importing` sono i comandi con cui risponde il finto godot;
## in `tests`, $name è il file di test senza estensione.
func _run_check(tests: String, filter := "", importing := "true") -> Dictionary:
	var dir := ProjectSettings.globalize_path(temp_dir())
	var fake := dir.path_join("godot")
	FileAccess.open(fake, FileAccess.WRITE).store_string("""#!/usr/bin/env bash
case "$*" in *--import*) %s; exit;; esac
name=$(sed -E 's/.*--file=(test_[a-z_]+)[.]gd.*/\\1/' <<< "$*")
%s
""" % [importing, tests])
	FileAccess.set_unix_permissions(fake, 0b111101101)
	var args := ["PATH=%s:%s" % [dir, OS.get_environment("PATH")], "timeout", "30",
			ProjectSettings.globalize_path("res://").path_join("../check.sh")]
	if not filter.is_empty():
		args.append(filter)
	var output := []
	var code := OS.execute("env", args, output, true)
	return {code = code, output = output[0]}
