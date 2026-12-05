extends Node
## The story's progress: which case is open, which scraps are found and which
## links are locked in. Case content lives in res://data/cases/phaseN.json.

signal phase_started(phase: int)
signal scrap_collected(scrap: Dictionary)
signal case_solved(phase: int)

const LAST_CASE := 4
## After the last case: take the evidence to the newspaper.
const FINALE := 5
const CASE_PATH := "res://data/cases/phase%d.json"
const FINALE_BUILDING := "newspaper"
const FINALE_LEAD := "The trail ends at Minister Vex. Take the evidence to The Daily Tide."

## The color each phase brings back. "group" matches ColorFX.Group.
const PHASE_COLORS := {
	1: {"name": "Blue", "group": 1, "color": Color("3F6FA6"), "light_text": true},
	2: {"name": "Yellow", "group": 2, "color": Color("E2A93B"), "light_text": false},
	3: {"name": "Green", "group": 3, "color": Color("4E9A6E"), "light_text": true},
	4: {"name": "Red", "group": 4, "color": Color("D1493A"), "light_text": true},
}

## 0 opening, 1 to 4 cases, 5 finale lead.
var phase := 0
var cases := {}
var collected: Array[String] = []
var found_links: Array[int] = []


func _ready() -> void:
	for p in range(1, LAST_CASE + 1):
		cases[p] = _load_case(CASE_PATH % p)


func reset() -> void:
	phase = 0
	collected.clear()
	found_links.clear()


func start_phase(p: int) -> void:
	phase = p
	collected.clear()
	found_links.clear()
	phase_started.emit(p)


func current_case() -> Dictionary:
	return cases.get(phase, {})


func phase_color(p := -1) -> Dictionary:
	return PHASE_COLORS.get(phase if p < 0 else p, {
		"name": "", "group": 0, "color": Color("2F7F79"), "light_text": true})


## The building the current lead points to.
func lead_building() -> String:
	if phase == FINALE:
		return FINALE_BUILDING
	return current_case().get("building", "")


func lead_text() -> String:
	if phase == FINALE:
		return FINALE_LEAD
	return current_case().get("lead", "")


func scraps() -> Array:
	return current_case().get("scraps", [])


func scrap(id: String) -> Dictionary:
	for s in scraps():
		if s["id"] == id:
			return s
	return {}


func scrap_count() -> int:
	return scraps().size()


func is_collected(id: String) -> bool:
	return collected.has(id)


func collect(id: String) -> bool:
	if is_collected(id) or scrap(id).is_empty():
		return false
	collected.append(id)
	scrap_collected.emit(scrap(id))
	return true


func all_collected() -> bool:
	return scrap_count() > 0 and collected.size() >= scrap_count()


func links() -> Array:
	return current_case().get("links", [])


func is_link_found(index: int) -> bool:
	return found_links.has(index)


## Tries to link scraps a and b.
## Returns {"result": "right" | "wrong" | "again", "text": String, "index": int}.
func try_link(a: String, b: String) -> Dictionary:
	var all := links()
	for i in all.size():
		var l: Array = all[i]
		if (l[0] == a and l[1] == b) or (l[0] == b and l[1] == a):
			if found_links.has(i):
				return {"result": "again", "text": "Already linked.", "index": i}
			found_links.append(i)
			if is_solved():
				case_solved.emit(phase)
			return {"result": "right", "text": l[2], "index": i}
	for id in [a, b]:
		var nope: String = scrap(id).get("nope", "")
		if nope != "":
			return {"result": "wrong", "text": nope, "index": -1}
	return {"result": "wrong", "text": "These two don't prove anything together. Try another pair.", "index": -1}


func is_solved() -> bool:
	return links().size() > 0 and found_links.size() >= links().size()


func _load_case(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		push_error("Could not read case file %s" % path)
		return {}
	return data
