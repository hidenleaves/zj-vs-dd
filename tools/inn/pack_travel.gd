extends SceneTree
## Repack the approved PNGs at display density. Keep the original 96 × 72 mask
## and all simulation offsets intact. Run on a folder containing source PNGs.
const DIR="res://assets/inn/scroll/"
const H=preload("res://tools/inn/pack_shengui.gd")
const HEIGHTS=[61,55,46,42,42,43,41,42,60,61,61,61,61,55,47,45]
const OFFSETS=[5,3,-1,0,0,0,0,0,3,2,4,4,3,-1,1,-2]
const PEOPLE=[56,55,51,56,44,44,44,44,56,56,56,56,56,53,53,56]
const PIVOT=[-6,-13,-16,-12,0,0,0,0,2,-4,1,2,0,-2,-1,0]
const WALK=[60,61,61,60,60,60,60,60,60,54,44,54]
const BASE=[5,5,5,5,4,3,2,3,5,-4,-5,-4]
var src:String
var proof:String

func _initialize():
	var folder=OS.get_cmdline_user_args()[0].trim_suffix("/")
	src=folder+"/"
	proof=folder.get_base_dir()+"/export/"
	output("flight",page("flight",4,2,[48,55,60,54,45,56,61,54],[1,1,1,1,0,0,2,1]))
	if OS.get_cmdline_user_args().has("jump-only"):
		quit()
		return
	var high=Image.create(768,1728,false,Image.FORMAT_RGBA8)
	for i in 3:
		var strip=page(["travel","martial","action"][i],4,4,H.HEIGHTS[i],H.ANCHORS[i])
		high.blit_rect(strip,Rect2i(0,0,768,576),Vector2i(0,576*i))
	var cycles=travel_cycles()
	# Clean display poses for preparation, draw and release. The old mask is
	# private to collision queries, never used as the visible character.
	for i in 3:replace_cell(high,44+i,cycles,[16,19,21][i])
	output("hero",high)
	# Keep the menu cameo small enough for the Web startup pack. Only four
	# letter poses are needed, with no dependencies on a chapter or roster.
	var quiet=page("repose",4,4,HEIGHTS,OFFSETS)
	output("courier",quiet.get_region(Rect2i(0,288,768,144)))
	if OS.get_cmdline_user_args().has("lead-only"):
		quit()
		return
	output("repose",quiet)
	output("residents",page("residents",4,4,PEOPLE,PIVOT))
	for id in ["boxer","yanqiu","xuanling"]:
		output(id+"_walk",page(id+"_walk",4,3,WALK,BASE))
	for id in ["host","child","guest","trader","monk","waiter"]:
		var h={"host":57,"child":42,"guest":57,"trader":56,"monk":59,"waiter":54}[id]
		var numbers=[h,h,h,h,h,h]
		if id=="monk":numbers=[59,58,57,55,53,51]
		output(id,page(id,3,2,numbers,[0,0,0,0,0,0],true))
	quit()

func output(id:String,image:Image):
	assert(image.save_webp(DIR+id+".webp",false)==OK)
	image.save_png(proof+id+".png")

func page(id:String,n:int,m:int,heights:Array,offsets:Array,anchor_feet:=false):
	var img=Image.load_from_file(src+id+".png")
	assert(img!=null)
	img.convert(Image.FORMAT_RGBA8)
	var frame=img.get_size()/Vector2i(n,m)
	var atlas=Image.create(n*192,m*144,false,Image.FORMAT_RGBA8)
	for i in n*m:
		var pos=Vector2i(i%n,i/n)
		var piece=img.get_region(Rect2i(pos*frame,frame))
		for y in frame.y:
			for x in frame.x:
				if piece.get_pixel(x,y).a<.61:piece.set_pixel(x,y,Color.TRANSPARENT)
		var crop=piece.get_used_rect()
		assert(crop.has_area())
		piece=piece.get_region(crop)
		var height=2*heights[i]
		var width=mini(156,roundi(float(height)*crop.size.x/crop.size.y))
		piece.fix_alpha_edges()
		piece.resize(width,height,Image.INTERPOLATE_LANCZOS)
		var pivot=width/2+offsets[i]*2
		if anchor_feet:
			var left=width
			var right=0
			for y in range(height-9,height):
				for x in width:
					if piece.get_pixel(x,y).a>.58:
						left=mini(left,x)
						right=maxi(right,x)
			pivot=(left+right)/2
		var x0=clampi(96-pivot,2,190-width)
		atlas.blit_rect(piece,Rect2i(0,0,width,height),pos*Vector2i(192,144)+Vector2i(x0,138-height))
	return atlas

# Distances and limb placement are inspected at the two-pixel display density.
# Two poses in the draft strips were discarded. Substitute the separately drawn
# weight transfers before packing so unused anatomy never reaches a game asset.
func travel_cycles():
	var walk=page("footsteps",4,2,[60,59,61,62,60,59,61,62],[-1,4,4,-1,-2,4,4,-1])
	var run=page("stride",4,2,[57,54,56,53,56,54,56,53],[-2,0,-2,-4,0,1,-2,-4])
	var fixes=page("transfer",2,2,[61,61,54,54],[5,0,0,0])
	for rep in [[0,2],[1,6],[2,9]]:
		var i=rep[0]
		var j=rep[1]%8
		replace_cell(walk if rep[1]<8 else run,j,fixes,i,2)
	var cast=page("fold",4,2,[59,60,55,55,54,53,54,60],[2,2,0,-1,-2,-4,-3,2])
	var out=Image.create(768,864,false,Image.FORMAT_RGBA8)
	for k in 3:out.blit_rect([walk,run,cast][k],Rect2i(0,0,768,288),Vector2i(0,288*k))
	output("journey",out)
	return out

func replace_cell(target:Image,index:int,sheet:Image,frame:int,columns:int=4):
	var dst=Vector2i(index%4*192,index/4*144)
	target.fill_rect(Rect2i(dst,Vector2i(192,144)),Color.TRANSPARENT)
	target.blit_rect(sheet,Rect2i(frame%columns*192,frame/columns*144,192,144),dst)
