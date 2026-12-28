extends TestCase
## Chi non dà ordini gioca esattamente come prima che gli ordini esistessero.

## Ricavate dal codice del commit 8786bba, prima degli ordini: per ogni combattimento, quanti eventi, il
## passo finale e l'impronta di tutti gli eventi con lo stato alla fine. Dipendono dai valori dei dati:
## prima di cambiarli questo test deve passare, poi si ricopia ciò che dice di aver ottenuto.
## Ricopiate l'ultima volta con il bilanciamento, che ha cambiato quasi tutti i valori: prima passava.
const EXPECTED := {
	"becchino ": [109, 709, "b264e06fbc02438f"],
	"becchino palombaro": [96, 828, "f42a97ad8462e00e"],
	"becchino soffio": [110, 828, "d504c13df88a583f"],
	"becchino banco": [169, 828, "c80a5d5e140b75ae"],
	"veggente ": [111, 655, "0abc2d012bb35849"],
	"veggente palombaro": [103, 771, "410b6e60b48a1aa5"],
	"veggente soffio": [117, 771, "3c2a8e7f49f01f7a"],
	"veggente banco": [151, 772, "5fb2e7ae85f58e4e"],
	"guardiano ": [130, 745, "b996af018439d9ff"],
	"guardiano palombaro": [127, 888, "7e07033c45fc9c32"],
	"guardiano soffio": [127, 878, "047c37c0e5aa6a69"],
	"guardiano banco": [165, 888, "665163f105f06a2e"],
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
