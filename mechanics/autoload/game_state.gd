extends Node
## The story's progress: which case is open and which clues ("scraps") are
## found. Case content lives in res://content/cases/phaseN.json, the calm walk and
## the first alert in opening.json. Links are only used by multiplayer's board.

signal phase_started(phase: int)
signal scrap_collected(scrap: Dictionary)
signal case_solved(phase: int)

const LAST_CASE := 4
## After the last case: take the evidence to the newspaper.
const FINALE := 5
const CASE_PATH := "res://content/cases/phase%d.json"
const OPENING_PATH := "res://content/cases/opening.json"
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
## The calm walk before the first alert (opening.json).
var opening := {}
var collected: Array[String] = []
var found_links: Array[int] = []
## Multiplayer only: Minister Vex's fake scraps planted in the open case.
var runtime_scraps: Array = []
## Phase 4: the survey of the townspeople is finished.
var survey_done := false
## Phases whose first post the phone has already shown with the posts below it faded (phase -> true).
var focus_seen := {}


func _ready() -> void:
	for p in range(1, LAST_CASE + 1):
		cases[p] = _load_case(CASE_PATH % p)
	opening = _load_case(OPENING_PATH)


func reset() -> void:
	phase = 0
	survey_done = false
	focus_seen.clear()
	collected.clear()
	found_links.clear()
	runtime_scraps.clear()


func start_phase(p: int) -> void:
	phase = p
	survey_done = false
	collected.clear()
	found_links.clear()
	runtime_scraps.clear()
	# Clues the case starts with (a post that arrives on the spy's phone).
	for s in scraps():
		if s.get("start", false):
			collected.append(s["id"])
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


## True while the lead waits for someone to say where to go: a scrap with an
## "npc_lines" (a witness) is not talked to yet. Solo only.
func lead_pending() -> bool:
	if Net.in_match:
		return false
	if current_case().has("survey") and not survey_done:
		return true
	for s in scraps():
		if s.has("npc_lines") and not is_collected(s["id"]):
			return true
	return false


func scraps() -> Array:
	return current_case().get("scraps", [])


func scrap(id: String) -> Dictionary:
	for s in scraps() + runtime_scraps:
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


## Real scraps found (Vex's fakes don't count).
func found_count() -> int:
	var n := 0
	for s in scraps():
		if collected.has(s["id"]):
			n += 1
	return n


func all_collected() -> bool:
	return scrap_count() > 0 and found_count() >= scrap_count()


## Clues a page leads to that are not found yet: a post's account, a note's
## link, an odd detail in a post's photo. They are found inside the phone.
func open_leads(id: String) -> PackedStringArray:
	var s := scrap(id)
	var leads := PackedStringArray()
	if s.get("account", "") != "":
		leads.append(s["account"])
	var link: Dictionary = s.get("link", {})
	if link.get("clue", "") != "":
		leads.append(link["clue"])
	for spot in s.get("spots", []):
		if spot.get("clue", "") != "":
			leads.append(spot["clue"])
	var open := PackedStringArray()
	for lead in leads:
		if not is_collected(lead) and not scrap(lead).is_empty() and not open.has(lead):
			open.append(lead)
	return open


## Multiplayer: Vex plants a fake scrap {id, title, detail, tell} in this case.
func add_runtime_scrap(data: Dictionary) -> void:
	runtime_scraps.append(data)


func remove_runtime_scrap(id: String) -> void:
	for i in range(runtime_scraps.size() - 1, -1, -1):
		if runtime_scraps[i]["id"] == id:
			runtime_scraps.remove_at(i)
	collected.erase(id)


func is_fake(id: String) -> bool:
	for s in runtime_scraps:
		if s["id"] == id:
			return true
	return false


## The scraps on the board: the case's own, then fakes picked up (multiplayer).
func board_scraps() -> Array:
	return scraps() + runtime_scraps


func links() -> Array:
	return current_case().get("links", [])


func is_link_found(index: int) -> bool:
	return found_links.has(index)


## Tries to link scraps a and b.
## Returns {"result": "right" | "wrong" | "again" | "fake", "text": String, "index": int}
## ("fake" only in multiplayer, with the fake's "id").
func try_link(a: String, b: String) -> Dictionary:
	for id in [a, b]:
		if is_fake(id):
			return {"result": "fake", "text": scrap(id).get("tell", "That scrap was a fake."), "index": -1, "id": id}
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
