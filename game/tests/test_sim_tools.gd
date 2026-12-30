extends TestCase
## tools/sim.sh e tools/sim_try.sh, con un finto `godot` che scrive partite pronte.

## Un lavoro gioca un seme di una terna di eroi.
const TRIOS := 4
## Una partita persa al primo round.
const ROW := '{"mode":"$mode","number":$n,"won":false,"round":1,"offers":[],"taken":[],"damage":{},"most_kills":0,' \
		+ '"durations":[],"growth":[],"eyes":[],"hits":[[0,0]],"last_level":[0,0],"appeared":{"naufrago":[1],"banco":[]},"seen":{"naufrago":[],"banco":[]},' \
		+ '"order":["becchino"],"bosses":["banco"]}'


func test_only_the_chosen_modes() -> void:
	var result := _sim(["--modes", "reasoned,random:light", "--seeds", "2"])
	eq(result.code, 0, result.output)
	eq(_played(), {"reasoned": 2 * TRIOS, "random:light": 2 * TRIOS})
	ok("luce a caso" in result.output, result.output)
	ok("Potenziamenti dell'eroe" not in result.output, result.output)


func test_repeated_mode_is_played_once() -> void:
	eq(_sim(["--modes", "random,random", "--seeds", "1"]).code, 0)
	eq(_played(), {"random": TRIOS})


func test_wrong_modes() -> void:
	for modes: String in ["ragionato", "reasoned,", "reasoned,first:memoria", "", "reasoned random", "random,defeats"]:
		var result := _sim(["--modes", modes])
		eq(result.code, 2, modes)
		ok("Uso:" in result.output, result.output)
		eq(_played(), {}, modes)


func test_quick_and_full() -> void:
	eq(_sim(["--seeds", "1"]).code, 0)
	eq(_played(), {"reasoned": TRIOS, "attentive": TRIOS, "random": TRIOS, "saving": TRIOS})
	var result := _sim(["--full", "--seeds", "1"])
	eq(result.code, 0, result.output)
	var expected := {"defeats": 72}
	var modes: Array[String] = ["reasoned", "attentive", "random", "saving", "cards", "idle"]
	for id in Db.ids(&"potenziamenti"):
		modes.append("first:" + id)
	for part: String in ["tower", "hero", "light", "cards"]:
		modes.append("random:" + part)
	for id in Db.ids(&"potenziamenti_eroe"):
		modes.append_array(["never:" + id, "hero_first:" + id])
	for mode in modes:
		expected[mode] = TRIOS
	eq(_played(), expected)


func test_only_some_heroes() -> void:
	var result := _sim(["--modes", "reasoned", "--seeds", "2", "--heroes", "becchino,veggente,guardiano"])
	eq(result.code, 0, result.output)
	eq(_played(), {"reasoned": 2})
	ok("Eroi: becchino,veggente,guardiano" in result.output, result.output)
	for heroes: String in ["becchino", "becchino,veggente", "Tutti", ""]:
		eq(_sim(["--heroes", heroes]).code, 2, heroes)


## Tutte le squadre di una notte, contate dal gioco, in lavori da 120 round.
func test_a_night() -> void:
	var result := _sim(["--night", "2", "--modes", "reasoned,random", "--seeds", "9"])
	eq(result.code, 0, result.output)
	eq(_played(), {"reasoned notte 2": 2, "random notte 2": 2})
	ok("Partite per squadra: 9, dal seme 1." in result.output and "Notte: 2" in result.output, result.output)
	ok("Notte 2, vittorie" in result.output, result.output)
	ok("Tabella" not in result.output, result.output)
	eq(_sim(["--night", "4"]).code, 0)
	eq(_played(), {"reasoned notte 4": 20, "attentive notte 4": 20, "random notte 4": 20}, "480 partite da 5 round")


## Più notti insieme, anche di quelle non ancora in notti.json. Chi è obbligato c'è sempre, con i turni decisi la
## squadra è una, e le partite si arrotondano per farne tante a squadra.
func test_many_nights() -> void:
	var result := _sim(["--night", "7,16,26,30,7", "--nights", "game/tests/dati/notti_intere.json", "--games", "50",
			"--modes", "reasoned", "--processes", "20", "--set", "notti.7.avanti=1"])
	eq(result.code, 0, result.output)
	# 52 partite da 10 round, 72 e 50 da 15, 72 da 20.
	eq(_played(), {"reasoned notte 7": 5, "reasoned notte 16": 9, "reasoned notte 26": 7, "reasoned notte 30": 12})
	ok("Partite per notte: almeno 50, dal seme 1. Valori cambiati: notti.7.avanti=1 Notte: 7,16,26,30\n" in result.output, result.output)
	for line: String in ["    7       4      52", "   16      24      72", "   26       1      50", "   30      24      72"]:
		ok("\n" + line in result.output, result.output)


func test_wrong_nights() -> void:
	for args: Array in [["--night", "0"], ["--night", "31"], ["--night", "x"], ["--night"], ["--night", "2,"], ["--night", "2,31"],
			["--night", "2", "--heroes", "becchino,veggente,guardiano"],
			["--heroes", "becchino,veggente,guardiano", "--night", "2"],
			["--night", "2", "--games", "10", "--seeds", "2"], ["--games", "10"], ["--night", "2", "--games", "0"],
			["--night", "2", "--nights", "manca.json"], ["--nights", "game/tests/dati/notti_intere.json"],
			["--processes", "21"], ["--processes", "0"], ["--processes"],
			["--night", "2", "--modes", "reasoned,defeats"], ["--full", "--night", "2"]]:
		eq(_sim(args).code, 2, str(args))
		eq(_played(), {}, str(args))


## Il simulatore vero: le opzioni che non vanno insieme sono un errore, e non si gioca niente.
func test_simulator_options() -> void:
	var played := _simulate(["--night=2", "--mode=random", "--from=0", "--to=2", "--first-seed=5"])
	var rows: Array = Array(played.split("\n", false)).filter(func(line: String) -> bool: return line.begins_with("{")) \
			.map(func(line: String) -> Variant: return JSON.parse_string(line))
	eq(rows.map(func(row: Dictionary) -> Array: return [row.order, row.bosses]),
			[[["becchino", "veggente"], ["palombaro", "banco"]], [["veggente", "becchino"], ["palombaro", "banco"]]])
	for args: Array in [["--night=2", "--heroes=becchino,veggente,guardiano"], ["--heroes=becchino,veggente,guardiano", "--night=2"],
			["--night=0"], ["--night=99"], ["--night=due"], ["--night="], ["--teams=2,99"], ["--night=2", "--mode=defeats", "--runs=0"]]:
		var output := _simulate(["--mode=random", "--from=0", "--to=1"] + args)
		ok("ERROR" in output, "%s: %s" % [args, output])
		ok("{" not in output, "%s: %s" % [args, output])


func test_usage_tells_every_option() -> void:
	var usage: String = _sim(["--aiuto"]).output
	for option: String in ["--quick", "--full", "--modes", "--seeds", "--first-seed", "--artifact", "--heroes", "--night", "--games", "--nights",
			"--processes", "--set", "minuti"]:
		ok(option in usage, usage)


func test_try_adds_one_line() -> void:
	var log_path := _dir().path_join("prove.txt")
	eq(_try([log_path, "base", "--modes", "reasoned,random", "--seeds", "2"]).code, 0)
	var result := _try([log_path, "mura-30", "--modes", "random", "--seeds", "1", "--first-seed", "7",
			"--set", "potenziamenti.mura.salute=30", "boss.banco.salute=250"])
	eq(result.code, 0, result.output)
	var lines := FileAccess.get_file_as_string(log_path).split("\n")
	eq(lines.size(), 3)
	eq(lines[2], "")
	ok(lines[0].begins_with("base | Semi per casella: 2, dal 1. Valori cambiati: nessuno | "), lines[0])
	ok("Vittorie, ragionato: 0.0% ± 0.7 FUORI; Vittorie, a caso: 0.0% ± 0.7 OK" in lines[0], lines[0])
	ok(lines[1].begins_with("mura-30 | Semi per casella: 1, dal 7. Valori cambiati: "
			+ "potenziamenti.mura.salute=30 boss.banco.salute=250 | Vittorie, a caso: "), lines[1])
	# Ogni criterio del rapporto è nella riga, e il rapporto intero è accanto.
	var report := FileAccess.get_file_as_string(_dir().path_join("prove-base.txt"))
	var criteria := 0
	for line in report.split("\n"):
		if line.begins_with("  OK ") or line.begins_with("  FUORI ") or line.begins_with("  N.D. "):
			criteria += 1
	ok(criteria > 5, report)
	eq(lines[0].split(" | ")[2].split("; ").size(), criteria)
	ok("Durata dei round" in report, report)
	eq(_files(), ["prove-base.txt", "prove-mura-30.txt", "prove.txt"])


## Interrotta a metà non lascia nulla, e le righe di prima restano com'erano. Si può rifare con lo stesso nome.
func test_interrupted_try() -> void:
	var log_path := _dir().path_join("prove.txt")
	eq(_try([log_path, "base", "--modes", "random", "--seeds", "1"]).code, 0)
	var before := FileAccess.get_file_as_string(log_path)
	for name: String in ["TERM", "INT"]:
		var result := _try([log_path, "seconda", "--modes", "random", "--seeds", "1"], "sleep 20", ["-s", name, "2"])
		ok(result.code != 0, name)
		eq(FileAccess.get_file_as_string(log_path), before, name)
		eq(_files(), ["prove-base.txt", "prove.txt"], name)
	eq(_try([log_path, "seconda", "--modes", "random", "--seeds", "1"]).code, 0)
	ok(FileAccess.get_file_as_string(log_path).begins_with(before))
	eq(FileAccess.get_file_as_string(log_path).count("\n"), 2)


func test_failed_try() -> void:
	var log_path := _dir().path_join("prove.txt")
	ok(_try([log_path, "rotta", "--modes", "random", "--seeds", "1"], 'echo "ERROR: guaio" >&2').code != 0)
	ok(_try([log_path, "rotta", "--modi", "random"]).code != 0)
	eq(_files(), [])


## Un nome già usato non cancella il rapporto di prima.
func test_try_names() -> void:
	var log_path := _dir().path_join("prove.txt")
	eq(_try([log_path, "base", "--modes", "random", "--seeds", "1"]).code, 0)
	var before := FileAccess.get_file_as_string(log_path)
	for name: String in ["base", "", "con spazio", "a/b"]:
		eq(_try([log_path, name, "--modes", "random", "--seeds", "1"]).code, 2, name)
	eq(_try([log_path]).code, 2)
	eq(FileAccess.get_file_as_string(log_path), before)
	eq(_try([log_path, "bas", "--modes", "random", "--seeds", "1"]).code, 0, "un nome simile va bene")


func _dir() -> String:
	return ProjectSettings.globalize_path(temp_dir())


## Ciò che c'è accanto al registro, in ordine alfabetico.
func _files() -> Array:
	var files := Array(DirAccess.get_files_at(_dir()))
	files.erase("godot")
	files.erase("played")
	files.sort()
	return files


## Modo → quanti lavori l'hanno giocato dall'ultima volta che lo si è chiesto.
func _played() -> Dictionary:
	var path := _dir().path_join("played")
	var result := {}
	if not FileAccess.file_exists(path):
		return result
	for mode in FileAccess.get_file_as_string(path).split("\n", false):
		result[mode] = result.get(mode, 0) + 1
	DirAccess.remove_absolute(path)
	return result


func _sim(args: Array) -> Dictionary:
	return _run("sim.sh", args)


## Ciò che scrive simulate.gd, errori compresi, giocando davvero.
func _simulate(args: Array) -> String:
	var output := []
	OS.execute("timeout", ["30", OS.get_executable_path(), "--headless", "--no-header", "--path",
			ProjectSettings.globalize_path("res://"), "-s", "sim/simulate.gd", "--"] + args, output, true)
	return output[0]


## `before` è ciò che il finto godot fa prima di giocare, `limit` le opzioni di timeout.
func _try(args: Array, before := "true", limit := ["60"]) -> Dictionary:
	return _run("sim_try.sh", args, before, limit)


func _run(tool: String, args: Array, before := "true", limit := ["60"]) -> Dictionary:
	var fake := _dir().path_join("godot")
	FileAccess.open(fake, FileAccess.WRITE).store_string("""#!/usr/bin/env bash
case "$*" in
	*--import*) exit ;;
	*--teams=*) exec "%s" "$@" ;;
esac
for arg in "$@"; do
	case $arg in
		--mode=*) mode=${arg#--mode=} ;;
		--from=*) from=${arg#--from=} ;;
		--to=*) to=${arg#--to=} ;;
		--runs=*) runs=${arg#--runs=} ;;
		--night=*) night=${arg#--night=} ;;
	esac
done
[[ -n ${mode:-} ]] || exit 0
echo "$mode${night:+ notte $night}" >> "%s/played"
%s
for n in ${runs//,/ }; do echo "{\\"mode\\":\\"defeats\\",\\"number\\":$n,\\"winner\\":3}"; done
[[ -z ${runs:-} ]] || exit 0
for ((n = from; n < to; n++)); do echo "%s"; done
""" % [OS.get_executable_path(), _dir(), before, ROW.replace('"', '\\"')])
	FileAccess.set_unix_permissions(fake, 0b111101101)
	var output := []
	var code := OS.execute("env", ["PATH=%s:%s" % [_dir(), OS.get_environment("PATH")], "timeout"] + limit
			+ [ProjectSettings.globalize_path("res://").path_join("../tools").path_join(tool)] + args, output, true)
	return {code = code, output = output[0]}
