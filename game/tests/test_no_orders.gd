extends TestCase
## Chi non dà ordini gioca esattamente come prima che gli ordini esistessero.

## Ricavate la prima volta dal codice del commit 8786bba, prima degli ordini: per ogni combattimento, quanti
## eventi, il passo finale e l'impronta di tutti gli eventi con lo stato alla fine. Dipendono dai valori dei
## dati: prima di cambiarli questo test deve passare, poi si ricopia ciò che dice di aver ottenuto.
## Ricopiate l'ultima volta con le fasce di luce, che hanno cambiato regole e valori: da allora il confronto è
## con la prima versione delle fasce, non più con quel commit. Poi con il bilanciamento della 0.5, che ha cambiato
## solo la salute dei nemici: prima di cambiarla il test passava. Nella 0.5.1 solo il Guardiano contro i boss, che
## da allora guarda prima il Cuore. Nella 0.6 solo quelli con il Guardiano, dove adesso vale l'Epitaffio: senza la
## carta restano quelli di prima, vedi SLEEPING. Nella 0.6.1 tutti quelli in cui il Guardiano aiuta, per la Risacca
## condivisa, e quelli con una Polena, che aspetta prima di lanciare: con `vicino_m` e `attesa_s` a zero il test passava.
## Nella 0.7 solo quelli in cui combatte la Veggente, per le Visioni: con `per_morte` a zero e il premio di prima il test passava.
## Nella 0.8.2 solo la Veggente contro Palombaro e Soffio, perché colpisce prima chi è già al faro: senza quella riga il
## test passava. La salute che nella partita libera cresce di più qui resta quella di prima, vedi _fight().
const EXPECTED := {
	"becchino ": [141, 715, "89a6de15ae689757"],
	"becchino palombaro": [136, 866, "29f80a7599176756"],
	"becchino soffio": [138, 866, "8c18896ace403fdc"],
	"becchino banco": [226, 866, "1b3616112cf6bb42"],
	"veggente ": [132, 648, "590ad430e7259d09"],
	"veggente palombaro": [117, 723, "2f8bdcfdb96fd973"],
	"veggente soffio": [124, 723, "b85d0314fdd1ee81"],
	"veggente banco": [182, 723, "59047a6873eac8e6"],
	"guardiano ": [103, 642, "b6b152795db6050d"],
	"guardiano palombaro": [129, 723, "4a54ac124ea64b06"],
	"guardiano soffio": [129, 743, "c98fd3e4276fc702"],
	"guardiano banco": [185, 723, "33bb3aa97a2a039b"],
}


## Quelli con il Guardiano nella 0.5.1, quando con lui l'Epitaffio dormiva. Il primo ha una Polena: è della 0.6.1.
const SLEEPING := {
	&"": [101, 642, "9d058f761778b57b"],
	&"palombaro": [117, 743, "9febcc197562bbf0"],
	&"soffio": [115, 743, "76d52e3a6af0a813"],
	&"banco": [168, 723, "4459bc0d2019d53d"],
}


## I tre eroi che c'erano già: senza il Cerusico in squadra ogni combattimento resta quello di prima di lui.
const HEROES: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]


func test_every_event_is_the_same() -> void:
	for hero in HEROES:
		for boss: StringName in [&"", &"palombaro", &"soffio", &"banco"]:
			var label := "%s %s" % [hero, boss]
			eq(_fight(hero, boss), EXPECTED.get(label), label)


func test_only_the_card_changed() -> void:
	for boss: StringName in SLEEPING:
		eq(_fight(&"guardiano", boss, [&"occhio_nel_buio"]), SLEEPING[boss], boss)


## Un round intero, normale o con un boss, con carte e potenziamenti che toccano quasi tutte le regole.
func _fight(hero: StringName, boss: StringName, cards: Array = [&"epitaffio", &"occhio_nel_buio"]) -> Array:
	Db.override("regole.nemici.crescita_salute_libera", 0.09)
	var s := RunState.new_run(11)
	s.char_order.assign(HEROES.filter(func(id: StringName) -> bool: return id != hero))
	s.char_order.insert(1, hero)
	s.round = 8 if boss == &"" else 10
	if boss != &"":
		s.boss_order.erase(boss)
		s.boss_order.insert(1, boss)
	s.phase = &"combat"
	s.cards.assign(cards)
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
	Db.reset()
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
