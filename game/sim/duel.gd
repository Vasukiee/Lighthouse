extends SceneTree
## Gioca solo i duelli con le Nemesi e stampa quanto si vince. Uso:
##   godot --headless --path game -s sim/duel.gd -- --make-snap=FILE        prepara le squadre: partite vere, fotografate
##                                                    alla fine dei round 5, 10 e 15 senza il boss. Circa cinque minuti.
##                                                    Con i primi quattro eroi, o con quelli di --heroes=ID,ID,...
##   godot --headless --path game -s sim/duel.gd -- --snap=FILE --nemesis=ID [--players=auto,once,hint,slow,good]
##   godot --headless --path game -s sim/duel.gd -- --alone=200 --nemesis=ID [--players=...]   la rivincita, tante volte
##   godot --headless --path game -s sim/duel.gd -- --vigil=200 [--players=hint] [--part=0/4]   la Veglia in ogni ordine,
##                                                    tante volte; con --part solo una parte degli ordini
##                                                    [--teams=24] [--modes=reasoned,random,idle] [--set=percorso=valore]
## Per ogni tipo di squadra e di giocatore: vittorie per blocco (round 5, 10, 15), durata delle vittorie, momenti giusti.

const MODES: Array[String] = ["reasoned", "random", "idle"]
const GAMES := 144
const FIRST_SEED := 5001
const SHOP_TICKS := 40
## Oltre questi secondi un duello è fermo: la marea avrebbe già deciso.
const LONGEST_S := 240.0


func _initialize() -> void:
	var options := {"make-snap": "", "snap": "", "nemesis": "", "players": "auto,once,hint,slow,good", "teams": "24", "modes": "reasoned,random,idle", "alone": "", "vigil": "", "heroes": ",".join(Db.first_heroes()), "part": "0/1"}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		if parts[0] == "set":
			var change := parts[1].split("=", true, 1)
			Db.override(change[0], JSON.parse_string(change[1]))
		elif parts.size() == 2 and parts[0] in options:
			options[parts[0]] = parts[1]
		else:
			push_error("opzione sconosciuta: " + arg)
			return
	if options["make-snap"] != "":
		_make_snap(options["make-snap"], options.heroes.split(","))
		return
	if options.vigil != "":
		var part: PackedStringArray = options.part.split("/")
		for player: String in options.players.split(","):
			_print_vigils(player, options.vigil.to_int(), part[0].to_int(), part[1].to_int())
		return
	if options.alone != "" and StringName(options.nemesis) in Db.nemesis_ids():
		for player: String in options.players.split(","):
			_print_alone(options.nemesis, player, options.alone.to_int())
		return
	var file := FileAccess.open(options.snap, FileAccess.READ)
	if file == null or StringName(options.nemesis) not in Db.nemesis_ids():
		push_error("servono --snap e --nemesis")
		return
	var snaps: Array = file.get_var()
	for mode: String in options.modes.split(","):
		print("# %s, squadre %s: round 5 | 10 | 15" % [options.nemesis, mode])
		for player: String in options.players.split(","):
			_print_row(snaps, options.nemesis, mode, player, options.teams.to_int())


func _process(_delta: float) -> bool:
	return true


func _print_row(snaps: Array, nemesis: StringName, mode: String, player: StringName, most: int) -> void:
	var line := "  %-5s" % player
	var times: Array[float] = []
	var hits: Array[int] = []
	var ways := {}
	for block in 3:
		var teams := snaps.filter(func(snap: Dictionary) -> bool:
			return snap.mode == mode and snap.block == block and snap.hero == Db.nemesis(nemesis).eroe).slice(0, most)
		var won := 0
		for i in teams.size():
			var d := fight(teams[i].state, nemesis, player, i * 7 + block)
			won += int(d.won)
			ways[d.state.light_mode] = ways.get(d.state.light_mode, Vector2i.ZERO) + Vector2i(int(d.won), 1)
			if d.won:
				times.append(d.t)
			hits.append(d.successes)
		line += " %4d%% (%2d)" % [roundi(100.0 * won / maxi(1, teams.size())), teams.size()]
	times.sort()
	hits.sort()
	@warning_ignore("integer_division")
	line += "   durata %3.0f s, momenti %d" % [times[times.size() / 2] if not times.is_empty() else 0.0, hits[hits.size() / 2] if not hits.is_empty() else 0]
	print(line)


func _print_vigils(player: StringName, times: int, part: int, parts: int) -> void:
	var profile := {nemesi = Nemeses.read({}), veglia = Vigil.read({})}
	profile.nemesi.beaten.assign(Db.nemesis_ids())
	var orders := Nights._arrangements(Db.vigil_ids(), Db.vigil_ids().size())
	for number in orders.size():
		if number % parts != part:
			continue
		var done := 0
		for i in times:
			var s := RunState.new_run(FIRST_SEED + i + number * times)
			Vigil.prepare(s, profile, orders[number][0], orders[number])
			while true:
				var duel := fight(s.to_dict(), s.vigil.nemesis, player, i)
				if not duel.won:
					break
				if not Vigil.has_next(duel.state):
					done += 1
					break
				s = Vigil.next(duel.state, profile)
		print("veglia %-5s %5.1f%% (%d) %s" % [player, 100.0 * done / times, times, ", ".join(orders[number])])


func _print_alone(nemesis: StringName, player: StringName, times: int) -> void:
	var profile := {nemesi = Nemeses.read({}), veglia = Vigil.read({})}
	profile.nemesi.beaten.append(nemesis)
	var won := 0
	for i in times:
		var s := RunState.new_run(FIRST_SEED + i)
		Vigil.prepare(s, profile, nemesis)
		won += int(fight(s.to_dict(), nemesis, player, i).won)
	print("%s da solo  %-5s %3d%% (%d)" % [nemesis, player, roundi(100.0 * won / times), times])


## Un duello intero. `saved` è uno stato di RunState.to_dict().
@warning_ignore("shadowed_global_identifier")
static func fight(saved: Dictionary, nemesis: StringName, player: StringName, seed: int) -> Duel:
	# Le squadre fotografate prima non hanno i campi arrivati dopo.
	var data := saved.duplicate(true)
	RunState.fill_later(data)
	var s := RunState.from_dict(data)
	s.duel = nemesis
	s.seed = hash([s.seed, seed])
	s.standing_order = {}
	var d := Duel.create(s)
	d.record_events = false
	var who := DuelPlayer.create(nemesis, player, seed)
	while not d.finished and d.t < LONGEST_S:
		var order := who.order(d)
		if not order.is_empty():
			d.attacks.obey(order)
		d.step()
	return d


func _make_snap(path: String, heroes: PackedStringArray) -> void:
	const Sim := preload("res://sim/simulate.gd")
	var out: Array = []
	if not Sim.choose_heroes(heroes):
		push_error("eroi sbagliati: " + ",".join(heroes))
		return
	for mode in MODES:
		for number in GAMES:
			var cell: Dictionary = Sim._cell(number)
			var first := Sim._seed(number, FIRST_SEED)
			var bot: RefCounted = Sim._make_bot(mode, first)
			var c := FastController.new()
			c.start(first)
			c.state.boss_order = (cell.bosses as Array[StringName]).duplicate()
			c.choose_order(cell.order)
			while c.state.phase not in [&"won", &"lost"]:
				if c.state.phase == &"card":
					c.choose_card(bot.pick_card(c.state, c.state.offered))
				if not c.state.offered_artifacts.is_empty():
					c.choose_artifact(Sim._pick_artifact(c.state, bot))
				bot.shop(c)
				c.set_light(bot.light(c.state))
				if RoundGen.is_boss_round(c.state.round):
					_photograph(c.state, mode, bot, out)
				c.ignite()
				c.combat.record_events = false
				_play_out(c, bot)
				c.finish_combat()
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_var(out)
	print("%d squadre" % out.size())


## Lo stesso round senza il boss: se il faro resiste, è lo stato con cui comincerebbe il duello.
func _photograph(real: RunState, mode: String, bot: RefCounted, out: Array) -> void:
	var c := RunController.new()
	c.state = RunState.from_dict(real.to_dict())
	c.state.phase = &"combat"
	c.state.standing_order = {}
	var round_def := RoundGen.generate(c.state)
	round_def.bosses = [] as Array[StringName]
	c.combat = Combat.new(c.state, round_def)
	c.combat.record_events = false
	_play_out(c, bot)
	if c.combat.won:
		@warning_ignore("integer_division")
		out.append({mode = mode, hero = c.state.active(), block = (c.state.round - 1) / Db.rules().partita.round_per_blocco,
				state = c.state.to_dict()})


func _play_out(c: RunController, bot: RefCounted) -> void:
	while not c.combat.finished:
		c.combat.step()
		if c.combat.tick % SHOP_TICKS == 0 and not c.combat.finished:
			bot.shop(c)
