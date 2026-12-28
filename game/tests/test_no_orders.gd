extends TestCase
## Chi non dà ordini gioca esattamente come prima che gli ordini esistessero.

## Ricavate dal codice del commit 8786bba, prima degli ordini: per ogni combattimento, quanti eventi, il
## passo finale e l'impronta di tutti gli eventi con lo stato alla fine. Dipendono dai valori dei dati:
## prima di cambiarli questo test deve passare, poi si ricopia ciò che dice di aver ottenuto.
const EXPECTED := {
	"becchino ": [114, 787, "05e70c2ddaf19a5b"],
	"becchino palombaro": [104, 920, "f215e59f88e91640"],
	"becchino soffio": [112, 967, "58d56d3628638020"],
	"becchino banco": [235, 1064, "83a798f2b575acb1"],
	"veggente ": [112, 733, "32918aecb6c76922"],
	"veggente palombaro": [108, 770, "8099ed8379ce3adc"],
	"veggente soffio": [108, 770, "9f0f3dc3b001f645"],
	"veggente banco": [250, 815, "c84408133f8246fd"],
	"guardiano ": [100, 777, "15d39fa3816c3ed8"],
	"guardiano palombaro": [96, 918, "8e3f3b530d319b84"],
	"guardiano soffio": [108, 981, "9211db05ddea6817"],
	"guardiano banco": [178, 1018, "0987b144a4376629"],
}


func test_every_event_is_the_same() -> void:
	for hero in Db.ids(&"personaggi"):
		for boss: StringName in [&"", &"palombaro", &"soffio", &"banco"]:
			var label := "%s %s" % [hero, boss]
			eq(_fight(hero, boss), EXPECTED.get(label), label)


## Un round intero, normale o con un boss, con carte e potenziamenti che toccano quasi tutte le regole.
func _fight(hero: StringName, boss: StringName) -> Array:
	var s := RunState.new_run(11)
	s.char_order.assign(Db.ids(&"personaggi").filter(func(id: StringName) -> bool: return id != hero))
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
	s.light = 6.6
	var c := Combat.new(s, RoundGen.generate(s))
	var lines := PackedStringArray()
	while not c.finished:
		c.step()
		for event in c.events:
			lines.append("%d %s" % [c.tick, _written(event)])
		c.events.clear()
	var totals: Dictionary = s.stats.damage_by_char
	lines.append("%.6f %d %d %s %s" % [s.hp, s.oil, s.eyes, s.growth.values().map(_rounded), totals.values().map(_rounded)])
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
