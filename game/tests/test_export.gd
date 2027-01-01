extends TestCase
## Cosa finisce nel pacchetto per il telefono.

## Cartelle che servono solo al computer.
const LEFT_OUT: Array[String] = ["tests", "tools", "sim"]


func test_developer_folders_are_left_out() -> void:
	var preset := ConfigFile.new()
	eq(preset.load("res://export_presets.cfg"), OK)
	var filters: PackedStringArray = preset.get_value("preset.0", "exclude_filter").split(",")
	for folder in LEFT_OUT:
		ok(folder + "/*" in filters, folder)


## Se il gioco usasse qualcosa che non c'è nel pacchetto, sul telefono non partirebbe.
func test_game_does_not_need_them() -> void:
	var forbidden: Array[String] = []
	for folder in LEFT_OUT:
		forbidden.append("res://%s/" % folder)
	for entry in ProjectSettings.get_global_class_list():
		if forbidden.any(func(path: String) -> bool: return entry.path.begins_with(path)):
			forbidden.append(entry.class)
	ok("BotReasoned" in forbidden and "TestCase" in forbidden, str(forbidden))
	var checked := 0
	for file in _files("res://"):
		if file.get_extension() not in ["gd", "tscn", "tres"] or LEFT_OUT.any(
				func(folder: String) -> bool: return file.begins_with("res://%s/" % folder)):
			continue
		checked += 1
		var source := FileAccess.get_file_as_string(file)
		for name in forbidden:
			ok(name not in source, "%s usa %s" % [file, name])
	ok(checked > 40, "%d file guardati" % checked)


## Con "all_resources" parte ciò che Godot riconosce come risorsa: i dati devono esserlo tutti, storia compresa.
func test_data_is_included() -> void:
	var preset := ConfigFile.new()
	eq(preset.load("res://export_presets.cfg"), OK)
	eq(preset.get_value("preset.0", "export_filter"), "all_resources")
	var files := _files(Db.DATA_DIR)
	ok(Story.FILE in files)
	for file in files:
		ok(ResourceLoader.exists(file), file)
		for filter: String in preset.get_value("preset.0", "exclude_filter").split(","):
			ok(not file.trim_prefix("res://").match(filter), file)


## Il nome nuovo si vede ovunque, ma per il telefono è la stessa app: si installa sopra quella di prima.
func test_name_and_identity() -> void:
	var preset := ConfigFile.new()
	eq(preset.load("res://export_presets.cfg"), OK)
	for name: String in [ProjectSettings.get_setting("application/config/name"), Db.text("menu.titolo"),
			preset.get_value("preset.0.options", "package/name")]:
		eq(name, "Lighthouse")
	eq(preset.get_value("preset.0.options", "package/unique_name"), "it.faronellanebbia.gioco")
	eq(preset.get_value("preset.0.options", "version/code"), 17)
	eq(preset.get_value("preset.0.options", "version/name"), "0.10.0")
	eq(Updates.current(), "0.10.0", "in project.godot, che si legge anche sul telefono")


## Internet serve a sapere se c'è una versione nuova, la vibrazione ai colpi. Nient'altro.
func test_permissions() -> void:
	var preset := ConfigFile.new()
	eq(preset.load("res://export_presets.cfg"), OK)
	var given: Array[String] = []
	for key in preset.get_section_keys("preset.0.options"):
		if key.begins_with("permissions/") and preset.get_value("preset.0.options", key):
			given.append(key)
	given.sort()
	eq(given, ["permissions/internet", "permissions/vibrate"] as Array[String])


func _files(dir: String) -> Array[String]:
	var found: Array[String] = []
	for file in DirAccess.get_files_at(dir):
		found.append(dir.path_join(file))
	for folder in DirAccess.get_directories_at(dir):
		found.append_array(_files(dir.path_join(folder)))
	return found
