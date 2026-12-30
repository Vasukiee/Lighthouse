class_name DiaryScreen
extends Control
## Il diario: la storia già letta, per capitoli. Di ciò che manca non si dice nulla, nemmeno nascosto.
## Chi lo usa imposta `profile` prima di aggiungerlo.

signal closed

const TEXT_COLOUR := Color(1.0, 0.941, 0.784)
const FONT: Font = preload("res://ui/caratteri/titoli.res")
const TEXT_SIZE := 16
const CHAPTER_SIZE := 32
const PICTURE_HEIGHT := 64.0
const PICTURE_TIMES := 2

## Il risultato di SaveStore.profile(): qui serve campagna.lette = {notte: [&"prima", &"dopo"]}.
var profile := {}


func _ready() -> void:
	%Title.text = Db.text("diario.titolo")
	%Close.text = Db.text("diario.chiudi")
	%Close.pressed.connect(closed.emit)
	var chapter := {}
	for night in Story.nights():
		if Story.chapter_of(night) != chapter:
			chapter = Story.chapter_of(night)
			_add_chapter(chapter)
		_add_night(night)


## Il nome di un capitolo si legge da quando se ne è letta la prima pagina.
func _add_chapter(chapter: Dictionary) -> void:
	var is_open := range(chapter.notti[0], chapter.notti[1] + 1).any(_has_read_any)
	var label := _add_line(chapter.nome if is_open else Db.text("diario.ignoto"), CHAPTER_SIZE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _add_night(night: int) -> void:
	var unknown := Db.text("diario.ignoto")
	var is_open := _has_read_any(night)
	var title := _add_line(Db.text("diario.notte") % [night, Story.title(night) if is_open else unknown], TEXT_SIZE)
	if not is_open:
		return
	title.theme_type_variation = &"Warm"
	for part in Campaign.PARTS:
		if not Campaign.is_read(profile, night, part):
			_add_line(unknown, TEXT_SIZE)
			continue
		for page: Dictionary in Story.pages(night, part):
			_add_picture(page.immagine)
			var text := _add_line(page.testo, TEXT_SIZE)
			text.add_theme_color_override("font_color", TEXT_COLOUR)


func _has_read_any(night: int) -> bool:
	return Campaign.PARTS.any(func(part: StringName) -> bool: return Campaign.is_read(profile, night, part))


func _add_picture(id: String) -> void:
	var picture := StoryPicture.new()
	picture.id = id
	picture.max_times = PICTURE_TIMES
	picture.custom_minimum_size.y = PICTURE_HEIGHT
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	%List.add_child(picture)


func _add_line(text: String, font_size: int) -> Label:
	var line := Label.new()
	line.text = text
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_font_override("font", FONT)
	line.add_theme_font_size_override("font_size", font_size)
	line.add_theme_constant_override("paragraph_spacing", 8)
	%List.add_child(line)
	return line
