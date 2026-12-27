extends TestCase
## Salvataggi, profilo e storico. Tutto finisce in una cartella temporanea.


func test_run_roundtrip() -> void:
	var store := SaveStore.new(temp_dir())
	eq(store.load_run(), {}, "nessuna partita")
	eq(store.last_error, "", "un file che manca non è un errore")
	var saved := RunState.new_run(0x7123456789ABCDEF).to_dict()
	store.save_run(saved)
	eq(SaveStore.new(temp_dir()).load_run(), saved)
	saved.oil = 77
	store.save_run(saved)
	eq(store.load_run().oil, 77, "il secondo salvataggio sostituisce il primo")
	eq(DirAccess.get_files_at(temp_dir()), PackedStringArray([SaveStore.RUN_FILE]), "nessun file temporaneo")
	store.clear_run()
	eq(store.load_run(), {})
	eq(store.last_error, "")
	store.clear_run()


func test_file_has_version() -> void:
	SaveStore.new(temp_dir()).save_run(RunState.new_run(1).to_dict())
	var file := FileAccess.open(_path(SaveStore.RUN_FILE), FileAccess.READ)
	eq(file.get_var().version, 1)


## Un'interruzione durante la scrittura lascia solo un temporaneo a metà.
func test_interrupted_write_keeps_old_save() -> void:
	var store := SaveStore.new(temp_dir())
	var saved := RunState.new_run(1).to_dict()
	store.save_run(saved)
	_write_bytes(SaveStore.RUN_FILE + SaveStore.TEMP_SUFFIX, PackedByteArray([1, 2, 3]))
	eq(store.load_run(), saved)
	saved.oil = 5
	store.save_run(saved)
	eq(store.load_run().oil, 5)


## Disco pieno: il temporaneo resta vuoto o a metà senza che Godot segnali nulla.
func test_incomplete_temp_keeps_old_save() -> void:
	expect_error("scrittura incompleta")
	var store := SaveStore.new(temp_dir())
	var saved := RunState.new_run(1).to_dict()
	store.save_run(saved)
	var content := {version = SaveStore.VERSION, data = RunState.new_run(2).to_dict()}
	var bytes := _packed(content)
	var altered := bytes.duplicate()
	altered[-1] ^= 1
	var cases := {
		"vuoto": PackedByteArray(),
		"solo la lunghezza": bytes.slice(0, SaveStore.LENGTH_BYTES),
		"troncato": bytes.slice(0, bytes.size() - 1),
		"alterato": altered,
	}
	for label: String in cases:
		_write_bytes(SaveStore.RUN_FILE + SaveStore.TEMP_SUFFIX, cases[label])
		eq(store._replace(SaveStore.RUN_FILE, content), false, label)
		eq(store.load_run(), saved, label + ": resta il salvataggio di prima")
		eq(DirAccess.get_files_at(temp_dir()), PackedStringArray([SaveStore.RUN_FILE]), label + ": temporaneo cancellato")
	_write_bytes(SaveStore.RUN_FILE + SaveStore.TEMP_SUFFIX, bytes)
	eq(store._replace(SaveStore.RUN_FILE, content), true, "completo")
	eq(store.load_run(), content.data)


func test_corrupt_save() -> void:
	var good := RunState.new_run(1).to_dict()
	var store := SaveStore.new(temp_dir())
	store.save_run(good)
	var bytes := FileAccess.get_file_as_bytes(_path(SaveStore.RUN_FILE))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var noise := PackedByteArray()
	for i in 400:
		noise.append(rng.randi_range(0, 255))
	var cases := {
		"vuoto": PackedByteArray(),
		"tre byte": bytes.slice(0, 3),
		"troncato": bytes.slice(0, bytes.size() - 7),
		"a metà": bytes.slice(0, bytes.size() / 2),
		"casuale": noise,
		"version 99": _packed({version = 99, data = good}),
		"senza version": _packed({data = good}),
		"version di un altro tipo": _packed({version = "1", data = good}),
		"non un dizionario": _packed([1, 2]),
		"senza dati": _packed({version = 1}),
		"dati di un altro tipo": _packed({version = 1, data = "partita"}),
	}
	var missing := good.duplicate(true)
	missing.erase(&"debt_rounds")
	cases["campo mancante"] = _packed({version = 1, data = missing})
	var wrong := good.duplicate(true)
	wrong.oil = "tanto"
	cases["campo di un altro tipo"] = _packed({version = 1, data = wrong})
	var untyped := good.duplicate(true)
	untyped.cards = [1]
	cases["elenco di un altro tipo"] = _packed({version = 1, data = untyped})
	var no_upgrade := good.duplicate(true)
	no_upgrade.upgrades.erase(&"mura")
	cases["potenziamento mancante"] = _packed({version = 1, data = no_upgrade})
	for label: String in cases:
		_write_bytes(SaveStore.RUN_FILE, cases[label])
		eq(store.load_run(), {}, label)
		ok(not store.last_error.is_empty(), label + ": nessun avviso")
		eq(RunController.new(store).resume(), false, label)
	var c := RunController.new(store)
	c.start(3)
	eq(store.load_run(), c.state.to_dict(), "si può iniziare una partita nuova")
	eq(store.last_error, "")


## Tipi giusti e valori che una partita non può avere.
func test_impossible_values() -> void:
	var good := RunState.new_run(1)
	good.phase = &"prep"
	good.char_order.assign([&"becchino", &"veggente", &"guardiano"])
	# Valori al limite, ma possibili.
	var allowed := {
		phase = [&"combat"], round = [1, 15], hp = [0.5], oil = [0], light = [3.0, 9.0],
		upgrades = [_with(good.upgrades, &"lente", 5)], growth = [_with(good.growth, &"veggente", 1.0)],
		cards = [_names([&"debito"])], char_card = [&"presagio"],
	}
	var rejected := {
		phase = [&"", &"pausa"], round = [0, 16, -3], hp = [0.0, -5.0, NAN, INF], oil = [-1],
		light = [2.9, 9.1, NAN, -INF],
		char_order = [_names([]), _names([&"becchino", &"veggente"]), _names([&"becchino", &"veggente", &"veggente"]),
				_names([&"becchino", &"veggente", &"banco"]),
				_names([&"becchino", &"veggente", &"guardiano", &"becchino"])],
		boss_order = [_names([]), _names([&"banco", &"banco", &"soffio"]), _names([&"banco", &"soffio", &"larva"])],
		cards = [_names([&"debito", &"asso"])], char_card = [&"asso"], seen_cards = [_names([&"asso"])],
		offered = [_names([&"asso"])],
		upgrades = [_with(good.upgrades, &"mura", 6), _with(good.upgrades, &"mura", -1),
				_with(good.upgrades, &"mura", 1.5), _with(good.upgrades, &"mura", "due")],
		growth = [_with(good.growth, &"becchino", 1.1), _with(good.growth, &"becchino", -0.1),
				_with(good.growth, &"becchino", NAN), _with(good.growth, &"becchino", "piena")],
		stats = [_with(good.stats, "cards_taken", [&"asso"]), _with(good.stats, "cards_taken", [7]),
				_with(good.stats, "damage_by_char", {&"becchino": INF}), _with(good.stats, "damage_by_char", 3),
				_with(good.stats, "kill_times", {1: [2.0, NAN]})],
	}
	var store := SaveStore.new(temp_dir())
	for cases: Dictionary in [allowed, rejected]:
		for field: String in cases:
			for value: Variant in cases[field]:
				var data := good.to_dict()
				data[StringName(field)] = value
				store.save_run(data)
				var label := "%s = %s" % [field, value]
				eq(store.load_run().is_empty(), cases == rejected, label)
				eq(store.last_error.is_empty(), cases == allowed, label)
	var ordering := RunState.new_run(1).to_dict()
	store.save_run(ordering)
	eq(store.load_run(), ordering, "prima della scelta l'ordine è vuoto")
	var choosing := good.to_dict()
	choosing.phase = &"card"
	store.save_run(choosing)
	eq(store.load_run(), {}, "senza proposte la scelta della carta non finirebbe mai")
	eq(store.last_error, "offered: valore impossibile")
	choosing.offered = _names([&"presagio", &"epitaffio", &"debito"])
	store.save_run(choosing)
	eq(store.load_run(), choosing, "scelta della carta")


## Lunghezza giusta e contenuto illeggibile: Godot registra due errori, il gioco va avanti.
func test_corrupt_content() -> void:
	expect_error("ERR_INVALID_DATA")
	expect_error("Error when trying to encode Variant")
	var store := SaveStore.new(temp_dir())
	_write_bytes(SaveStore.RUN_FILE, PackedByteArray([8, 0, 0, 0, 255, 255, 255, 255, 1, 2, 3, 4]))
	eq(store.load_run(), {})
	ok(not store.last_error.is_empty())


func test_profile() -> void:
	var store := SaveStore.new(temp_dir())
	eq(store.profile(), {diary = [], settings = {}})
	store.save_profile({diary = [&"naufrago"], settings = {volume = 0.5}})
	eq(SaveStore.new(temp_dir()).profile(), {diary = [&"naufrago"], settings = {volume = 0.5}})


func test_corrupt_profile() -> void:
	var store := SaveStore.new(temp_dir())
	for bytes: PackedByteArray in [PackedByteArray(), PackedByteArray([9, 9, 9, 9, 9]),
			_packed({version = 1, data = {diary = 3}})]:
		_write_bytes(SaveStore.PROFILE_FILE, bytes)
		eq(store.profile(), {diary = [], settings = {}})
		eq(store.last_error, "", "last_error riguarda solo la partita")


func test_history_keeps_50() -> void:
	var store := SaveStore.new(temp_dir())
	eq(store.history(), [])
	for i in 53:
		store.append_history({number = i})
	var numbers := SaveStore.new(temp_dir()).history().map(func(e: Dictionary) -> int: return e.number)
	eq(numbers, range(3, 53))


func _names(ids: Array) -> Array[StringName]:
	return Array(ids, TYPE_STRING_NAME, &"", null)


## Una copia di `source` con un valore cambiato.
func _with(source: Dictionary, key: Variant, value: Variant) -> Dictionary:
	var copy := source.duplicate(true)
	copy[key] = value
	return copy


func _path(file: String) -> String:
	return temp_dir().path_join(file)


## I byte che store_var scriverebbe: lunghezza e contenuto.
func _packed(value: Variant) -> PackedByteArray:
	var content := var_to_bytes(value)
	var bytes := PackedByteArray([0, 0, 0, 0])
	bytes.encode_u32(0, content.size())
	bytes.append_array(content)
	return bytes


func _write_bytes(file: String, bytes: PackedByteArray) -> void:
	FileAccess.open(_path(file), FileAccess.WRITE).store_buffer(bytes)
