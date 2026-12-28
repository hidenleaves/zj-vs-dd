extends RefCounted
const Sheets=preload("res://scripts/presentation/action_sheets.gd")
const IDS=[208,31,11,40,33,35,10,13,21,23,22,6,39,37,1,46]
static var sheet:Texture2D
static var cards=[]
static var rest=[]
static var pages={}
static var images=[]
static var armed=[]
static var ready:Texture2D
static var turns=[]
static var turning:Texture2D
static var stride=[]
static var runner:Texture2D
static var calm:Texture2D
static var hands=[]
static func index(m):
	var t=m.texture()
	if not t is AtlasTexture:return -1
	var path=t.atlas.resource_path
	if m.character_id in ["qingya","xuanyi"] and m.get("_source"):
		var bank=460 if m.character_id=="qingya" else 476
		if m.current.has("fall_cel"):
			return bank+4+clampi(m.current.fall_cel,0,11)
		if m.clip in [&"hurt",&"ko",&"down"]:
			var state=m._source.get_ref()
			var fighter=state.hd_actor.get_ref() if state.hd_actor else null
			if fighter and (fighter.fallen or fighter.state==fighter.State.KO or m.clip==&"down") and not fighter.grounded:
				return bank+(2 if fighter.vy< -5 else 3)
			if m.clip==&"hurt":
				# Keep recoil during contact. Relax before idle without changing lock or inputs.
				return bank+[0,1,1,1,1,1,1,0][clampi(state.time,0,7)]

	if m.character_id=="xuanyi":
		var x=m._source.get_ref()
		if m.clip==&"guard":
			if x.hd_fan_load>=0:return [448,449,450,451,447,446][x.hd_fan_load]
			if x.time<6:return [440,441,442,442,443,444][maxi(0,x.time)]
			return [444,445,446,447,446,445][posmod(x.time-5,24)/4]
		if m.clip==&"idle" and path.ends_with("/xuanyi/ground_art.png") and m.frame in range(12,16):
			return 440+clampi(mini(x.hd_fan_relax-1,3)-m.frame+12,0,3)
		if x.hd_turn>=0 and m.clip in [&"run",&"idle"]:
			var n=x.hd_age
			match x.hd_phase:
				0:
					if x.hd_lead in [14,15,16,17]:return [428,429,430,426,421,427,420,196][n]
					if x.hd_lead in [4,5,6,7,8,9]:return [431,432,426,421,427,420,196,196][n]
					return [425,422,426,421,427,420,196,196][n]
				4:return [296,297,298,290,289,288,219,196][n]
				8:return [420,421,422,423,424,145,146,147][n]
				12:return ([296,297,298,300,301,302,146,147] if x.hd_lead in range(7,18) else [212,297,298,300,301,302,146,147])[n]
				16:return [208,209,210,288,289,290,291,147][n]
		if m.clip==&"run":
			var tick=posmod(int(x.time)+x.hd_cycle_bias,24)
			return {14:200,15:220,16:184,17:192,18:193,19:221,20:187,21:181,22:182,23:183}.get(tick,144+int(tick/2))
		if path.ends_with("/combat_green_atlas.png") and m.clip==&"idle" and m.frame==9:return 80+int(x.time%46*12/46)
		return -1
	if m.character_id=="qingya" and m.get("_source"):
		var track=m._source.get_ref()
		# Display only. Each age is selected from the existing strike clock, including hitstop.
		if m.clip==&"attack_2" and track.clip==m.clip:
			var tick=clampi(track.time,0,19)
			if tick<4:
				if track.hd_combo_from>=9:return [353,354,355,356][tick]
				if track.hd_combo_from>=7:return [357,358,355,356][tick]
				return [320,358,355,356][tick]
			return [324,325,326,327,328,329,330,331,332,352,125,126,282,127,60,52][tick-4]
		if m.clip==&"attack_3" and track.clip==m.clip:
			var tick=clampi(track.time,0,28)
			if tick<4:
				match track.hd_combo_from:
					8:return [328,359,329,330][tick]
					9:return [359,329,330,360][tick]
					10:return [330,361,360,362][tick]
					11:return [361,331,360,362][tick]
					_:return [327,328,329,330][tick]
			return [333,334,335,336,337,338,363,364,368,365,366,367,356,346,347,348,349,350,351,352,125,126,127,60,52][tick-4]
		# At close range the attacker braces the elbow, keeping the steel at its proper length.
		if m.clip==&"attack_1" and track.hd_actor and track.has_meta(&"_illustrated_guard"):
			var actor=track.hd_actor.get_ref()
			var rival=track.get_meta(&"_illustrated_guard").get_ref()
			if actor and rival and rival.kind in [1,3] and actor.move==1 and actor.contact and not actor.confirmed and actor.age<=7 and rival.state==rival.State.BLOCK:
				if absf(actor.x-rival.x)<=42:return 98
				if absf(actor.x-rival.x)<=50:return 97
		# Read contact at draw time. Animation advance runs before the hit resolves.
		if m.clip==&"attack_1" and track.time in [3,4] and track.hd_actor:
			var fighter=track.hd_actor.get_ref()
			if fighter and fighter.move==1 and (fighter.contact or fighter.confirmed):return 2
		if track.hd_carry:
			if m.clip==&"dash":
				return [224,225,66,67,68,226,227][clampi(track.time,0,6)]
			if m.clip==&"attack_1" and track.time>=0 and track.time<8:
				return [232,231,229,230,2,234,233,235][track.time]
		if track.hd_defend_in>=0 and m.clip==&"guard":
			return [312,314,435,315,316,317][track.hd_defend_in]
		if track.hd_pivot_cut:
			if m.clip==&"attack_1" and track.time in [0,1,2]:return [312,314,434][track.time]
			if m.clip==&"dash":return [280,65,66,67,68,69,281][clampi(track.time,0,6)]
		if track.hd_end>=0 and m.clip==&"idle":
			return [120,121,123,164,165,166,127,60,52][track.hd_end]
	if path.ends_with("/combat_green_atlas.png") and m.clip==&"dash":return 64+clampi(m.frame,0,5)
	if path.ends_with("/combat_green_atlas.png") and m.clip in [&"idle",&"run"]:
		var owner=m._source.get_ref() if m.get("_source") else m
		if owner.hd_turn>=0:
			var n=owner.hd_age
			match owner.hd_phase:
				0:return [274,275,269,270,271,438][n]
				4,20:return [262,278,279,265,270,438][n]
				8:return [100,101,259,102,103,261][n]
				12:return [263,278,279,265,266,267][n]
				16:return [256,257,258,259,260,261][n]
				24:return [268,269,270,271,276,277][n]
	var id=int(t.region.position.x/192)+int(t.region.position.y/128)*int(t.atlas.get_width()/192)
	if path.ends_with("/combat_green_atlas.png") and m.clip==&"run" and id>=196 and id<208:return 390+posmod(int(m._source.get_ref().time)-6,24)
	if path.ends_with("/combat_green_atlas.png") and m.clip==&"guard" and id>=215 and id<=220:return 112+id-215
	if path.ends_with("/qingya/ground_art.png") and m.clip==&"idle":
		return {0:161,3:162,5:119,6:120,38:121,39:164,40:165,36:166,37:127,1:60,46:52}.get(id,-1)
	if path.ends_with("/qingya/ground_art.png"):return {13:96,21:97,23:98,22:108,6:99,31:61,33:62,35:4,10:5,39:124,40:125,37:126,1:127,46:52}.get(id,IDS.find(id))
	if path.ends_with("/combat_green_atlas.png") and (m.clip==&"idle" or id==274):
		var actor=m._source.get_ref() if m.get("_source") else m
		var time=int(actor.time) if m.clip==&"idle" else 0
		return 52+int(time%48/6)
	return -1
static func slot(m):
	if not Engine.has_meta("hd_action_sheets"):return -1
	return index(m)
# first slot, atlas basename, populated cells, columns
const HD_BANK=[
	[460,"qd26",16,4],[476,"xb27",16,4],
	[440,"xguard24",12,4],
	[208,"xt",16,4],
	[282,"qheel20",4,4],[438,"QDashHD/heel/heel",1,4],[428,"xb19",6,3],[434,"qw19",3,3],[288,"xp",16,4],[312,"qr15",6,3],[420,"x17",8,4],
	[256,"QDashHD/turn/pivot",20,4],[276,"QDashHD/turn/cut",6,3],
	[320,"QDashHD/combo/chain0",16,4],[336,"QDashHD/combo/chain1",16,4],[352,"QDashHD/combo/chain2",1,1],
	[353,"QDashHD/combo/r2/link0",16,4],
	[390,"QDashHD/stride/stride",24,6],
	[224,"QDashHD/interrupt",12,4],
	[64,"dash",6,3],[80,"x-idle",12,4],[96,"bridge",12,4],
	[108,"finish",2,2],[112,"guard",12,4],[124,"step",4,4],
	[128,"release",4,4],[144,"x-stride",12,4],[160,"guard9",8,4],
	[176,"x4",8,4],[184,"x5",4,4],[192,"x6",12,4],
]
static func card(i):
	if i>=64:
		if pages.has(i):
			Sheets.use(pages[i].atlas)
			return pages[i]
		for record in HD_BANK:
			var first=int(record[0])
			var count=int(record[2])
			if i<first or i>=first+count:continue
			var cols=int(record[3])
			var source=Sheets.image(Sheets.ROOT+"/"+record[1]+"_atlas.png")
			assert(source and source.get_width()==cols*576 and source.get_height()*cols>=count*384)
			source.generate_mipmaps()
			var asset=ImageTexture.create_from_image(source)
			images.append(asset)
			for j in count:
				var part=AtlasTexture.new()
				part.atlas=asset
				part.region=Rect2(j%cols*576,j/cols*384,576,384)
				pages[first+j]=part
			Sheets.track(asset,pages,range(first,first+count),images)
			return pages[i]
		push_error("No art for cel %d"%i)
		return null
	if i>=52:
		if armed.is_empty():
			var idle=Sheets.image(Sheets.ROOT+"/draw_atlas.png")
			idle.generate_mipmaps()
			ready=ImageTexture.create_from_image(idle)
			for j in 12:
				var piece=AtlasTexture.new()
				piece.atlas=ready
				piece.region=Rect2(j%4*576,j/4*384,576,384)
				armed.append(piece)
		return armed[i-52]
	if i>=40:
		if turns.is_empty():
			var idle=Sheets.image(Sheets.ROOT+"/turn_atlas.png")
			idle.generate_mipmaps()
			turning=ImageTexture.create_from_image(idle)
			for j in 12:
				var piece=AtlasTexture.new()
				piece.atlas=turning
				piece.region=Rect2(j%4*576,j/4*384,576,384)
				turns.append(piece)
		return turns[i-40]
	if i>=28:
		if stride.is_empty():
			var idle=Sheets.image(Sheets.ROOT+"/run_atlas.png")
			idle.generate_mipmaps()
			runner=ImageTexture.create_from_image(idle)
			for j in 12:
				var piece=AtlasTexture.new()
				piece.atlas=runner
				piece.region=Rect2(j%4*576,j/4*384,576,384)
				stride.append(piece)
		return stride[i-28]
	if i>=16:
		if rest.is_empty():
			var idle=Sheets.image(Sheets.ROOT+"/idle_atlas.png")
			idle.generate_mipmaps()
			calm=ImageTexture.create_from_image(idle)
			for j in 12:
				var piece=AtlasTexture.new()
				piece.atlas=calm
				piece.region=Rect2(j%4*576,j/4*384,576,384)
				rest.append(piece)
		return rest[i-16]
	if cards.is_empty():
		var path=Sheets.ROOT+"/"
		var img=Sheets.image(path+"hd_atlas.png")
		img.fix_alpha_edges()
		img.generate_mipmaps()
		sheet=ImageTexture.create_from_image(img)
		hands=JSON.parse_string(FileAccess.get_file_as_string(path+"anchors.json"))
		for j in 16:
			var c=AtlasTexture.new()
			c.atlas=sheet
			c.region=Rect2(j%4*768,j/4*512,768,512)
			cards.append(c)
	return cards[i]
static func hand(i):
	card(i)
	return Vector2(hands[i][0],hands[i][1])

static var steel:CanvasTexture
static func weapon(c,asset,exposed,tint,sc):
	if not steel:
		var raw=Sheets.image(Sheets.ROOT+"/blade.png")
		raw.fix_alpha_edges()
		raw.resize(543,181,Image.INTERPOLATE_LANCZOS)
		steel=CanvasTexture.new()
		steel.diffuse_texture=ImageTexture.create_from_image(raw)
		steel.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	if asset=="drawn":
		var length=13.+34.*exposed
		c.draw_texture_rect_region(steel,Rect2(-5,-8,length,16),Rect2(19.75,13.75,142.25+361.5*exposed,84),tint)
	else:
		c.draw_texture_rect_region(steel,Rect2(-30,-2.65,30,10),Rect2(132.75,112.5,367.5,63),tint)
		if asset=="sheathed":
			c.draw_texture_rect_region(steel,Rect2(-1,-5.5,-12,11),Rect2(19.75,13.75,142.25,84),tint)
