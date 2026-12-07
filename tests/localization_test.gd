extends SceneTree
## Run after importing the project with Godot --headless --script tests/localization_test.gd.

const L := preload("res://scripts/i18n.gd")
const Engineering := preload("res://scripts/engineering.gd")
const FORMAT_PATTERN := "%%|%[-+ #0]*(?:[0-9]+|\\*)?(?:\\.(?:[0-9]+|\\*))?[cdiogsxXfv]"
const ARABIC_LETTER := "ك"

var failures := 0
var assertions := 0
var catalog: Dictionary = {}
var format_pattern := RegEx.new()


func _initialize() -> void:
	_expect(format_pattern.compile(FORMAT_PATTERN) == OK, "The format pattern compiles.")
	_read_catalogs()
	_check_engineering_data()
	_check_locale_selection()
	print("%d localization assertions, %d failures" % [assertions, failures])
	quit(1 if failures else 0)


func _read_catalogs() -> void:
	for domain in L.DOMAINS:
		var path := "res://data/locale/%s.json" % domain
		if not _expect(FileAccess.file_exists(path), "The %s locale catalog exists." % domain):
			continue
		var table: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not _expect(table is Dictionary and not table.is_empty(), "The %s locale catalog is a nonempty object." % domain):
			continue
		for english: String in table:
			var arabic: Variant = table[english]
			if not _expect(arabic is String and not arabic.strip_edges().is_empty(), "Missing Arabic text for '%s'." % english):
				continue
			var expected := _format_signature(english)
			_expect(expected == _format_signature(arabic), "Changed printf specifiers for '%s'." % english)
			if not expected.is_empty():
				_expect(_has_valid_percents(arabic), "Invalid percent escape in '%s'." % english)
			_expect(not catalog.has(english) or catalog[english] == arabic, "Conflicting Arabic text for '%s'." % english)
			catalog[english] = arabic


func _check_engineering_data() -> void:
	for mission: Dictionary in Engineering.missions():
		for field in ["title", "objective", "brief", "trajectory", "status", "hardness", "units"]:
			_expect(catalog.has(mission[field]), "Missing %s translation for mission %s." % [field, mission.id])
		for unit: Dictionary in mission.formation_units:
			_expect(catalog.has(unit.label), "Missing interpretation translation for '%s'." % unit.label)
	for tool: Dictionary in Engineering.tools():
		for field in ["label", "description", "advantage", "limitation", "mechanism"]:
			_expect(catalog.has(tool[field]), "Missing %s translation for tool '%s'." % [field, tool.id])


func _check_locale_selection() -> void:
	var mission := Engineering.mission("A")
	L.set_locale("en")
	_expect(L.locale() == "en" and not L.is_ar(), "The English locale is an explicit selection.")
	_expect(L.t(mission.title) == mission.title, "English text keeps its original spelling.")
	_expect(L.t("Depth %.1f", 8058.0) == "Depth 8058.0", "English formatting substitutes an engineering depth.")
	L.set_locale("ar")
	_expect(L.locale() == "ar" and L.is_ar(), "The Arabic locale is an explicit selection.")
	_expect(L.t(mission.title) == catalog.get(mission.title, "") and L.t(mission.title) != mission.title, "Arabic loads translated mission data.")
	var heading := "Well %s  /  %s"
	var arguments := ["B", "التحدّي"]
	var localized_heading := str(catalog.get(heading, heading))
	_expect(localized_heading != heading and L.t(heading, arguments) == localized_heading % arguments, "Arabic substitutes runtime values into the translated message.")
	_expect(L.t("Untranslated engineering symbol MD") == "Untranslated engineering symbol MD", "Missing Arabic text falls back to English.")
	_expect(L.font().has_char(ARABIC_LETTER.unicode_at(0)), "The body font includes Arabic glyphs.")
	_expect(L.font(true).has_char(ARABIC_LETTER.unicode_at(0)), "The heading font includes Arabic glyphs.")
	TranslationServer.set_locale("ar_IQ")
	_expect(L.is_ar(), "An Arabic regional locale follows the Arabic display path.")
	L.set_locale("unsupported")
	_expect(L.locale() == "en" and L.t(mission.title) == mission.title, "An unsupported selection falls back to English.")


func _format_signature(value: String) -> PackedStringArray:
	var signature := PackedStringArray()
	for specifier in format_pattern.search_all(value):
		if specifier.get_string() != "%%":
			signature.append(specifier.get_string())
	return signature


func _has_valid_percents(value: String) -> bool:
	var remaining := format_pattern.sub(value, "", true)
	return not remaining.contains("%")


func _expect(condition: bool, description: String) -> bool:
	assertions += 1
	if not condition:
		failures += 1
		push_error(description)
	return condition
