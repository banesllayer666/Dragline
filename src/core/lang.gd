class_name Lang
extends RefCounted
## The game's language. The code is written in English; another language is a list of English lines with their translation
## (data/lang/<locale>.json), and everything shown goes through it: controls by themselves, drawn text with Lang.t().
## A line may have gaps ("%s wants %d parts", "{who} is here"): what stands in them is found again in the finished text,
## translated too, and put in the gaps of the translation ("%2" etc. there when the order changes).

const DIR := "res://data/lang/"
const OTHERS: PackedStringArray = ["pt_PT"]

static var _loaded := {}


## "en" or "pt_PT": the one chosen, or the computer's.
static func now() -> String:
	if Settings.language != "":
		return Settings.language
	return "pt_PT" if OS.get_locale_language() == "pt" and DisplayServer.get_name() != "headless" else "en"


static func apply() -> void:
	var l := now()
	if l != "en" and not _loaded.has(l):
		var t := Lines.new()
		t.locale = l
		t.read(DIR + l + ".json")
		_loaded[l] = t
		TranslationServer.add_translation(t)
	TranslationServer.set_locale(l)


## For text that is drawn and not shown by a control.
static func t(s: String) -> String:
	return s if TranslationServer.get_locale() == "en" or s == "" else String(TranslationServer.translate(s))


## The lines of one language.
class Lines:
	extends Translation

	const KEEP := 4000
	var exact := {}
	## [[literal that must be in the text, RegEx, translation], ...], the most telling first.
	var gaps: Array = []
	var _known := {}

	func read(path: String) -> void:
		var d = JSON.parse_string(FileAccess.get_file_as_string(path))
		if d is Dictionary:
			take(d)

	func take(lines: Dictionary) -> void:
		var hole := RegEx.create_from_string("%(?:[-+0-9.]*[sdf]|%)|\\{[a-z_]+\\}")
		for en in lines:
			if lines[en] == null:
				continue
			if en.begins_with("* "):  # a point of a list: shown without its mark
				exact[en.substr(2)] = str(lines[en]).trim_prefix("* ")
			if hole.search(en) == null:
				exact[en] = str(lines[en])
				_glue(en, str(lines[en]))
				continue
			exact[en] = str(lines[en])  # some are shown before they are filled in
			var pattern := "^"
			var at := 0
			var literal := ""
			var solid := 0
			for m in hole.search_all(en):
				var between: String = en.substr(at, m.get_start() - at)
				pattern += _plain(between)
				literal = between if between.length() > literal.length() else literal
				solid += between.length()
				var h := m.get_string()
				if h == "%%":
					pattern += "%"
				elif h.ends_with("d"):
					pattern += "([-+]?[0-9][0-9,]*)"
				elif h.ends_with("f"):
					pattern += "([-+]?[0-9.]+)"
				else:
					pattern += "(.*?)"
				at = m.get_end()
			var rest: String = en.substr(at)
			pattern += _plain(rest) + "$"
			literal = rest if rest.length() > literal.length() else literal
			solid += rest.length()
			if solid < 2 and en.length() < 6:
				continue  # "%s %s" says nothing
			gaps.append([literal, RegEx.create_from_string("(?s)" + pattern), str(lines[en]), solid])
		gaps.sort_custom(func(a, b): return a[3] > b[3])

	## Half a line, with a space where the other half goes ("Bought ", " restart"): it is looked for with something there.
	func _glue(en: String, to: String) -> void:
		var bare := en.strip_edges()
		if bare.length() < 2 or en == bare or en.begins_with("  "):
			return
		var before := en.begins_with(" ")
		var after := en.ends_with(" ")
		gaps.append([en, RegEx.create_from_string("(?s)^" + ("(.+)" if before else "") + _plain(en) + ("(.+)" if after else "") + "$"),
			("%s" if before else "") + to.replace("%", "%%") + ("%s" if after else ""), bare.length(), true])

	static func _plain(s: String) -> String:
		var out := ""
		for c in s:
			out += ("\\" + c) if c in "\\^$.|?*+()[]{}" else c
		return out

	func _get_message(src: StringName, _context: StringName) -> StringName:
		return StringName(line(String(src)))

	func line(s: String, depth := 0) -> String:
		if s.length() < 2 or depth > 5:
			return exact.get(s, s)
		if _known.has(s):
			return _known[s]
		var out := _find(s, depth)
		if _known.size() > KEEP:
			_known.clear()
		_known[s] = out
		return out

	func _find(s: String, depth: int) -> String:
		if exact.has(s):
			return exact[s]
		var bare := s.strip_edges()
		if bare == "":
			return s
		if bare != s:
			var from := s.find(bare)
			return s.substr(0, from) + line(bare, depth + 1) + s.substr(from + bare.length())
		var whole := _by_gaps(s, depth, false)
		if whole != "":
			return whole
		if s.length() > 3 and s[0] == "\"" and s[-1] == "\"":
			return "\"%s\"" % line(s.substr(1, s.length() - 2), depth + 1)
		if s.ends_with(".") and not s.ends_with(".."):
			var without := s.trim_suffix(".")
			var done := line(without, depth + 1)
			if done != without:
				return done + ("." if not done.ends_with(".") else "")
		var glued := _by_gaps(s, depth, true)
		if glued != "":
			return glued
		# Put together from pieces: lines, sentences, lists.
		for cut in ["\n", "   ", ". ", "  -  ", " - ", ": ", "; ", ", "]:
			if s.contains(cut):
				var parts: Array = Array(s.split(cut))
				var done := parts.map(func(p): return line(p + ("." if cut == ". " and p != parts[-1] and exact.has(p + ".") else ""), depth + 1))
				if done != parts:
					return cut.join(done.map(func(p): return p.trim_suffix(".") if cut == ". " and p != done[-1] else p))
		return s

	## The line with gaps that fits, filled in, or "".
	func _by_gaps(s: String, depth: int, glue: bool) -> String:
		for g in gaps:
			if (g.size() > 4) != glue or (g[0] != "" and not s.contains(g[0])):
				continue
			if g[0] == " and " and s.length() > 60:
				continue  # a sentence, not two names
			var m: RegExMatch = g[1].search(s)
			if m != null:
				return _fill(g[2], m, depth)
		return ""

	func _fill(to: String, m: RegExMatch, depth: int) -> String:
		var got: Array[String] = []
		for i in range(1, m.get_group_count() + 1):
			got.append(line(m.get_string(i), depth + 1))
		var out := ""
		var next := 0
		var hole := RegEx.create_from_string("%(?:[-+0-9.]*[sdf]|[1-9]|%)|\\{[a-z_]+\\}")
		var at := 0
		for h in hole.search_all(to):
			out += to.substr(at, h.get_start() - at)
			at = h.get_end()
			var what := h.get_string()
			if what == "%%":
				out += "%"
			elif what.length() == 2 and what[1].is_valid_int():
				out += got[int(what[1]) - 1] if int(what[1]) <= got.size() else ""
			else:
				out += got[next] if next < got.size() else ""
				next += 1
		return out + to.substr(at)
