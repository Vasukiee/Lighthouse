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
