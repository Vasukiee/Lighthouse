extends TestCase
## Chi non dà ordini gioca esattamente come prima che gli ordini esistessero.

## Ricavate la prima volta dal codice del commit 8786bba, prima degli ordini: per ogni combattimento, quanti
## eventi, il passo finale e l'impronta di tutti gli eventi con lo stato alla fine. Dipendono dai valori dei
## dati: prima di cambiarli questo test deve passare, poi si ricopia ciò che dice di aver ottenuto.
## Ricopiate l'ultima volta con le fasce di luce, che hanno cambiato regole e valori: da allora il confronto è
## con la prima versione delle fasce, non più con quel commit.
const EXPECTED := {
	"becchino ": [162, 715, "c09ead3c492614d4"],
	"becchino palombaro": [139, 834, "8ce4a05c5cdb8fd9"],
	"becchino soffio": [144, 834, "a3edd75ebd16dc52"],
	"becchino banco": [233, 834, "e477b25890c72811"],
	"veggente ": [119, 620, "7a354156cbb6f4b7"],
	"veggente palombaro": [124, 723, "3be694917733bd83"],
	"veggente soffio": [133, 723, "5eef34bf81727fee"],
	"veggente banco": [201, 723, "8bf66967a7692e38"],
	"guardiano ": [94, 642, "adb153a0397bb398"],
	"guardiano palombaro": [109, 743, "e2fa9212cd185fda"],
	"guardiano soffio": [112, 723, "62b4b561cea3f466"],
	"guardiano banco": [165, 717, "dd04053a86bbc087"],
}


## I tre eroi che c'erano già: senza il Cerusico in squadra ogni combattimento resta quello di prima di lui.
const HEROES: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]


func test_every_event_is_the_same() -> void:
	for hero in HEROES:
		for boss: StringName in [&"", &"palombaro", &"soffio", &"banco"]:
			var label := "%s %s" % [hero, boss]
			eq(_fight(hero, boss), EXPECTED.get(label), label)


## Un round intero, normale o con un boss, con carte e potenziamenti che toccano quasi tutte le regole.
func _fight(hero: StringName, boss: StringName) -> Array:
	var s := RunState.new_run(11)
	s.char_order.assign(HEROES.filter(func(id: StringName) -> bool: return id != hero))
	s.char_order.insert(1, hero)
	s.round = 8 if boss == &"" else 10
	if boss != &"":
		s.boss_order.erase(boss)
		s.boss_order.insert(1, boss)
	s.phase = &"combat"
	s.cards.assign([&"epitaffio", &"occhio_nel_buio"])
	for id: StringName in s.upgrades:
		s.upgrades[id] = 1
	for id in Db.hero_upgrades_of(hero):
		s.hero_upgrades[id] = 1
	for id: StringName in s.growth:
		s.growth[id] = 0.4
	# Nessuno perde a metà: ogni combattimento arriva in fondo.
	s.hp = 1e5
	s.light_mode = &"larga"
	var c := Combat.new(s, RoundGen.generate(s))
	var lines := PackedStringArray()
	while not c.finished:
		c.step()
		for event in c.events:
			lines.append("%d %s" % [c.tick, _written(event)])
		c.events.clear()
	var totals: Dictionary = s.stats.damage_by_char
	var growth := HEROES.map(func(id: StringName) -> String: return _rounded(s.growth[id]))
	lines.append("%.6f %d %d %s %s" % [s.hp, s.oil, s.eyes, growth, totals.values().map(_rounded)])
	return [lines.size() - 1, c.tick, "\n".join(lines).sha256_text().left(16)]


func _written(event: Dictionary) -> String:
	var parts := PackedStringArray()
	for key: String in event:
		if event[key] is Enemy:
			var e: Enemy = event[key]
			parts.append("%s %s %.6f %.6f %.6f" % [key, e.kind, e.angle, e.r, e.max_hp])
		else:
			parts.append("%s %s" % [key, _rounded(event[key])])
	return " ".join(parts)


func _rounded(value: Variant) -> String:
	return "%.6f" % value if value is float else str(value)
