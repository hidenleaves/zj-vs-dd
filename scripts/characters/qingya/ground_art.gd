extends RefCounted
## Full-body combat drawings, 192 x 128. All contact data stays in CharacterAtlasMotion.
const SHEET := preload("res://assets/characters/qingya/ground_art.png")

# Grip, scabbard mount, scabbard angle, sleeve occlusion. The figure faces right.
const POSES := [
	[102,67,86,44,-52,0], # 0 C1
	[85,36,81,36,-64,1], # 1 C10
	[83,41,81,35,-64,1], # 2 C11
	[103,61,85,41,-54,0], # 3 C2
	[100,55,84,39,-58,0], # 4 C3
	[101,51,84,38,-59,0], # 5 C4
	[100,40,83,37,-61,1], # 6 C5
	[90,28,81,37,-62,1], # 7 C7
	[89,23,80,37,-62,1], # 8 C8
	[87,30,81,37,-63,1], # 9 C9
	[139,37,85,40,-52,0], # 10 D0
	[136,45,86,42,-50,0], # 11 D1
	[98,70,89,48,-44,0], # 12 D10
	[127,58,87,46,-48,0], # 13 D2
	[112,75,88,49,-43,0], # 14 D3
	[120,90,90,52,-40,0], # 15 D4
	[124,102,93,54,-36,0], # 16 D5
	[131,109,95,57,-32,0], # 17 D6
	[141,112,98,62,-27,0], # 18 D7
	[137,102,96,59,-30,0], # 19 D8
	[106,85,92,53,-36,0], # 20 D9
	[126,51,89,43,-49,0], # 21 F10
	[108,49,85,39,-55,0], # 22 F5
	[114,55,86,42,-52,0], # 23 F6
	[146,51,91,43,-45,0], # 24 F8
	[143,51,91,44,-46,0], # 25 F9
	[146,48,89,48,-42,0], # 26 H10
	[147,57,90,50,-41,0], # 27 H11
	[149,62,92,50,-41,0], # 28 H12
	[142,68,92,51,-42,0], # 29 H13
	[134,68,91,51,-43,0], # 30 H14
	[84,17,78,34,-66,2], # 31 H2
	[84,9,76,37,-67,2], # 32 H3
	[92,5,78,38,-62,2], # 33 H4
	[104,7,80,40,-58,2], # 34 H5
	[123,14,83,42,-54,0], # 35 H6
	[87,15,78,37,-65,2], # 36 R10
	[86,24,80,37,-65,1], # 37 R11
	[93,31,82,38,-61,1], # 38 R5
	[91,23,80,38,-62,2], # 39 R6
	[90,10,77,39,-65,2], # 40 R7
	[100,65,87,45,-52,0], # 41 S1
	[87,33,81,36,-63,1], # 42 S10
	[84,37,81,36,-64,1], # 43 S11
	[87,42,81,36,-64,1], # 44 S12
	[87,43,81,36,-64,1], # 45 S13
	[90,56,81,36,-64,0], # 46 S14
	[97,63,81,36,-64,0], # 47 S15
	[100,50,86,41,-55,0], # 48 S2
	[96,39,84,39,-57,1], # 49 S3
	[93,36,83,38,-59,1], # 50 S4
	[92,28,82,38,-61,1], # 51 S5
	[88,20,79,38,-63,2], # 52 S6
	[88,9,77,38,-64,2], # 53 S7
	[84,23,79,37,-65,1], # 54 S9
]

# Cel, sword angle, exposed blade pixels. Zero selects the fully sheathed drawing.
const ONE := [
	[31,111,8], [33,194,34], [35,-94,34], [10,-32,34], [11,-13,34], [13,6,34],
	[21,14,34], [23,43,34], [22,78,34], [6,117,34], [39,145,34], [40,114,21],
	[37,115,5], [1,0,0], [46,0,0],
]
const TWO := [
	[14,21,34], [15,15,34], [16,6,34], [15,15,34], [30,20,34], [27,-2,34],
	[26,-29,34], [11,-38,34], [10,-52,34], [35,-78,34], [34,-106,34], [33,-151,34],
	[32,161,34], [33,113,27], [31,111,12], [8,116,6], [9,117,1], [2,0,0],
	[46,0,0],
]
const THREE := [
	[11,-42,34], [10,-58,34], [35,-87,34], [34,-111,34], [33,-107,34], [34,-89,34],
	[10,-29,34], [11,-9,34], [13,13,34], [14,31,34], [15,22,34], [16,11,34],
	[17,5,34], [18,0,34], [19,-3,34], [20,12,34], [12,29,34], [0,49,34],
	[3,68,34], [5,83,34], [6,110,34], [38,135,34], [39,148,34], [40,113,24],
	[36,112,13], [37,115,6], [1,0,0], [46,0,0],
]
const GUARD := [
	[0,17,34], [3,43,34], [5,73,34], [6,105,34], [38,131,34], [39,150,34],
	[40,114,23], [36,112,13], [37,115,6], [1,0,0], [46,0,0],
]
const SEAL := [
	[41,17,34], [48,55,34], [49,95,34], [50,123,34], [51,145,34], [52,152,34],
	[53,112,23], [52,112,11], [54,111,5], [42,0,0], [43,0,0], [44,0,0],
	[45,0,0], [46,0,0], [47,0,0],
]
const WAVE := [
	[7,115,1], [31,111,9], [33,112,25], [32,-174,34], [33,-148,34], [34,-111,34],
	[35,-83,34], [10,-39,34], [11,-9,34], [13,10,34], [30,21,34], [29,19,34],
	[28,9,34], [27,-4,34], [26,-12,34], [24,-13,34], [25,-11,34], [25,-8,34],
	[24,-6,34], [24,-4,34], [24,-3,34], [24,-3,34], [24,-3,34], [24,-4,34],
	[24,-5,34], [25,-6,34], [25,-6,34], [25,-7,34], [21,-7,34], [21,-2,34],
	[23,9,34], [22,28,34], [4,49,34], [5,71,34], [6,102,34], [38,126,34],
	[39,151,34], [40,114,24], [36,112,13], [37,115,6], [9,116,1], [1,0,0],
	[46,0,0],
]

# The off-hand sign belongs to a real guard release only, not an isolated spell
# restored by a replay or entered directly in the move viewer.
static func track(art,p) -> void:
	var state:Dictionary=art.extra_state
	var guarding:bool=p.state in [p.State.GUARD,p.State.BLOCK]
	if p.state==p.State.ATTACK and p.move==8:
		if p.age<=1:state.seal_from_guard=state.get("held_sword",false) or state.get("seal_from_guard",false)
	else:state.seal_from_guard=false
	state.held_sword=guarding

static func sample(art,p,_clips:Dictionary) -> void:
	var step:=int(p.age)-1
	var sequence:Array=[]
	if p.state==p.State.ATTACK:
		match int(p.move):
			1:sequence=ONE
			2:sequence=TWO
			3:sequence=THREE
			4:sequence=WAVE
			8:
				if art.extra_state.get("seal_from_guard",false) or art._after_guard:
					sequence=SEAL
	elif art._after_guard and art._release>=0:
		step=int(art._release)
		sequence=GUARD
	if step<0 or step>=sequence.size():return
	var key:Array=sequence[step]
	var id:int=key[0]
	var cel:Array=POSES[id]
	var angle:float=key[1]
	var visible:int=key[2]
	var hand:=Vector2(cel[0],cel[1])
	var throat:=Vector2(cel[2],cel[3])
	var tilt:float=cel[4]
	if visible>0 and visible<34:
		# Clamp the last visible blade texel to the scabbard mouth.
		throat=hand+Vector2.RIGHT.rotated(deg_to_rad(angle))*(8.+visible)*1.132
		tilt=angle-180.
	var state:="sheathed" if visible==0 else "drawn"
	if visible and (sequence==GUARD or sequence==SEAL or step>=sequence.size()-6):
		state="sheathing"
	var body={
		"rect":[(id%8)*192,(id/8)*128,192,128], "anchor":[96,116],
		"hand":[cel[0],cel[1]], "angle":angle, "exposed":float(visible)/34.,
		"back":[throat.x,throat.y], "sheath_angle":tilt, "visual_sword":state
	}
	if cel[5]==1:
		body.near_arm=[[64,35],[77,23],[93,26],[100,42],[84,54],[69,56]]
	elif cel[5]==2:
		body.near_arm=[[66,29],[78,14],[94,23],[92,40],[80,51],[69,45]]
	if sequence==GUARD or sequence==SEAL:body.return_tick=step
	art.extra_atlas=SHEET
	art.current=body
	art.frame=id
	if sequence==GUARD or sequence==SEAL:art.clip=&"idle"
