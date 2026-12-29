extends TestCase
## Le regole delle notti 7-30 non toccano la partita libera né le notti 1-6: stessi eventi, stesse proposte e
## salvataggi che si riprendono.

## Per ogni notte, 0 la partita libera, l'impronta di due partite, ricavata dal codice della 0.6.1. Gli eroi restano
## spenti e la salute non c'è: cambiando loro o la salute dei nemici deve restare uguale.
const EXPECTED: Array = [
	["42e2d730cf6ac37b", "cff572eb1b705081"], ["b90fbbb33d699360", "7d108200ffa91ee0"],
	["5c5840e427c8d910", "9b6b96df29f26e61"], ["a582ca9da2799268", "e975bd8bb857a0e0"],
	["7731af8a69472d90", "a6182e65743baade"], ["8bf5bf1a9e1f90e8", "9a83706cd67ad37b"],
	["e217c82db6ecdf99", "abf787a80f077058"],
]
const STEPS := 600


func test_events_and_offers_are_the_same() -> void:
	for night in EXPECTED.size():
		eq([_print_of(night, 21), _print_of(night, 22)], EXPECTED[night], "notte %d" % night)


## Le carte e gli artefatti di tutta la partita, e tutto ciò che succede nel terzo e nell'ultimo round di ogni blocco.
func _print_of(night: int, number: int) -> String:
	var s := RunState.new_run(number, night)
	var teams := Nights.teams(night)
	s.char_order.assign(teams[number % teams.size()])
	var lines := PackedStringArray([str([s.boss_order, s.light_mode, s.oil, s.hp])])
	for i in s.total_rounds():
		s.round = i + 1
		if i % 5 == 0:
			lines.append(str(Deck.offer(s)))
			Deck.redraw(s)
			lines.append(str(s.offered))
			Deck.take(s, s.offered[number % 3])
			s.cards.clear()
			s.char_card = &""
		Artifacts.offer(s)
		lines.append(str(s.offered_artifacts))
		Artifacts.take(s, s.offered_artifacts[0] if not s.offered_artifacts.is_empty() else &"")
		if i % 5 in [2, 4]:
			_fight(s, lines)
	return "\n".join(lines).sha256_text().left(16)


func _fight(s: RunState, lines: PackedStringArray) -> void:
	s.hp = 1e5
	var c := Combat.new(s, RoundGen.generate(s))
	c.attackers_enabled = false
	for i in STEPS:
		c.step()
		for event in c.events:
			var e: Enemy = event.get("enemy")
			var who: Array = [] if e == null else [e.kind, "%.6f %.6f" % [e.angle, e.r]]
			lines.append("%d %s %d %s" % [c.tick, event.type, event.uid, who])
		c.events.clear()


## Salvate davvero dalla 0.6.1 al decimo round, in preparazione e a metà del combattimento con il boss: la partita
## libera con un cambio di carte e la notte 6 anche con acquisti e un artefatto usato.
func test_runs_of_the_0_6_1_go_on() -> void:
	for name: String in ["versione_2_0.6.1", "notte_versione_1_0.6.1"]:
		var campaign := name.begins_with("notte")
		for phase: String in ["preparazione", "combattimento"]:
			var store := SaveStore.new(temp_dir())
			FileAccess.open(temp_dir().path_join(SaveStore.NIGHT_FILE if campaign else SaveStore.RUN_FILE), FileAccess.WRITE) \
					.store_buffer(FileAccess.get_file_as_bytes("res://tests/salvataggi/%s_%s.dat" % [name, phase]))
			var c := RunController.new(store)
			var label := "%s, %s" % [name, phase]
			eq(c.resume(campaign), true, "%s: %s" % [label, store.last_error])
			eq([c.state.night, c.state.round, c.state.redrawn], [6 if campaign else 0, 10, true], label)
			if phase == "preparazione":
				eq([c.state.phase, c.ignite()], [&"prep", true], label)
			else:
				eq([c.state.phase, c.combat.tick], [&"combat", 300], label)
			c.state.hp = 1e5
			while not c.combat.finished:
				c.combat.step()
			c.finish_combat()
			eq(c.state.phase, &"won" if campaign else &"card", label)
