extends TestCase
## I valori attesi sono quelli della spec, sezioni 4-8.
## Il confronto tra dizionari distingue int e float, quindi prova anche i tipi.


func test_values() -> void:
	eq(Db.validate(), PackedStringArray())
	eq(Db.character(&"veggente").danno, 20)
	near(Db.character(&"becchino").colpi_s, 1.25)
	eq(Db.enemy(&"granchio").salute, 85)
	eq(Db.enemy(&"larva").danno, 3)
	eq(Db.upgrade(&"riserva").costi, [15, 25, 35, 45, 55])
	eq(Db.ids(&"carte").size(), 56)
	eq(typeof(Db.upgrade(&"mura").costi[0]), TYPE_INT)
	eq(Db.achievement(&"mietitura"), {nascosto = false, uccisioni = 14, secondi = 10.0})
	eq(typeof(Db.ids(&"nemici")[0]), TYPE_STRING_NAME)


func test_ids() -> void:
	eq(Db.ids(&"personaggi"), [&"becchino", &"veggente", &"guardiano", &"cerusico", &"pescatore", &"cieco"])
	eq(Db.first_heroes(), [&"becchino", &"veggente", &"guardiano", &"cerusico"])
	eq(Db.ids(&"nemici"), [&"naufrago", &"levriero", &"grappolo", &"larva", &"polena", &"granchio", &"falena",
			&"rematore", &"calafato"])
	eq(Db.ids(&"boss"), [&"palombaro", &"soffio", &"banco", &"nenia", &"relitto"])
	eq(Db.first_bosses(), [&"palombaro", &"soffio", &"banco"])
	eq(Db.ids(&"potenziamenti"), [&"mura", &"riparazione", &"lente", &"sale", &"riserva"])
	eq(Db.ids(&"carte"), [
		&"doppia_pala", &"fame_di_terra", &"fossa_comune", &"terzo_occhio", &"sguardo_lungo",
		&"presagio", &"cristallo", &"stoppino_corto", &"turno_di_notte",
		&"emostasi", &"ricucire", &"mano_ferma", &"epitaffio",
		&"nome_sulla_lapide", &"fossa_luminosa", &"ultimo_metro", &"faro_puntato", &"occhio_nel_buio",
		&"terra_di_sutura", &"ossa_e_filo", &"diagnosi", &"sangue_amaro", &"marea_calma", &"luce_pulita",
		&"olio_nero", &"debito", &"notte_corta", &"voci_nella_nebbia", &"vetro_incrinato", &"occhi_chiusi",
		&"falo", &"fiocina_passante", &"due_ami", &"acque_basse", &"fondale_molle", &"cimitero_di_mare", &"acque_ferme",
		&"sangue_nell_acqua", &"strappo", &"acqua_nera", &"pescato_fresco", &"cima_di_salvataggio", &"roba_altrui",
		&"udito_fine", &"penombra", &"notte_lunga", &"sepolti_al_buio", &"passi_nel_fango", &"sguardo_cieco", &"voci_lontane",
		&"lume_basso", &"prima_del_raggio", &"bende_nere", &"notte_quieta", &"pesca_notturna", &"passi_in_corsa"])


func test_rules() -> void:
	eq(Db.rules(), {
		partita = {round_totali = 15, round_per_blocco = 5},
		faro = {salute = 70, recupero = 2},
		olio = {iniziale = 20, fine_round = 15},
		luce = {comparsa_m = 14.0, bordo_m = 0.5, effettiva_min_m = 3.0, modi = {
			stretta = {raggio_m = 4.0, forza = 2.0},
			media = {raggio_m = 6.0, forza = 1.5},
			larga = {raggio_m = 8.0, forza = 1.0},
		}},
		fasce = {cuore_m = 4.0, bordo_m = 2.0, bonus_danno = 0.3, spinta_m_s = 6.0},
		crescita = {bonus_per_round = 0.02, passiva_piena = 1.5},
		limiti = {moltiplicatore_colpo = 3.0, danno_subito = 0.5, rallentamento = 0.6, mani_s = 3.0,
				risacca_m = 3.0, risacca_fino_a_m = 12.0, riparazione = 60.0, rete_s = 1.0, rete_boss_s = 0.5, rete_salute = 0.08, rete_salute_boss = 0.02, dito_m = 0.8},
		nemici = {crescita_salute = {libera = 0.235, campagna = 0.09}, contatto_m = 0.5},
		mare = {per_punto = 0.005, pesi = {becchino = [1.0, 2.0, 7.0], veggente = [6.0, 6.0, 2.0], guardiano = [2.0, -2.0, -4.0],
				cerusico = [0.0, 0.0, -4.0], pescatore = [-3.0, 0.0, 4.0], cieco = [-3.0, -2.0, -2.0]},
				coppie = [{di = [&"veggente", &"guardiano"], punti = -6}, {di = [&"guardiano", &"cieco"], punti = 3}],
				vittorie = 5, altro_ordine = 0.25, occhi_max = 2, per_occhio = 0.01},
		boss = {moltiplicatori_salute = [1.0, 1.3, 1.8, 1.8]},
		composizione = {base = 9.0, per_round = {libera = 0.7, campagna = 1.4}, quota_con_boss = 0.5, gruppi = 3, pausa_gruppi_s = 12.0,
				durata_gruppo_s = 2.0, ventaglio_gradi = 12.0, tipi_max = 3, nuovi_max = 3, quota_limitati = 0.25},
		marea = {inizio_s = 90.0, danno_s = 2.0, aumento = 1.0, aumento_ogni_s = 5.0},
		bestiario = {uccisioni = 15, uccisioni_boss = 2},
		artefatti = {ai_round = [3, 8, 13], proposte = 2, sotto_salute = 0.3, lascia = {salute = [30, 30, 40], olio = [15, 20, 30]}},
		campagna = {notti = 30, scorta = {salute = 30, olio = 20, dopo_sconfitte = 3}, boss_insieme = {"2": 0.42, "3": 0.3}, esperto = {colpo = 2.0}},
	})


func test_characters() -> void:
	eq(Db.character(&"becchino"), {
		danno = 30, colpi_s = 1.25, bersaglio = &"vicino", fascia = &"cuore",
		abilita = {id = &"fossa", attesa_s = 12.0, durata_s = 3.0, durata_boss_s = 2.0, nemici = 3},
		crescita = {id = &"anime", per_morte = 0.02, bonus_danno = 0.5, attesa_s = 6.0},
		passiva = {id = &"mani", durata_s = 1.0, durata_boss_s = 0.5},
	})
	eq(Db.character(&"veggente"), {
		danno = 20, colpi_s = 2.0, bersaglio = &"piu_salute", fascia = &"centro",
		abilita = {id = &"fissare", per_colpo = 0.1, bonus_max = 1.0},
		crescita = {id = &"visioni", per_colpo = 0.015, dal_colpo = 2, per_morte = 0.03, bonus_danno = 0.5},
		passiva = {id = &"marchio", danno_subito = 0.2},
	})
	eq(Db.character(&"guardiano"), {
		danno = 24, colpi_s = 1.0, bersaglio = &"bordo", fascia = &"bordo", mezza_larghezza_m = 0.5, nemici = 3,
		abilita = {id = &"lama_di_luce", per_nemico = 0.15},
		crescita = {id = &"veglia", per_morte = 0.03, bonus_danno = 0.5, nemici_extra = 2},
		passiva = {id = &"risacca", spinta_m = 1.5, spinta_boss_m = 0.75, vicino_m = 3.0},
	})
	eq(Db.character(&"cerusico"), {
		danno = 25, colpi_s = 1.5, bersaglio = &"meno_salute", fascia = &"cuore",
		abilita = {id = &"sutura", ripara = 2.0, tetto = 30.0},
		crescita = {id = &"quiete", al_secondo = 0.01, bonus_danno = 0.5, bonus_sutura = 1.0},
		passiva = {id = &"rattoppo", al_secondo = 0.5, tetto = 30.0},
	})
	eq(Db.character(&"pescatore"), {
		danno = 60, colpi_s = 0.75, bersaglio = &"vicino_finche_muore", fascia = &"bordo", dopo_campagna = true,
		abilita = {id = &"amo", attesa_s = 8.0, attesa_min_s = 3.0, durata_s = 2.0, durata_boss_s = 1.5, a_vuoto_s = 1.0,
				a_vuoto_boss_s = 0.5, fiato_s = 2.0, appeso = 0.1, scatto_s = 1.0, tira_s = 1.0, fino_a_m = 4.0,
				dentro_m = 0.5},
		crescita = {id = &"pescata", per_scatto = 0.15, per_pescato = 0.05, per_colpo = 0.005, bonus_danno = 0.5, attesa_s = 5.0},
		passiva = {id = &"rete", durata_s = 0.7, durata_boss_s = 0.25, quota_salute = 0.02, quota_salute_boss = 0.01},
	})
	eq(Db.character(&"cieco"), {
		danno = 30, colpi_s = 1.25, bersaglio = &"buio", fascia = &"buio", sente_m = 9.0, oltre_luce_m = 2.0, dopo_campagna = true, mappe_vinte = 3,
		abilita = {id = &"spegni", attesa_s = 21.0, durata_s = 3.0},
		crescita = {id = &"silenzio", per_morte = 0.008, bonus_danno = 0.5, attesa_s = 15.0, stretta = 0.5, media = 1.0, larga = 1.5},
		passiva = {id = &"dito", oltre_luce_m = 0.5},
	})


func test_enemies() -> void:
	# salute, velocità, danno, intervallo tra i colpi, olio
	var expected := {
		naufrago = [26, 1.0, 10, 1.5, 1], levriero = [18, 2.0, 12, 1.5, 1], grappolo = [40, 0.8, 12, 1.5, 1],
		larva = [10, 1.2, 3, 1.5, 0], polena = [45, 1.4, 3, 3.0, 1], granchio = [85, 0.6, 16, 1.5, 1],
		falena = [24, 1.2, 3, 1.5, 1],
	}
	for id: StringName in expected:
		var enemy := Db.enemy(id)
		eq([enemy.salute, enemy.velocita, enemy.danno, enemy.intervallo_s, enemy.olio], expected[id], id)
	# primo round, peso nella composizione, limite di un quarto, presente in ogni round da lì in poi
	var rounds := {
		naufrago = [1, 1, false, false], levriero = [2, 1, false, false], grappolo = [4, 2, true, false],
		polena = [6, 1, true, false], granchio = [8, 1, false, false], falena = [14, 1, false, true],
	}
	for id: String in rounds:
		var enemy := Db.enemy(id)
		eq([enemy.dal_round, enemy.peso, enemy.limitato, enemy.garantito], rounds[id], id)
	ok(not Db.enemy(&"larva").has("dal_round"), "la larva nasce solo dal Grappolo e dal Banco")
	eq(Db.enemy(&"grappolo").figlio, &"larva")
	eq(Db.enemy(&"grappolo").figli, 3)
	eq(Db.enemy(&"polena").arresto_m, 1.0)
	eq(Db.enemy(&"polena").attesa_s, 1.0)
	eq(Db.enemy(&"granchio").corazza, 3)
	eq(Db.enemy(&"granchio").danno_minimo, 1)
	eq(Db.enemy(&"falena").accorcia_m, 0.5)
	eq(Db.enemy(&"falena").accorcia_max_m, 2.0)


func test_bosses() -> void:
	var expected := {
		palombaro = [957, 0.6, 21, 2.0, 30], soffio = [810, 0.6, 21, 2.0, 30], banco = [660, 0.6, 13, 2.0, 30],
	}
	for id: StringName in Db.first_bosses():
		var boss := Db.boss(id)
		eq([boss.salute, boss.velocita, boss.danno, boss.intervallo_s, boss.olio], expected[id], id)
	eq(Db.boss(&"soffio").accorcia_m, 2.0)
	eq(Db.boss(&"soffio").accorcia_ogni_s, 9.0)
	eq(Db.boss(&"soffio").accorcia_durata_s, 4.0)
	eq(Db.boss(&"banco").figlio, &"larva")
	eq(Db.boss(&"banco").figli, 1)
	eq(Db.boss(&"palombaro").torna, {"sotto_salute": [0.5], "da_m": 11.0, "velocita": 1.5, "lato_gradi": [90.0, 270.0]})
	eq(Db.boss(&"soffio").fiato, {"dura_s": 3.0, "quota": 1.4, "danno_subito": 0.4})
	eq(Db.boss(&"banco").divide, {"volte": 2, "apertura_gradi": [60.0, 30.0], "forza": 0.6})


func test_upgrades() -> void:
	const COSTS := [20, 35, 50, 70, 90]
	eq(Db.upgrade(&"mura"), {costi = COSTS, salute = 35})
	eq(Db.upgrade(&"riparazione"), {costi = COSTS, salute = 7})
	eq(Db.upgrade(&"lente"), {costi = COSTS, raggio_m = 0.4})
	eq(Db.upgrade(&"sale"), {costi = COSTS, rallentamento = 0.1, fascia_m = 2.0})
	eq(Db.upgrade(&"riserva"), {costi = [15, 25, 35, 45, 55], olio = 6})


func test_hero_upgrades() -> void:
	const COSTS := [20, 50, 90]
	var expected := {
		&"pala_affilata": {eroe = &"becchino", bonus_danno = 0.25},
		&"fossa_profonda": {eroe = &"becchino", durata_s = 0.5, nemici = 1},
		&"anime_inquiete": {eroe = &"becchino", per_morte = 0.01},
		&"sguardo_ardente": {eroe = &"veggente", bonus_danno = 0.2},
		&"pupilla_fissa": {eroe = &"veggente", per_colpo = 0.03},
		&"memoria": {eroe = &"veggente", quota_mantenuta = 0.15, quota_max = 0.75},
		&"lampada_rovente": {eroe = &"guardiano", bonus_danno = 0.15},
		&"raggio_lungo": {eroe = &"guardiano", nemici_extra = 1, mezza_larghezza_m = 0.1},
		&"fuoco_vivo": {eroe = &"guardiano", per_nemico = 0.05},
		&"bisturi_affilato": {eroe = &"cerusico", bonus_danno = 0.25},
		&"filo_doppio": {eroe = &"cerusico", ripara = 1.0, tetto = 5.0},
		&"sangue_freddo": {eroe = &"cerusico", al_secondo = 0.003},
		&"punta_dentata": {eroe = &"pescatore", bonus_danno = 0.25},
		&"lenza_corta": {eroe = &"pescatore", attesa_s = 1.0},
		&"mani_callose": {eroe = &"pescatore", per_scatto = 0.05},
		&"orecchio_teso": {eroe = &"cieco", bonus_danno = 0.25},
		&"stoppino_bagnato": {eroe = &"cieco", attesa_s = 2.0},
		&"abitudine": {eroe = &"cieco", per_morte = 0.004},
	}
	eq(Db.ids(&"potenziamenti_eroe"), expected.keys())
	for id: StringName in expected:
		eq(Db.hero_upgrade(id), {costi = COSTS}.merged(expected[id]), id)


func test_cards() -> void:
	var expected := {
		doppia_pala = {nemici_extra = 1, quota_danno = 0.45},
		fame_di_terra = {anche = &"bordo"},
		fossa_comune = {nemici = 6, durata_extra_s = 1.0},
		terzo_occhio = {quota_mantenuta = 0.5},
		sguardo_lungo = {per_colpo = 0.2},
		presagio = {anche = &"bordo"},
		cristallo = {nemici_extra = 3, moltiplicatore_larghezza = 2.0},
		stoppino_corto = {anche = &"cuore"},
		turno_di_notte = {moltiplicatore = 2.0},
		emostasi = {moltiplicatore = 2.0, tetto_unico = 90.0},
		ricucire = {anche = &"centro"},
		mano_ferma = {nemici_extra = 1, quota_danno = 0.3},
		epitaffio = {colpi_di_seguito = 2, danno = 20, raggio_m = 2.0},
		nome_sulla_lapide = {colpi_di_seguito = 2, barra = 0.05},
		fossa_luminosa = {danno_subito = 0.15},
		ultimo_metro = {rallentamento = 0.15},
		faro_puntato = {colpi_fissare = 3, bonus_danno = 1.0, solo_chi_combatte = true},
		occhio_nel_buio = {oltre_luce_m = 1.5, solo_chi_combatte = true},
		terra_di_sutura = {ripara = 1.0},
		ossa_e_filo = {},
		diagnosi = {colpi_di_seguito = 2, ripara = 1.0},
		sangue_amaro = {sotto_salute = 0.5, danno_subito = 0.15},
		marea_calma = {bonus_velocita = 0.15, solo_chi_combatte = true},
		luce_pulita = {rallentamento = 0.15},
		olio_nero = {bonus_danno = 0.3},
		debito = {olio = 200, round_senza_olio = 2},
		notte_corta = {meno_salute = 0.15, piu_velocita = 0.25},
		voci_nella_nebbia = {moltiplicatore_passive = 2.0, meno_danno = 0.05},
		vetro_incrinato = {bonus_velocita = 0.15, meno_salute_max = 0.3},
		occhi_chiusi = {salute = 1, ogni_uccisi = 3},
		falo = {olio = 30, piu_nemici = 0.08},
		fiocina_passante = {quota = 1.0},
		due_ami = {ami = 2},
		acque_basse = {anche = &"centro"},
		fondale_molle = {durata_extra_s = 0.3, durata_extra_boss_s = 0.1},
		cimitero_di_mare = {barra = 0.01},
		acque_ferme = {rallentamento = 0.15},
		sangue_nell_acqua = {sotto_salute = 0.5, danno_subito = 0.2},
		strappo = {spinta_m = 2.0, spinta_boss_m = 1.0},
		acqua_nera = {oltre_luce_m = 3.0, rallentamento = 0.3},
		pescato_fresco = {ripara = 2.0},
		cima_di_salvataggio = {durata_s = 3.0, durata_boss_s = 1.0},
		udito_fine = {sente_m = 2.0}, penombra = {anche = &"bordo"}, notte_lunga = {durata_s = 1.5},
		sepolti_al_buio = {barra = 0.02}, passi_nel_fango = {durata_s = 0.5, durata_boss_s = 0.25},
		sguardo_cieco = {danno_subito = 0.15}, voci_lontane = {quota_salute = 0.05, quota_salute_boss = 0.02},
		lume_basso = {stretta = 0.3, media = 0.2}, prima_del_raggio = {fino_a_m = 9.0, solo_con = &"guardiano"},
		bende_nere = {ripara = 1.0}, notte_quieta = {al_secondo = 0.5, tetto = 10.0},
		pesca_notturna = {olio = 1, ogni_uccisi = 3}, passi_in_corsa = {danno_subito = 0.25},
		roba_altrui = {olio = 75, valore_occhi = 42, salute = 60, cresce = 0.1, fortuna = [0.6, 1.4], agguato = 0.5, piu_nemici = 0.12},
	}
	for id: StringName in Db.ids(&"carte"):
		var numbers := Db.card(id).duplicate()
		numbers.erase("tipo")
		numbers.erase("di")
		eq(numbers, expected[id], id)


func test_artifacts() -> void:
	var expected := {
		campana = {spinta_m = 2.0, spinta_boss_m = 1.0},
		razzo = {durata_s = 4.0, oltre_luce_m = 1.5},
		cassa_di_sale = {durata_s = 5.0, rallentamento = 0.4},
		lanterna_rossa = {durata_s = 6.0},
		catrame = {salute = 20},
		conchiglia = {},
		ampolla = {durata_s = 6.0, raggio_m = 8.0},
	}
	eq(Db.ids(&"artefatti").size(), expected.size())
	for id: StringName in Db.ids(&"artefatti"):
		eq(Db.artifact(id), expected[id], id)


func test_each_pair_has_two_synergies_and_each_character_three_cards() -> void:
	var count := {}
	for id: StringName in Db.ids(&"carte"):
		var card := Db.card(id)
		eq(card.di.get_typed_builtin(), TYPE_STRING_NAME, id)
		var members: Array = card.di.duplicate()
		members.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
		var key := "%s %s" % [card.tipo, "+".join(members)]
		count[key] = count.get(key, 0) + 1
	eq(count, {
		"personaggio becchino": 3, "personaggio veggente": 3, "personaggio guardiano": 3, "personaggio cerusico": 3,
		"personaggio pescatore": 3, "sincronia becchino+pescatore": 2, "sincronia pescatore+veggente": 2,
		"sincronia guardiano+pescatore": 2, "sincronia cerusico+pescatore": 2,
		"sincronia becchino+veggente": 2, "sincronia becchino+guardiano": 2, "sincronia guardiano+veggente": 2,
		"sincronia becchino+cerusico": 2, "sincronia cerusico+veggente": 2, "sincronia cerusico+guardiano": 2,
		"patto ": 8, "personaggio cieco": 3, "sincronia becchino+cieco": 2, "sincronia cieco+veggente": 2,
		"sincronia cieco+guardiano": 2, "sincronia cerusico+cieco": 2, "sincronia cieco+pescatore": 2,
	})


func test_eyes_differ_beyond_colour() -> void:
	var eyes := {}
	for id in Db.ids(&"nemici"):
		eyes[id] = Db.enemy(id).occhi
	for id in Db.ids(&"boss"):
		eyes[id] = Db.boss(id).occhi
	var numbers := {}
	for id: StringName in eyes:
		numbers[String(id)] = eyes[id].numero
		ok(Color.html_is_valid(eyes[id].colore), "%s: colore" % id)
	eq(numbers, {naufrago = 2, levriero = 2, grappolo = 3, larva = 1, polena = 2, granchio = 4, falena = 8,
			rematore = 2, calafato = 2, palombaro = 1, soffio = 6, banco = 9, nenia = 2, relitto = 8})
	var layouts := {}
	for id: StringName in eyes:
		layouts[String(id)] = eyes[id].get("disposizione")
	eq(layouts, {naufrago = &"coppia", levriero = &"coppia", grappolo = &"sparsi", larva = &"singolo",
			polena = &"coppia", granchio = &"fila_bassa", falena = &"cerchio", palombaro = &"singolo",
			soffio = &"due_colonne", banco = &"cerchio", nenia = &"coppia", rematore = &"coppia", calafato = &"sparsi", relitto = &"fila_lunga"})
	# Due creature qualsiasi differiscono in almeno due aspetti oltre al colore.
	var names := eyes.keys()
	for i in names.size():
		for j in range(i + 1, names.size()):
			var differences := 0
			for field: String in ["forma", "numero", "dimensione", "movimento"]:
				if eyes[names[i]][field] != eyes[names[j]][field]:
					differences += 1
			ok(differences >= 2, "%s e %s si somigliano troppo" % [names[i], names[j]])


func test_data_is_read_only() -> void:
	ok(Db.rules().is_read_only())
	ok(Db.rules().luce.is_read_only())
	ok(Db.character(&"becchino").abilita.is_read_only())
	ok(Db.upgrade(&"mura").costi.is_read_only())
	ok(Db.ids(&"boss").is_read_only())


func test_text() -> void:
	eq(Db.text("nemici.levriero.nome"), "Levriero di sale")
	expect_error("testo mancante: nemici.nessuno.nome")
	eq(Db.text("nemici.nessuno.nome"), "nemici.nessuno.nome")


func test_text_numbers_come_from_data() -> void:
	Db.reset()
	ok(Db.text("carte.epitaffio.effetto").ends_with("esplodono: 20 danni entro 2\u00a0m."), Db.text("carte.epitaffio.effetto"))
	ok(Db.text("personaggi.becchino.crescita").begins_with("Anime: +2% per ogni nemico morto nel Cuore della luce."),
			Db.text("personaggi.becchino.crescita"))
	eq(Db.text("potenziamenti_eroe.fuoco_vivo.effetto"),
			"Lama di luce sale di altri 5 punti percentuali per ogni nemico in fila oltre al primo.")
	eq(Db.text("carte.sguardo_lungo.effetto"), "Fissare sale di +20% a colpo invece di +10% (stesso tetto).")
	Db.override("carte.epitaffio.danno", 14)
	Db.override("carte.epitaffio.raggio_m", 2.25)
	Db.override("personaggi.veggente.crescita.per_colpo", 0.025)
	Db.override("personaggi.becchino.abilita.durata_boss_s", 1.5)
	Db.override("potenziamenti.sale.rallentamento", 0.12)
	ok(Db.text("carte.epitaffio.effetto").ends_with("esplodono: 14 danni entro 2,25\u00a0m."), Db.text("carte.epitaffio.effetto"))
	ok("+2,5% per ogni colpo" in Db.text("personaggi.veggente.crescita"), Db.text("personaggi.veggente.crescita"))
	Db.override("personaggi.veggente.crescita.per_morte", 0.07)
	Db.override("personaggi.veggente.crescita.bonus_danno", 0.6)
	ok(Db.text("personaggi.veggente.crescita").ends_with("e +7% per ogni nemico colpito da lei che muore. A barra piena: +60% danno."),
			Db.text("personaggi.veggente.crescita"))
	ok("(i boss per 1,5\u00a0s)" in Db.text("personaggi.becchino.abilita"), Db.text("personaggi.becchino.abilita"))
	ok(Db.text("potenziamenti.sale.effetto").begins_with("-12% velocità"), Db.text("potenziamenti.sale.effetto"))
	# Una carta che cita il valore di un altro.
	Db.override("personaggi.veggente.abilita.per_colpo", 0.075)
	ok("invece di +7,5%" in Db.text("carte.sguardo_lungo.effetto"), Db.text("carte.sguardo_lungo.effetto"))
	Db.reset()


## Nei testi di personaggi e potenziamenti il numero non va a capo senza la sua unità.
func test_units_of_characters_and_upgrades_do_not_wrap() -> void:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/testi.json"))
	var split := RegEx.create_from_string("\\} [sm]\\b")
	for key: String in raw:
		if key.begins_with("personaggi.") or key.begins_with("potenziamenti") or key.begins_with("artefatti."):
			ok(split.search(raw[key]) == null, "%s: %s" % [key, raw[key]])


func test_voci_nella_nebbia_names_the_limits() -> void:
	ok(Db.text("carte.voci_nella_nebbia.effetto").ends_with("fino a un massimo."),
			Db.text("carte.voci_nella_nebbia.effetto"))


func test_no_placeholder_left_and_no_handwritten_number() -> void:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/testi.json"))
	var placeholder := RegEx.create_from_string("\\{[^}]*\\}")
	var digit := RegEx.create_from_string("[0-9]")
	for key: String in raw:
		var text := Db.text(key)
		ok("{" not in text and "}" not in text, "%s: %s" % [key, text])
		if key.get_slice(".", 0) in ["carte", "potenziamenti", "potenziamenti_eroe", "personaggi", "nemici", "boss", "artefatti", "obiettivi"]:
			ok(digit.search(placeholder.sub(raw[key], "", true)) == null, "%s: %s" % [key, raw[key]])


## Ciò che dell'amo si scopre giocando.
const UNTOLD: Array[String] = ["attesa_min_s", "a_vuoto_s", "a_vuoto_boss_s", "fiato_s", "appeso", "scatto_s", "tira_s", "dentro_m"]


## Ogni numero di una carta, un potenziamento, un artefatto, un personaggio o un obiettivo è citato nel suo testo.
func test_texts_mention_every_number() -> void:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/testi.json"))
	var expected := {}
	for kind: StringName in [&"carte", &"potenziamenti", &"potenziamenti_eroe", &"artefatti"]:
		for id in Db.ids(kind):
			var entry: Dictionary = Db._entry(kind, id)
			for field: String in entry:
				if field not in ["tipo", "di", "eroe", "costi", "anche", "solo_chi_combatte", "solo_con"]:
					expected["%s.%s" % [id, field]] = "%s.%s.effetto" % [kind, id]
	for id in Db.ids(&"obiettivi"):
		for field: String in Db.achievement(id):
			if field != "nascosto":
				expected["%s.%s" % [id, field]] = "obiettivi.%s.come" % id
	for id in Db.ids(&"personaggi"):
		for part: String in ["abilita", "crescita", "passiva"]:
			for field: String in Db.character(id)[part]:
				if field != "id" and field not in UNTOLD:
					expected["%s.%s.%s" % [id, part, field]] = "personaggi.%s.%s" % [id, part]
	# Una nave non si sa mai che cosa porta: del patto si dice solo quanto pesa un agguato.
	for field: String in Ships.AMOUNT_FIELDS + ["cresce", "fortuna", "agguato"]:
		expected.erase("roba_altrui." + field)
	for path: String in expected:
		var text: String = raw[expected[path]]
		# Il prezzo di un patto è scritto a parte.
		text += raw.get(expected[path].replace(".effetto", ".prezzo"), "")
		ok(["{%s}", "{%s%%}", "{%s#}"].any(func(form: String) -> bool: return form % path in text), "%s non cita %s" % [expected[path], path])


## Ogni patto, e solo lui, ha un prezzo. L'effetto completo li dice tutti e due.
func test_pacts_have_a_price() -> void:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/testi.json"))
	for id in Db.ids(&"carte"):
		eq("carte.%s.prezzo" % id in raw, Db.card(id).tipo == &"patto", id)
	eq(Db.card_effect(&"notte_corta"), "Nemici con il 15% di salute in meno. Nemici il 25% più veloci.")
	eq(Db.card_effect(&"cristallo"), Db.text("carte.cristallo.effetto"))


func test_unknown_id() -> void:
	expect_error("nemici: id sconosciuto: nessuno")
	eq(Db.enemy(&"nessuno"), {})


func test_override_and_reset() -> void:
	Db.reset()
	var before := Db.character(&"becchino")
	# Un numero intero resta int nei campi interi e diventa float negli altri.
	Db.override("personaggi.becchino.danno", 33.0)
	Db.override("personaggi.becchino.colpi_s", 2)
	Db.override("personaggi.becchino.abilita.attesa_s", 9)
	Db.override("regole.boss.moltiplicatori_salute", [1, 2, 3.5])
	Db.override("carte.epitaffio.di", ["guardiano", "veggente"])
	var after := Db.character(&"becchino")
	ok(is_same(after.danno, 33))
	ok(is_same(after.colpi_s, 2.0))
	ok(is_same(after.abilita.attesa_s, 9.0))
	eq(Db.rules().boss.moltiplicatori_salute, [1.0, 2.0, 3.5])
	eq(typeof(Db.rules().boss.moltiplicatori_salute[0]), TYPE_FLOAT)
	eq(Db.card(&"epitaffio").di.get_typed_builtin(), TYPE_STRING_NAME)
	ok(after.abilita.is_read_only())
	eq(before.danno, 30, "chi aveva già letto i dati non li vede cambiare")
	Db.reset()
	eq(Db.character(&"becchino").danno, 30)
	eq(Db.rules().boss.moltiplicatori_salute, [1.0, 1.3, 1.8, 1.8])


func test_override_rejects_mistakes() -> void:
	Db.reset()
	expect_error("percorso sconosciuto: personaggi.becchino.dano")
	expect_error("percorso sconosciuto: carte")
	expect_error("tipo non valido: personaggi.becchino.danno")
	Db.override("personaggi.becchino.dano", 30)
	Db.override("carte", {})
	Db.override("personaggi.becchino.danno", "30")
	ok(not Db.character(&"becchino").has("dano"))
	eq(Db.ids(&"carte").size(), 56)
	eq(Db.character(&"becchino").danno, 30)
	Db.reset()


func test_validate_finds_mistakes() -> void:
	var mistakes := {
		"carte.epitaffio.di": [["becchino", "nessuno"], "carte.epitaffio: personaggio sconosciuto: nessuno"],
		"carte.olio_nero.di": [["becchino"], "carte.olio_nero: numero di personaggi sbagliato"],
		"carte.debito.tipo": ["altro", "carte.debito: tipo sconosciuto: altro"],
		"nemici.grappolo.figlio": ["nessuno", "nemici.grappolo: nemico sconosciuto: nessuno"],
		"potenziamenti.mura.costi": [[20, 35, 50, 70], "potenziamenti.mura: servono 5 costi interi e positivi"],
		"potenziamenti.sale.costi": [[20, 35, 50, 70, 90.5], "potenziamenti.sale: servono 5 costi interi e positivi"],
		"nemici.larva": [{}, "nemici.larva: manca salute"],
		"nemici.polena.valore_occhi": [1.5, "nemici.polena.valore_occhi: deve essere intero"],
		"nemici.polena": [{arresto_m = 1}, "nemici.polena: manca attesa_s"],
		"potenziamenti_eroe.memoria.costi": [[15, 30], "potenziamenti_eroe.memoria: servono 3 costi interi e positivi"],
		"potenziamenti_eroe.memoria.eroe": ["nessuno", "potenziamenti_eroe.memoria: personaggio sconosciuto: nessuno"],
		"potenziamenti_eroe.fuoco_vivo": [{eroe = "guardiano", costi = [15, 30, 50]},
				"potenziamenti_eroe.fuoco_vivo: manca per_nemico"],
		"boss.banco.occhi": [{}, "boss.banco.occhi: manca forma"],
		"boss.banco.esperto.divide.volte": [4, "boss.banco.esperto.divide.apertura_gradi: serve un angolo per ogni volta"],
		"boss.soffio.esperto": [{accorcia_ogni = 6}, "boss.soffio.esperto: cambia ciò che non c'è"],
		"notti.9.esperto": [{da = 3}, "notti.9.esperto: servono da e a"],
		"esperto.9.squadre": [{"becchino veggente": 1.0}, "esperto.9.squadre: servono tutte quelle permesse"],
		"esperto.9.squadre.becchino veggente": [3.0, "esperto.9.squadre: valore impossibile"],
		"esperto.9.partite": [{"5": 9.0}, "esperto.9.partite: valore impossibile"],
		"notti.9.esperto.a": [31, "notti.9.esperto.a: valore impossibile"],
		"personaggi.veggente": [{}, "personaggi.veggente: manca passiva"],
		"regole.olio": [{}, "regole.olio: nessun valore"],
		"regole.marea": [{inizio_s = 90}, "regole.marea: manca danno_s"],
		"personaggi.becchino.abilita": [{id = "fossa"}, "personaggi.becchino.abilita: manca attesa_s"],
		"personaggi.veggente.crescita": [{id = "visioni"}, "personaggi.veggente.crescita: manca dal_colpo"],
		"personaggi.cerusico.abilita": [{id = "sutura", ripara = 1}, "personaggi.cerusico.abilita: manca tetto"],
		"personaggi.cerusico.crescita": [{id = "quiete", al_secondo = 0.1, bonus_danno = 0.5}, "personaggi.cerusico.crescita: manca bonus_sutura"],
		"personaggi.cerusico.passiva": [{id = "rattoppo", tetto = 15}, "personaggi.cerusico.passiva: manca al_secondo"],
		"personaggi.guardiano.passiva": [{id = "risacca", spinta_m = 1, spinta_boss_m = 1},
				"personaggi.guardiano.passiva: manca vicino_m"],
		"personaggi.guardiano.passiva.id": ["altro", "personaggi.guardiano.passiva: id sconosciuto: altro"],
		"personaggi.becchino.fascia": ["alone", "personaggi.becchino: fascia sconosciuta: alone"],
		"carte.presagio.anche": ["alone", "carte.presagio: fascia sconosciuta: alone"],
		"regole.luce.modi": [{stretta = {raggio_m = 4, forza = 2}, larga = {raggio_m = 8, forza = 1}},
				"regole.luce.modi.media: manca raggio_m"],
		"regole.luce.modi.larga": [{raggio_m = 8}, "regole.luce.modi.larga: manca forza"],
		"regole.luce": [{modi = {enorme = {raggio_m = 9, forza = 1}}}, "regole.luce.modi: luce sconosciuta: enorme"],
		"regole.luce.modi.media": [{raggio_m = 6}, "regole.luce.modi.media: manca forza"],
		"regole.fasce": [{cuore_m = 4, bordo_m = 2, bonus_danno = 0.3}, "regole.fasce: manca spinta_m_s"],
		"carte.epitaffio": [{tipo = "sincronia", di = ["becchino", "veggente"], danno = 10},
				"carte.epitaffio: manca raggio_m"],
		"carte.marea_calma": [{tipo = "sincronia", di = ["guardiano", "cerusico"], bonus_velocita = 0.1, solo_chi_combatte = 1},
				"carte.marea_calma.solo_chi_combatte: vero o falso, e solo nelle sincronie"],
		"carte.olio_nero": [{tipo = "patto", di = [], bonus_danno = 0.3, solo_chi_combatte = true},
				"carte.olio_nero.solo_chi_combatte: vero o falso, e solo nelle sincronie"],
		"carte.prima_del_raggio.solo_con": ["becchino", "carte.prima_del_raggio.solo_con: uno dei suoi due, e solo nelle sincronie"],
		"carte.occhio_nel_buio": [{tipo = "sincronia", di = ["veggente", "guardiano"], oltre_luce_m = 1.5},
				"carte.occhio_nel_buio: manca solo_chi_combatte"],
		"carte.epitaffio.danno": [10.5, "carte.epitaffio.danno: deve essere intero"],
		"personaggi.becchino.abilita.nemici": [2.5, "personaggi.becchino.abilita.nemici: deve essere intero"],
		"regole.partita.round_totali": [15.5, "regole.partita.round_totali: deve essere intero"],
		"boss.banco.occhi.numero": [9.5, "boss.banco.occhi.numero: deve essere intero"],
		"artefatti.razzo": [{durata_s = 2}, "artefatti.razzo: manca oltre_luce_m"],
		"artefatti.catrame.salute": [2.5, "artefatti.catrame.salute: deve essere intero"],
		"regole.artefatti": [{ai_round = [3], proposte = 2}, "regole.artefatti: manca sotto_salute"],
		"regole.artefatti.ai_round": [[3, 6], "regole.artefatti.ai_round: round impossibili"],
		"regole.artefatti.lascia": [{salute = [30, 30, 40], olio = [15, 20]}, "regole.artefatti.lascia: quantità impossibili"],
		"regole.artefatti.lascia.olio": [[15, 0, 30], "regole.artefatti.lascia: quantità impossibili"],
		"nemici.falena.occhi": [{colore = "ffffff"}, "nemici.falena.occhi: manca disposizione"],
	}
	for path: String in mistakes:
		Db.reset()
		Db.override(path, mistakes[path][0])
		var problems := Db.validate()
		ok(mistakes[path][1] in problems, "%s: trovato %s" % [path, problems])
	Db.reset()
	eq(Db.validate(), PackedStringArray())
