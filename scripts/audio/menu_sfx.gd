extends AudioStreamPlayer

const MOVE := preload("res://assets/sfx/menu_move.wav")
const CONFIRM := preload("res://assets/sfx/menu_confirm.wav")
const BACK := preload("res://assets/sfx/menu_back.wav")
const NAV_ACTIONS := [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_focus_next", &"ui_focus_prev"]

var hovered_id := 0
var next_move_msec := 0


func _ready() -> void:
	bus = &"SFX"
	volume_db = -6.0


static func cue(source: Node, sound: AudioStream) -> void:
	if source.is_inside_tree():
		source.get_node("/root/MenuAudio").play_cue(sound)


func play_cue(sound: AudioStream) -> void:
	var now := Time.get_ticks_msec()
	if sound == MOVE and now < next_move_msec:
		return
	# Rapid wheel/hover events should read as individual flicks, never a buzz.
	next_move_msec = now + ceili(sound.get_length() * 1000)
	stream = sound
	play()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.relative != Vector2.ZERO and event.button_mask == 0:
		_check_hover.call_deferred()
	elif event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		for action: StringName in NAV_ACTIONS:
			if event.is_action_pressed(action, true):
				var focused := get_viewport().gui_get_focus_owner()
				if focused != null:
					_check_focus.call_deferred(weakref(focused))
				break


func _check_focus(previous: WeakRef) -> void:
	var old := previous.get_ref() as Control
	var current := get_viewport().gui_get_focus_owner()
	if old != null and old.is_inside_tree() and current != null and current != old:
		play_cue(MOVE)


func _check_hover() -> void:
	var target := get_viewport().gui_get_hovered_control()
	while target != null and not (target is BaseButton or target is Slider or target is LineEdit):
		target = target.get_parent_control()
	var id := target.get_instance_id() if target != null else 0
	if id != 0 and id != hovered_id and not (target is BaseButton and target.disabled):
		play_cue(MOVE)
	hovered_id = id
