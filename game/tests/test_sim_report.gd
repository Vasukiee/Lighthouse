extends TestCase
## Il rapporto di tools/sim_report.py, su partite scritte a mano con un risultato noto.

const HEROES: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]
const Simulate := preload("res://sim/simulate.gd")
const COMMON: Array[StringName] = [
	&"naufrago", &"levriero", &"grappolo", &"larva", &"polena", &"granchio", &"falena",
]
## Il round in cui ognuna compare la prima volta in una partita scritta a mano.
const FIRST_ROUNDS := [1, 2, 4, 5, 6, 8, 14]


func test_all_lost_and_empty_lists() -> void:
	var output := _report(_rows("reasoned") + _rows("random"))
	_has(output, "FUORI  ragionato: 0.0% ± 4.8")
	_has(output, "OK     a caso: 0.0% ± 4.8")
	_has(output, "ragionato, sconfitte tra un boss e l'altro: 100.0%; per round: 1: 100.0%")
	_has(output, "OK     comuni viste tutte prima del round 14: 0 partite su 72")
	_has(output, "N.D.   attesa più lunga senza novità: nessuna partita completa")
	_has(output, "N.D.   comuni nuove in ogni blocco: nessun blocco completo")
	_has(output, "N.D.   round diversi della comune più rara: nessuna partita completa")
	_has(output, "falena       mai comparsa")


## I traguardi delle vittorie, con il valore appena dentro e appena fuori, su 36 partite.
func test_difficulty() -> void:
	for case: Array in [["reasoned", "ragionato", 26, 28], ["attentive", "attento", 29, 31], ["random", "a caso", 0, 14]]:
		for wins: int in [case[2] - 1, case[2], case[3], case[3] + 1]:
			if wins < 0:
				continue
			var rows := _rows(case[0], 1, func(number: int) -> Dictionary: return {won = number < wins, round = 5 if number % 2 else 6})
			var output := _report(rows + (_rows("reasoned") if case[0] == "attentive" else []))
			var inside: bool = wins >= case[2] and wins <= case[3]
			_has(output, "%s  %s: %.1f%% ±" % ["OK   " if inside else "FUORI", case[1], 100.0 * wins / 36.0])
			if case[0] == "reasoned" and wins == 26:
				_has(output, "ragionato, sconfitte tra un boss e l'altro: 50.0%; per round: 5: 50.0%, 6: 50.0%")


func test_creatures() -> void:
	var full := func(_number: int) -> Dictionary: return _full_game(FIRST_ROUNDS)
	var output := _report(_rows("reasoned", 1, full) + _rows("random"))
	_has(output, "falena       dal round 14 (14: 100%); la scopre: ragionato 100.0%, a caso 0.0%; in 2.0 round")
	_has(output, "naufrago     dal round 1 (1: 100%)")
	_has(output, "palombaro    dal round 5 (5: 33%, 10: 33%, 15: 33%); la scopre: ragionato 100.0%, a caso 0.0%; in 1.0 round")
	_has(output, "OK     attesa più lunga senza novità: 3 round, dal 11 al 13")
	_has(output, "OK     comuni nuove in ogni blocco: blocco 1 4, blocco 2 2, blocco 3 1")
	_has(output, "OK     round diversi della comune più rara: falena 2.0")
	_has(_report(_rows("reasoned", 1, full)), "N.D.   comuni viste tutte prima del round 14: nessuna partita finita prima")


func test_creature_distribution_out_of_bounds() -> void:
	# Tutto all'inizio: poi solo boss, e nell'ultimo blocco niente di nuovo.
	var early := func(_number: int) -> Dictionary: return _full_game([1, 1, 1, 1, 2, 2, 6])
	var output := _report(_rows("reasoned", 1, early))
	_has(output, "FUORI  attesa più lunga senza novità: 4 round, dal 11 al 14")
	_has(output, "FUORI  comuni nuove in ogni blocco: blocco 1 6, blocco 2 1, blocco 3 0")
	# Una compare in un round solo in metà delle partite e in due nelle altre: 1,5 in media.
	var rare := func(number: int) -> Dictionary:
		var game := _full_game(FIRST_ROUNDS)
		game.appeared[&"polena"] = [6] if number % 2 == 0 else [6, 7]
		return game
	_has(_report(_rows("reasoned", 1, rare)), "FUORI  round diversi della comune più rara: polena 1.5")


## Contano le comuni: il terzo boss arriva solo al round 15. E contano solo le partite finite prima del 14.
func test_all_seen_before_the_end() -> void:
	for case: Array in [
		# [ultimo round, quante comuni viste, atteso]
		[13, 7, "FUORI  comuni viste tutte prima del round 14: 1 partite su 36"],
		[13, 6, "OK     comuni viste tutte prima del round 14: 0 partite su 36"],
		[14, 7, "OK     comuni viste tutte prima del round 14: 0 partite su 35"],
	]:
		var make := func(number: int) -> Dictionary:
			if number > 0:
				return {}
			var seen := {}
			for id: StringName in COMMON.slice(0, case[1]):
				seen[id] = [1]
			return {round = case[0], seen = seen, appeared = seen}
		_has(_report(_rows("random", 1, make)), case[2])


## Un ordine sceglie il migliore e il peggiore su metà dei semi e si misura sull'altra: il caso non pesa.
func test_order_weight() -> void:
	var orders := Simulate.permutations(HEROES)
	var always := func(number: int) -> Dictionary: return {won = Simulate._cell(number).order == orders[2]}
	_has(_report(_rows("reasoned", 2, always), 2), "ordine: +100.0%")
	var lucky := func(number: int) -> Dictionary:
		return {won = Simulate._cell(number).order == orders[2] and number < 36}
	_has(_report(_rows("reasoned", 2, lucky), 2), "ordine: +0.0%")
	ok("ordine: +" not in _report(_rows("reasoned", 1, always)), "con un seme solo non si può misurare")


func test_choices_against_order() -> void:
	var orders := Simulate.permutations(HEROES)
	var reasoned := func(number: int) -> Dictionary: return {won = Simulate._cell(number).order != orders[5]}
	# Cinque ordini vincono sempre e uno mai: l'ordine vale 100 punti. Il caso perde sempre (83,3 punti in
	# meno del ragionato) o vince con uno di quei cinque (66,7 in meno).
	var all_lost := _report(_rows("reasoned", 2, reasoned) + _rows("random", 2), 2)
	_has(all_lost, "OK     scelte in partita rispetto all'ordine: 83% (scelte +83.3% ± 8.7, ordine +100.0%")
	var one_left := func(number: int) -> Dictionary: return {won = Simulate._cell(number).order == orders[0]}
	var output := _report(_rows("reasoned", 2, reasoned) + _rows("random", 2, one_left), 2)
	_has(output, "FUORI  scelte in partita rispetto all'ordine: 67% (scelte +66.7%")


## Senza peso dell'ordine il rapporto non si divide per zero.
func test_choices_without_order_weight() -> void:
	var won := func(_number: int) -> Dictionary: return {won = true}
	var output := _report(_rows("reasoned", 2, won) + _rows("random", 2), 2)
	_has(output, "OK     scelte in partita rispetto all'ordine: l'ordine non pesa (scelte +100.0% ± 0.0, ordine +0.0%")


## Margine per dati appaiati: 3 differenze su 36 danno 8,3 ± 9,2 punti.
func test_weight_of_every_choice() -> void:
	var won := func(_number: int) -> Dictionary: return {won = true}
	var rows := _rows("reasoned", 1, won)
	var losses := {tower = 3, hero = 1, light = 0, cards = 2}
	for part: String in losses:
		rows += _rows("random:" + part, 1, func(number: int) -> Dictionary: return {won = number >= losses[part]})
	var output := _report(rows)
	_has(output, "OK     acquisti del faro a caso: +8.3% ± 9.2")
	_has(output, "FUORI  acquisti dell'eroe a caso: +2.8% ± 5.4")
	_has(output, "FUORI  luce a caso: +0.0% ± 0.0")
	_has(output, "OK     carte a caso: +5.6% ± 7.6")


func test_hero_upgrades() -> void:
	for case: Array in [
		# [vittorie del ragionato, senza, per primo, non obbligatorio, non ignorabile] su 36
		[20, 15, 20, "OK   ", "OK   "], [20, 14, 20, "FUORI", "OK   "],
		[20, 20, 15, "OK   ", "OK   "], [20, 20, 14, "OK   ", "FUORI"],
		# Una partita in più senza comprarlo sta nel margine, otto no.
		[20, 21, 20, "OK   ", "OK   "], [20, 28, 20, "OK   ", "FUORI"],
	]:
		var rows: Array = []
		for i in 3:
			rows += _rows(["reasoned", "never:memoria", "hero_first:memoria"][i], 1,
					func(number: int) -> Dictionary: return {won = number < case[i]})
		var output := _report(rows)
		_has(output, "%s  memoria, rinunciandoci: %s" % [case[3], _points(case[1] - case[0])], str(case))
		_has(output, "%s  memoria, sempre come primo acquisto: %s" % [case[4], _points(case[2] - case[0])], str(case))


func test_hits_at_the_cap() -> void:
	var make := func(number: int) -> Dictionary:
		if number < 18:
			return {hits = [[10, 1], [10, 5]], last_level = [0.0, 0.0]}
		return {hits = [[30, 1], [10, 5], [20, 19]], last_level = [22.0, 20.0] if number == 35 else [0.0, 0.0]}
	var output := _report(_rows("reasoned", 1, make))
	_has(output, "colpi al tetto: blocco 1 5.0%, blocco 2 50.0%, blocco 3 95.0%")
	_has(output, "%s +10.0%% (1 partite su" % Simulate._cell(35).order[2])
	ok("tetto" not in _report(_rows("reasoned")), "senza colpi la parte non c'è")


## Gli Occhi spesi tornano: conservarli può perdere anche di molto, e non è un difetto.
func test_saving_eyes_is_only_information() -> void:
	var output := _report(_rows("reasoned", 1, func(_number: int) -> Dictionary: return {won = true}) + _rows("saving"))
	_has(output, "\n  conservare meno spendere subito: -100.0%")
	ok("±10 punti" not in output, output)


## Ogni parte c'è solo se ci sono i modi che confronta.
func test_only_the_parts_it_has() -> void:
	# [titolo o criterio, modi che servono, ne basta uno]
	var parts := [
		["Vittorie\n", ["reasoned", "random"], true], ["Creature", ["reasoned", "random"], true],
		["ragionato: 0.0%", ["reasoned"], false], ["a caso: 0.0%", ["random"], false],
		["Tabella", ["reasoned"], false], ["Danno al faro", ["reasoned"], false], ["Carte", ["cards"], false],
		["Ordini all'eroe", ["reasoned", "attentive"], false], ["conservare meno", ["reasoned", "saving"], false],
		["Acquisti", ["reasoned", "first:mura"], false],
		["Potenziamenti dell'eroe", ["reasoned", "never:memoria"], false],
		["scelte in partita", ["reasoned", "random"], false], ["carte a caso", ["reasoned", "random:cards"], false],
	]
	for modes: Array in [["reasoned"], ["random"], ["attentive"], ["cards"], ["first:mura", "never:memoria"],
			["reasoned", "random"], ["reasoned", "attentive"], ["reasoned", "saving"], ["reasoned", "first:mura"],
			["reasoned", "never:memoria"], ["reasoned", "random:cards"]]:
		var rows: Array = []
		for mode: String in modes:
			rows += _rows(mode, 2)
		var output := _report(rows, 2)
		for part: Array in parts:
			var has := func(mode: String) -> bool: return mode in modes
			eq(part[0] in output, part[1].any(has) if part[2] else part[1].all(has), "%s: %s" % [modes, part[0]])


func test_wrong_rows() -> void:
	ok(_run_report(_rows("reasoned").slice(1), 1).code != 0, "manca una partita")
	var moved := _rows("random")
	moved[3].bosses = moved[4].bosses
	var result := _run_report(_rows("reasoned") + moved, 1)
	ok(result.code != 0, "le partite confrontate non sono le stesse")
	ok("random: la partita 3" in result.output, result.output)


## Le squadre con un eroe contro quelle senza, e dove rende di più. Con tre eroi soli la parte non c'è.
func test_teams() -> void:
	var make := func(number: int) -> Dictionary:
		var place: int = Simulate._cell(number).order.find(&"cerusico")
		return {won = place in [0, 1] or (place == -1 and number % 2 == 0)}
	var rows := _rows("reasoned", 1, make, 144) + _rows("attentive", 1, Callable(), 144)
	var output := _report(rows, 1, 144)
	_has(output, "Squadre (ragionato)")
	_has(output, "FUORI  cerusico: con 66.7% (1° 100.0%, 2° 100.0%, 3° 0.0%), senza 50.0%: +16.7%")
	_has(output, "FUORI  ogni squadra: da 0.0% (")
	_has(output, "Squadre (attento)")
	_has(output, "\n         ogni squadra: da 0.0% (")
	_has(output, "OK     cerusico: con 0.0% (1° 0.0%, 2° 0.0%, 3° 0.0%), senza 0.0%: +0.0%")
	ok("Squadre" not in _report(_rows("reasoned")))


## Una notte: vittorie per modo e per squadra, e le lune che ne vengono. Il resto del rapporto è della partita libera.
func test_night() -> void:
	# [partite vinte su 100 da ognuna delle due squadre, ragionato dentro, ogni squadra dentro, lune, esito]
	for case: Array in [[100, 90, true, true, 1, "dentro"], [94, 94, true, true, 2, "dentro"], [90, 90, true, true, 2, "dentro"],
			[100, 39, false, false, 4, "FUORI: ragionato, squadra peggiore?"], [80, 80, false, true, 3, "FUORI: ragionato"],
			[85, 85, false, true, 2, "FUORI: ragionato"], [88, 88, false, true, 2, "FUORI: ragionato?"],
			[75, 75, false, true, 3, "FUORI: ragionato"], [60, 60, false, true, 5, "FUORI: ragionato"]]:
		var output := _night_report([["reasoned", case[0], case[1]], ["random", 50, 30]])
		var mean: float = (case[0] + case[1]) / 2.0
		_has(output, "Notte 3, vittorie")
		_has(output, "%s  ragionato: %.1f%% ±" % ["OK   " if case[2] else "FUORI", mean])
		_has(output, "a caso: 40.0% ±")
		_has(output, "%s  squadra peggiore: %s %.1f%% ±" % ["OK   " if case[3] else "FUORI", "Veg-Bec" if case[1] < case[0] else "Bec-Veg", case[1]])
		_has(output, "ogni squadra: Bec-Veg %.1f%% ±" % case[0])
		_has(output, ", Veg-Bec %.1f%% ±" % case[1])
		_has(output, "ogni squadra: Bec-Veg 50.0% ±")
		_has(_line(output, 3), " %d  %s" % [case[4], case[5]], str(case))
		_has(output, "lune: %d" % case[4], str(case))
		for part: String in ["Tabella", "Creature", "Tetto", "tra 70% e 78%"]:
			ok(part not in output, output)
	_has(_night_report([["reasoned", 90, 100]]), "ragionato, sconfitte tra un boss e l'altro: 0.0%; per round: 5: 100.0%")
	ok("lune:" not in _night_report([["random", 50, 30]]), "le lune vengono dal ragionato")


## I traguardi, appena dentro e appena fuori. Con 200 partite la soglia vicina è sempre in dubbio.
func test_targets_of_every_night() -> void:
	for case: Array in [
		# [notte, vittorie su 100 del ragionato, dell'attento, del caso, esito]
		[6, 90, 90, 90, "dentro"], [7, 80, 85, 50, "dentro"], [7, 79, 85, 50, "FUORI: ragionato?"], [14, 92, 97, 50, "dentro"],
		[14, 92, 97, 51, "FUORI: a caso?"], [14, 92, 97, 60, "FUORI: a caso"],
		[14, 93, 98, 0, "FUORI: ragionato?"], [14, 98, 98, 0, "FUORI: ragionato"], [14, 92, 95, 0, "dentro"], [14, 90, 94, 0, "FUORI: attento?"],
		[14, 90, 80, 0, "FUORI: attento"], [15, 72, 77, 40, "dentro"], [15, 72, 77, 41, "FUORI: a caso?"], [22, 85, 90, 60, "FUORI: a caso"],
		[22, 86, 91, 0, "FUORI: ragionato?"], [23, 65, 70, 0, "dentro"], [27, 78, 83, 40, "dentro"], [27, 79, 84, 0, "FUORI: ragionato?"],
		[28, 55, 60, 30, "dentro"], [28, 55, 60, 31, "FUORI: a caso?"], [29, 71, 76, 0, "FUORI: ragionato?"], [30, 55, 60, 0, "dentro"],
		[7, 85, 80, 0, "FUORI: attento"], [15, 71, 76, 0, "FUORI: ragionato?"], [22, 71, 76, 0, "FUORI: ragionato?"],
		[23, 64, 69, 0, "FUORI: ragionato?"], [27, 64, 69, 0, "FUORI: ragionato?"], [28, 54, 59, 0, "FUORI: ragionato?"],
		[29, 70, 75, 0, "dentro"], [30, 71, 76, 0, "FUORI: ragionato?"],
	]:
		var output := _night_report([["reasoned", case[1], case[1]], ["attentive", case[2], case[2]], ["random", case[3], case[3]]], case[0])
		ok(_line(output, case[0]).ends_with("  " + case[4]), "%s\n%s" % [case, output])
	# Nelle ultime tre notti a una squadra basta il 30%.
	for case: Array in [[27, 39, "squadra peggiore?"], [27, 30, "squadra peggiore"], [28, 30, ""], [28, 29, "squadra peggiore?"]]:
		var line := _line(_night_report([["reasoned", 90, case[1]]], case[0]), case[0])
		eq("squadra peggiore" in line, case[2] != "", line)
		ok(line.ends_with(case[2]), line)


## Con poche partite uguali per tutti e due non si sa se l'attento guadagna, e una sola non ferma il rapporto.
func test_few_games_are_doubtful() -> void:
	# [partite, vittorie su 100, se è in dubbio]
	for case: Array in [[1, 0, true], [12, 4, true], [200, 85, false]]:
		var rows := _night_rows([["reasoned", case[1], case[1]], ["attentive", case[1], case[1]]], 14).filter(func(row: Variant) -> bool:
			return row is String or row.number < case[0])
		rows[0] = "night 14 1 %d" % case[0]
		var result := _run_report(rows, 1)
		eq(result.code, 0, result.output)
		var line := _line(result.output, 14)
		eq([line.ends_with("attento"), line.ends_with("attento?")], [not case[2], case[2]], result.output)


## Più notti in una volta: prima una riga l'una, nell'ordine dato, poi i dettagli.
func test_many_nights() -> void:
	var rows := _night_rows([["reasoned", 85, 85]], 12) + _night_rows([["reasoned", 95, 95]], 3)
	var result := _run_report(rows, 1)
	eq(result.code, 0, result.output)
	var lines := Array(result.output.split("\n"))
	var found := [_line(result.output, 12), _line(result.output, 3), "Notte 12, vittorie", "Notte 3, vittorie"].map(
			func(line: String) -> int: return lines.find(line))
	var sorted := found.duplicate()
	sorted.sort()
	eq(found, sorted)
	ok(-1 not in found, result.output)
	# Ne manca una: ci si ferma.
	rows.pop_back()
	result = _run_report(rows, 1)
	ok(result.code != 0 and "199 partite, attese 200" in result.output, result.output)


## La riga di una notte nel riassunto.
func _line(output: String, night: int) -> String:
	for line in output.split("\n"):
		if line.begins_with("%5d " % night):
			return line
	return ""


func _night_report(modes: Array, night := 3) -> String:
	var result := _run_report(_night_rows(modes, night), 1)
	eq(result.code, 0, result.output)
	return result.output


## 200 partite di una notte per ogni [modo, vittorie della prima squadra, della seconda], con le squadre della 3. Le
## altre perse al round 5.
func _night_rows(modes: Array, night: int) -> Array:
	var rows: Array = ["night %d 2 100" % night]
	Simulate.choose_night(3)
	for mode: Array in modes:
		for number in 200:
			@warning_ignore("integer_division")
			var won: bool = number / 2 < mode[1 + number % 2]
			rows.append({mode = mode[0], number = number, won = won, round = 10 if won else 5}.merged(Simulate._cell(number)))
	Simulate.choose_night(0)
	return rows


## `cells` partite per seme, dei tre eroi di sempre o di tutti e quattro, perse al primo round salvo ciò che dice `make`.
func _rows(mode: String, seeds := 1, make := Callable(), cells := 36) -> Array:
	var rows: Array = []
	Simulate.choose_heroes(PackedStringArray(HEROES if cells == 36 else Db.ids(&"personaggi")))
	for number in cells * seeds:
		var row := {
			mode = mode, number = number, won = false, round = 1, offers = [], taken = [], damage = {},
			most_kills = 0, durations = [], growth = [], eyes = [], hits = [[0, 0]], last_level = [0.0, 0.0],
			appeared = {}, seen = {},
		}
		row.merge(Simulate._cell(number))
		if make.is_valid():
			row.merge(make.call(number), true)
		if row.won:
			row.round = 15
		for id in Bestiary.ids():
			for field: String in ["appeared", "seen"]:
				row[field] = row[field].merged({id: []})
		rows.append(row)
	Simulate.choose_heroes(PackedStringArray(Db.ids(&"personaggi")))
	return rows


## Una partita vinta in cui ogni comune compare dal suo round in poi, e ogni boss al suo posto.
func _full_game(first_rounds: Array) -> Dictionary:
	var appeared := {}
	for i in COMMON.size():
		appeared[COMMON[i]] = range(first_rounds[i], 16)
	return {won = true, appeared = appeared, seen = appeared, bosses_appear = true}


func _points(games: int) -> String:
	return "%+.1f%%" % (100.0 * games / 36.0)


func _has(output: String, text: String, msg := "") -> void:
	ok(text in output, "%s: manca «%s» in\n%s" % [msg, text, output])


func _report(rows: Array, seeds := 1, cells := 36) -> String:
	var result := _run_report(rows, seeds, cells)
	eq(result.code, 0, result.output)
	return result.output


## Le righe che non sono partite passano come sono.
func _run_report(rows: Array, seeds: int, cells := 36) -> Dictionary:
	var path := ProjectSettings.globalize_path(temp_dir()).path_join("rows")
	var file := FileAccess.open(path, FileAccess.WRITE)
	for row: Variant in rows:
		if row is String:
			file.store_line(row)
			continue
		if row.get("bosses_appear", false):
			for i in 3:
				row.appeared[row.bosses[i]] = [5 * (i + 1)]
				row.seen[row.bosses[i]] = [5 * (i + 1)]
		file.store_line(JSON.stringify(row))
	file.close()
	# OS.execute passa da una shell, che leggerebbe i $: il comando sta in un file.
	FileAccess.open(path + ".sh", FileAccess.WRITE).store_string('timeout 30 python3 "$1" --seeds "$2" --cells "$4" < "$3"')
	var output := []
	var code := OS.execute("bash", [path + ".sh",
			ProjectSettings.globalize_path("res://").path_join("../tools/sim_report.py"), str(seeds), path, str(cells)], output, true)
	return {code = code, output = output[0]}
