extends SceneTree
## Controlla le partite dell'Esperto che stanno in data/esperto.json: ognuna va bene solo se con ogni squadra permessa si
## trova almeno un modo di vincerla, e se chi non tocca niente la perde sempre. Va rifatto se cambia un numero del gioco.
## Uso: godot --headless --path game -s sim/winnable.gd -- NOTTE [DA A] [MODI]
## La notte è quella della campagna, DA e A sono posti nell'elenco. MODI è un file {"partita": [tentativo, ...]} con il
## tentativo che vince con ogni squadra, dove si sa già: si comincia da quello. Per ogni partita scrive "sì" o "no", la
## notte, il numero e la squadra che non va, -1 se nessuna.

const Sim := preload("res://sim/simulate.gd")
## Quanti modi di giocare si provano con ogni squadra prima di arrendersi.
const TRIES := 60


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not args[0].is_valid_int():
		push_error("servono NOTTE [DA A] [MODI]")
		return
	var base := args[0].to_int()
	var draws: Array = Db.expert_night(base).partite.keys()
	var ways := {}
	if args.size() % 2 == 0:
		ways = JSON.parse_string(FileAccess.get_file_as_string(args[-1]))
	var to := args[2].to_int() if args.size() > 2 else draws.size()
	for i in range(args[1].to_int() if args.size() > 2 else 0, to):
		var known: Dictionary[int, int] = {}
		for attempt: float in ways.get(draws[i], []):
			known[known.size()] = int(attempt)
		# Il seme i pesca la partita al posto i, con la sua salute.
		var loser := losing_team(Expert.number(base), i, TRIES, known)
		print("%s %d %s %d" % ["sì" if loser < 0 else "no", base, draws[i], loser])


func _process(_delta: float) -> bool:
	return true


## La prima squadra con cui una partita non va bene, -1 se nessuna: chi non tocca niente la vince, o in `tries` modi di
## giocarla non la vince nessuno. `known` dice con quale tentativo ha già vinto ognuna: si comincia da quello.
@warning_ignore("shadowed_global_identifier")
static func losing_team(night: int, seed: int, tries: int, known: Dictionary[int, int] = {}) -> int:
	var teams := Nights.teams(night)
	for i in teams.size():
		var attempts := range(tries)
		if known.has(i):
			attempts.erase(known[i])
			attempts.push_front(known[i])
		if not attempts.any(func(attempt: int) -> bool:
				return _wins(night, seed, teams[i], vary(BotAttentive.new(), Expert.draw(night, seed), attempt))):
			return i
	# Per ultimo: perde quasi sempre, e per le partite già scartate non serve chiederlo.
	for i in teams.size():
		if _wins(night, seed, teams[i], BotIdle.new()):
			return i
	return -1


## Lo stesso giocatore al tentativo `attempt`. Il primo è quello di sempre, gli altri cambiano carte, acquisti e luce.
static func vary(bot: BotReasoned, number: int, attempt: int) -> BotReasoned:
	if attempt == 0:
		return bot
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([number, attempt, "winnable"])
	# Le carte migliori restano davanti, mescolate a gruppi.
	var ranking: Array[StringName] = []
	var usual: Array[StringName] = bot.ranking.filter(func(id: StringName) -> bool: return id not in BotReasoned.LATE_CARDS)
	for i in range(0, usual.size(), 10):
		ranking.append_array(RunState.shuffled(usual.slice(i, i + 10), rng))
	bot.ranking = ranking + BotReasoned.LATE_CARDS
	bot.rotation = RunState.shuffled(bot.rotation, rng)
	bot.reads_preview = rng.randf() < 0.7
	for id: StringName in bot.light_by_character:
		if rng.randf() < 0.3:
			bot.light_by_character[id] = Db.LIGHT_MODES[rng.randi_range(0, Db.LIGHT_MODES.size() - 1)]
	if rng.randf() < 0.3:
		bot.plan.reverse()
	return bot


@warning_ignore("shadowed_global_identifier")
static func _wins(night: int, seed: int, team: Array[StringName], bot: RefCounted) -> bool:
	return Sim.play(FastController.new(), seed, team, Nights.bosses(night), bot, night).won
