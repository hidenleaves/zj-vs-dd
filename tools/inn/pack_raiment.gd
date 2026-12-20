extends SceneTree
## Bake the Chapter I white silk costume at import time, preserving every pose,
## pivot, grip, alpha value and collision mask. Read only Xuanyi's own cells.
const ROOT="res://assets/characters/combat_green_atlas"
const OUT="res://assets/inn/scroll/white_crane.webp"
func _initialize():
	var source=Image.new()
	assert(source.load_png_from_buffer(FileAccess.get_file_as_bytes(ROOT+".png"))==OK)
	source.convert(Image.FORMAT_RGBA8)
	var table=JSON.parse_string(FileAccess.get_file_as_string(ROOT+".json"))
	var atlas=Image.create(3072,1664,false,Image.FORMAT_RGBA8)
	var visited={}
	for clip in table.xuanyi.clips:
		var frames=table.xuanyi.clips[clip]
		for i in frames.size():
			var loc=frames[i].rect
			var rect=Rect2i(loc[0],loc[1],loc[2],loc[3])
			if rect in visited:continue
			visited[rect]=true
			var cell=source.get_region(rect)
			var eye=Vector2i.ZERO
			var body=cell.get_used_rect()
			var width=body.size.x
			var height=body.size.y
			var low=height<60 and width>101
			for y in range(body.position.y,body.end.y):
				for x in range(body.position.x,body.end.x):
					var p=cell.get_pixel(x,y)
					if p.a<.04:continue
					if p.to_rgba32()==0x1c0e1cff:eye=Vector2i(x,y)
					var edge=cell.get_pixel(x-1,y).a<.16 or cell.get_pixel(x+1,y).a<.16 or (y>0 and cell.get_pixel(x,y-1).a<.16) or (y<127 and cell.get_pixel(x,y+1).a<.16)
					var length=(x-body.position.x)/float(width) if low else (y-body.position.y)/float(height)
					var dye=silk(p,length,edge)
					dye.a=p.a
					cell.set_pixel(x,y,dye)
			assert(eye!=Vector2i.ZERO,str([clip,i]))
			veil(cell,eye)
			atlas.blit_rect(cell,Rect2i(0,0,192,128),rect.position)
	print("CRANE_COSTUME unique_regions=",visited.size())
	assert(atlas.save_webp(OUT,false)==OK)
	if OS.get_cmdline_user_args():
		assert(atlas.save_png(OS.get_cmdline_user_args()[0]+"/white_crane.png")==OK)
	quit()

func silk(p:Color,depth:float,edge:bool)->Color:
	var red=p.r8
	var green=p.g8
	var blue=p.b8
	var warm=blue-green
	var pink=red-green
	# Hair is carmine, skin and embroidery are warm. The inked contour stays dark.
	if depth>=.18 and depth<.75 and not edge:
		match (p.to_rgba32()>>8):
			0x382536:return Color("e6d2c6")
			0x392437:return Color("b39da2")
			0x271926:return Color("806576")
			0x301c29:return Color("bea3a6")
			0x402331:return Color("f3dcd3")
			0x180d1f:return Color("271a2a")
	if red<39 or green<26 or (edge and green<59) or warm< -2:return p
	var trim=float(pink)/maxi(1,red)
	if (trim>.44 and warm>7) or (warm>22 and depth<.51):return p
	if depth<.16:return p
	var value=p.get_luminance()*255.
	if depth>.854 and value<87:return p
	var v=clampf((value-32.)/52.,0.,1.)
	var tint=Color("463044").lerp(Color("bfa9ab"),smoothstep(.0,.39,v))
	tint=tint.lerp(Color("fff4e3"),smoothstep(.35,.84,v))
	if pink>24 and red>98 and blue>green:
		tint=Color("ca8866").lerp(Color("ffebbb"),smoothstep(92.,188.,value))
	var cloth=1.-smoothstep(.411,.482,trim)
	var blend=.996 if depth<.66 else .86
	if red>214 or green>172:return p
	return p.lerp(tint,cloth*blend)

# The original iris swatch occurs once in each pose. Only use the cheek
# centroid to infer roll. Never infer position from a frame rectangle.
const LACE=[
	"    sa      ",
	"   ash    h ",
	"    hgs  ha ",
	"   gashgga  ",
	" hgsa  sas  ",
	"sas     hg  ",
	" ags   ga   ",
	"  hgahhs    ",
	"    sg      ",
	"    as      ",
	"    h       ",
]
const INK={"s":Color("5e2b21"),"a":Color("bf691e"),"g":Color("ffbd36"),"h":Color("fff2b1")}
func veil(im:Image,eye:Vector2i):
	var sum=Vector2.ZERO
	for j in range(-6,7):
		for i in range(-6,7):
			var p=im.get_pixelv(eye+Vector2i(i,j))
			if p.r8>=220 and p.g8>p.b8+7:sum+=Vector2(i,j)
	var angle=atan2(-sum.x,sum.y)
	for j in range(-9,10):
		for i in range(-9,10):
			var uv=Vector2i(Vector2(i,j).rotated(-angle).round())+Vector2i(5,5)
			if uv.x<0 or uv.y<0 or uv.x>=12 or uv.y>=11:continue
			var key=LACE[uv.y][uv.x]
			var pt=eye+Vector2i(i,j)
			if key==" " or pt==eye or pt.y<0:continue
			var old=im.get_pixelv(pt)
			if old.a<.84:continue
			im.set_pixelv(pt,Color(INK[key],old.a))
