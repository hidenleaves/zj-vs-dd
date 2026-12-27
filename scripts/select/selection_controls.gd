extends RefCounted
## Commands are routed by device / player, independent of GUI focus. The left
## stick generates one edge at a time and must be released before repetition.
enum Op { NONE, PREVIOUS, NEXT, ABOVE, BELOW, CONFIRM, CANCEL, SWAP, RANDOM,
		MAP_PREV, MAP_NEXT, FORMAT, START, BACK, PICK_CURRENT }
const KEY_OPS := {KEY_SPACE:Op.PICK_CURRENT,KEY_ENTER:Op.START,KEY_KP_ENTER:Op.START,KEY_ESCAPE:Op.BACK,
	KEY_TAB:Op.FORMAT,KEY_M:Op.MAP_NEXT,KEY_N:Op.MAP_PREV,
	KEY_BRACKETLEFT:Op.MAP_PREV,KEY_BRACKETRIGHT:Op.MAP_NEXT,KEY_PAGEUP:Op.MAP_PREV,KEY_PAGEDOWN:Op.MAP_NEXT}
const PAD_OPS := {
	JOY_BUTTON_DPAD_LEFT:Op.PREVIOUS,JOY_BUTTON_DPAD_RIGHT:Op.NEXT,
	JOY_BUTTON_DPAD_UP:Op.ABOVE,JOY_BUTTON_DPAD_DOWN:Op.BELOW,
	JOY_BUTTON_A:Op.CONFIRM,JOY_BUTTON_B:Op.CANCEL,JOY_BUTTON_X:Op.RANDOM,JOY_BUTTON_Y:Op.SWAP,
	JOY_BUTTON_LEFT_SHOULDER:Op.MAP_PREV,JOY_BUTTON_RIGHT_SHOULDER:Op.MAP_NEXT,
	JOY_BUTTON_BACK:Op.FORMAT,JOY_BUTTON_START:Op.START,
}
const BINDINGS := {"left":Op.PREVIOUS,"right":Op.NEXT,"jump":Op.ABOVE,
	"attack":Op.CONFIRM,"guard":Op.CANCEL,"skill":Op.RANDOM,"ranged":Op.SWAP}
var sticks:={}
var owner:=0
var pad:=false


func command(event:InputEvent,settings,online_seat:int) -> int:
	if event is InputEventKey:
		if not event.pressed or event.echo or event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
			return Op.NONE
		var key:Key=event.physical_keycode if event.physical_keycode else event.keycode
		pad=false
		if KEY_OPS.has(key):
			owner=online_seat if online_seat>=0 else int(key in [KEY_BRACKETLEFT,KEY_BRACKETRIGHT,KEY_PAGEUP,KEY_PAGEDOWN])
			return KEY_OPS[key]
		# Menu navigation must not disappear when a combat key such as
		# Guard is rebound to S. Keep advertised selection keys reserved here
		# and accept additional non-conflicting combat bindings as aliases.
		if key in [KEY_S,KEY_DOWN]:
			owner=online_seat if online_seat>=0 else int(key==KEY_DOWN)
			return Op.BELOW
		for defaults in [true,false]:
			for i in 2:
				for suffix in BINDINGS:
					var action:=StringName("p%d_%s"%[i+1,suffix])
					if (settings._default_key(action)==key if defaults else settings._has_key(action,key)):
						owner=online_seat if online_seat>=0 else i
						return BINDINGS[suffix]
		return Op.NONE
	if not (event is InputEventJoypadButton or event is InputEventJoypadMotion):
		return Op.NONE
	if online_seat<0 and event.device not in [0,1]:
		return Op.NONE
	var op:int=Op.NONE
	if event is InputEventJoypadButton and event.pressed:
		op=PAD_OPS.get(event.button_index,Op.NONE)
	elif event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
		var axis:=Vector2i(event.device,event.axis)
		var sign_now:=signi(roundi(event.axis_value))
		if absf(event.axis_value)<.32:
			sticks.erase(axis)
		elif absf(event.axis_value)>.62 and sticks.get(axis,0)!=sign_now:
			sticks[axis]=sign_now
			if event.axis==JOY_AXIS_LEFT_X:
				op=Op.NEXT if sign_now==1 else Op.PREVIOUS
			else:
				op=Op.BELOW if sign_now==1 else Op.ABOVE
	if op!=Op.NONE:
		owner=online_seat if online_seat>=0 else event.device
		pad=true
	return op
