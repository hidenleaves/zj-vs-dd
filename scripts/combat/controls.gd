extends RefCounted

const KEYS := [[KEY_A,KEY_D,KEY_W,KEY_F,KEY_J,KEY_K,KEY_L],
	[KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_SLASH,KEY_COMMA,KEY_PERIOD,KEY_SEMICOLON]]
const PAD := [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_A,JOY_BUTTON_X,
	JOY_BUTTON_B,JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_Y]

static func setup() -> void:
	for i in 2:
		for k in KEYS[i].size():
			var action := "arena_%d_%d" % [i,k]
			if InputMap.has_action(action):
				continue
			InputMap.add_action(action)
			var key := InputEventKey.new()
			key.physical_keycode = KEYS[i][k]
			InputMap.action_add_event(action,key)
			var pad := InputEventJoypadButton.new()
			pad.device = 1-i
			pad.button_index = PAD[k]
			InputMap.action_add_event(action,pad)

static func read(i: int) -> Dictionary:
	var prefix := "arena_%d_" % i
	return {axis=int(Input.get_axis(prefix+"0",prefix+"1")),
		jump=Input.is_action_just_pressed(prefix+"2"), burst=Input.is_action_just_pressed(prefix+"3"),
		attack=Input.is_action_just_pressed(prefix+"4"), guard=Input.is_action_pressed(prefix+"5"),
		skill=Input.is_action_just_pressed(prefix+"6")}
