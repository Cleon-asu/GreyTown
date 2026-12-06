class_name ToolHints
extends Node
## Tells the player which tool to use by making its icon hop (Hud.nudge): the magnifier, the
## inventory bag, then the Phone inside it. It hops as soon as a tool is needed, and again every
## REPEAT seconds until the player uses it, so nobody gets stuck not knowing where to click.
## Solo only. Nothing hops while a panel, a cutscene or a transition is up.
##
## The need, in this order:
## 1. the phone, when the case has a post waiting on it (cases 2 to 4) that was never opened, or
##    when every clue is found and the case ends on the reply screen (case 4);
## 2. the magnifier, when the case still has clues to find and the magnifier is not in use.

const REPEAT := 10.0
const CHECK_EVERY := 0.5

var _main: Node
var _hud: Hud
var _phone: Phone
var _need := ""
var _idle := 0.0
var _check := 0.0
## The phase in which the phone was last opened.
var _phone_opened_in := -1
## Set by want_magnifier(): the magnifier is wanted in this place (phase and room) until it is used.
var _forced_key := ""


func setup(main: Node, hud: Hud, phone: Phone) -> void:
	_main = main
	_hud = hud
	_phone = phone
	hud.inventory_toggled.connect(_on_inventory_toggled)


func _process(delta: float) -> void:
	if _phone.visible:
		_phone_opened_in = GameState.phase
	_check -= delta
	if _check <= 0.0:
		_check = CHECK_EVERY
		var need := _compute()
		if need != _need:
			_need = need
			_idle = 0.0
			if _need != "":
				_fire()
	if _need == "":
		return
	if _need == "magnifier" and _main.magnifier:
		_idle = 0.0   # being used right now
		return
	_idle += delta
	if _idle >= REPEAT:
		_idle = 0.0
		_fire()


## A magnifier text was just shown: the magnifier hops now, and again every REPEAT seconds, until the
## player holds it (also when the clues are in a building). Ends when the case changes or the
## player enters or leaves a room.
func want_magnifier() -> void:
	if Net.in_match:
		return
	_forced_key = _place_key()
	_need = "magnifier"
	_idle = 0.0
	_check = CHECK_EVERY
	if not _main.magnifier:
		_fire()


func _place_key() -> String:
	var room: Node = _main._interior
	return "%d:%d" % [GameState.phase, room.get_instance_id() if room != null and is_instance_valid(room) else 0]


## Which tool is needed now: "phone", "magnifier" or "" (none).
func _compute() -> String:
	if Net.in_match or not _main._can_act() or _phone.visible:
		return ""
	var c := GameState.current_case()
	if c.is_empty() or GameState.phase < 1 or GameState.phase > GameState.LAST_CASE:
		return ""
	if not _main._has_phone:
		return ""   # the phone is still on the ground
	if _hud.is_nudging() and _need == "":
		return ""   # let one hop finish first
	for s in GameState.scraps():
		if s.get("start", false) and _phone_opened_in != GameState.phase and c.get("phone_hint", true):
			return "phone"
	var ends_on_reply := c.has("post") and not c.has("decide") and not c.has("compare") and not c.has("sort")
	if ends_on_reply and GameState.all_collected():
		return "phone"
	# The survey (case 4) is done by talking, not with the magnifier.
	if c.has("survey") and not GameState.survey_done:
		return ""
	if _main.magnifier:
		return ""
	if _forced_key != "":
		if _forced_key == _place_key() and not GameState.all_collected():
			return "magnifier"
		_forced_key = ""
	return "magnifier" if _clues_left() else ""


## Clues of this case found out in town or in a room that are still to be found.
func _clues_left() -> bool:
	for node in get_tree().get_nodes_in_group("hidden_spots"):
		var spot := node as HiddenSpot
		if spot == null or spot.phase != GameState.phase or spot.scrap_id.begins_with("ask_"):
			continue
		if spot.is_active() and not GameState.is_collected(spot.scrap_id):
			return true
	return false


func _fire() -> void:
	match _need:
		"magnifier":
			_hud.nudge_magnifier()
		"phone":
			# The bag first; once it is open, the Phone slot inside it.
			if _hud.inventory_open():
				_hud.nudge_phone_slot()
			else:
				_hud.nudge_inventory()


## The bag was opened or closed: opening it is the first step (now the Phone slot hops).
func _on_inventory_toggled(open: bool) -> void:
	_idle = 0.0
	if open and _need == "phone":
		_fire()
