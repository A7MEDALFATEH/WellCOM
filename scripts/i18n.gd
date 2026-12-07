extends RefCounted

const DOMAINS := ["shell", "front", "depth", "lab", "engineering"]
const ARABIC_FONT := "res://assets/fonts/IBMPlexSansArabic-Regular.ttf"
const ARABIC_HEADING := "res://assets/fonts/IBMPlexSansArabic-SemiBold.ttf"

static var _translations: Dictionary = {}
static var _loaded := false


static func locale() -> String:
	return "ar" if TranslationServer.get_locale().begins_with("ar") else "en"


static func set_locale(language: String) -> void:
	TranslationServer.set_locale("ar" if language == "ar" else "en")


static func is_ar() -> bool:
	return locale() == "ar"


static func t(english: String, values: Variant = null) -> String:
	var message := english
	if is_ar():
		if not _loaded:
			_read_catalogs()
		message = str(_translations.get(english, english))
	if values != null:
		return message % values
	return message


static func font(heading: bool = false) -> Font:
	var path := ARABIC_HEADING if heading else ARABIC_FONT
	if ResourceLoader.exists(path):
		return load(path) as Font
	return ThemeDB.fallback_font


static func _read_catalogs() -> void:
	for domain in DOMAINS:
		var path := "res://data/locale/%s.json" % domain
		if not FileAccess.file_exists(path):
			continue
		var content: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if content is Dictionary:
			_translations.merge(content, false)
	_loaded = true
