extends SceneTree
## Offline. Source PNGs stay outside the exported project.
## Coordinates are relative to a 2172 × 724 reference, before pixel resampling.
const TARGET = "res://assets/inn/scroll/"
const CUTS = {
	"engine":[538,[
		[1526,132,1690,115,1758,140,1808,223,1865,235,1835,310,1769,350,1732,391,1727,475,1586,512,1425,510,1352,462,1433,363,1515,290],
		[885,174,951,173,951,265,891,266]
	],.35],
	"eaves":[554,[
		[435,0,2014,0,2057,164,1981,255,1780,319,1798,434,1670,461,1656,549,482,549,462,507,347,478,333,361,342,198,409,146]
	],.39],
	"altar_roof":[543,[
		[915,0,1775,0,1691,31,1839,122,1720,214,1657,371,1610,447,416,444,406,278,560,151,818,151,929,174]
	],.54],
	"inn":[540,[
		[775,0,1762,0,1776,222,1882,271,1899,348,1695,354,1695,396,1498,390,1429,382,1370,459,1196,458,1154,377,1107,386,1102,434,1067,403,1096,370,1075,333,1033,288,1044,231,979,238,957,192,989,97,916,69,929,3]
	]],
	"gallery":[505,[
		[937,160,1185,161,1188,83,1218,83,1220,175,1263,176,1263,94,1398,94,1445,132,1445,371,816,371,876,321,965,275,924,237],
		[2058,100,2160,100,2157,214,2058,223]
	]],
	"kitchen":[540,[
		[1832,0,2171,0,2171,104,2080,122,2050,164,1985,151,1911,152,1889,176,1843,170,1872,79],
		[1925,450,1925,329,1935,296,1975,251,2020,249,2060,266,2096,303,2095,420,2076,451]
	]],
	"pass":[498,[
		[914,0,1550,0,1460,227,1454,261,1325,302,1241,263,881,246,780,189,766,140,813,94],
		[1642,90,1830,90,1851,256,1822,315,1732,312,1730,266,1690,255],
		[1034,433,1229,406,1315,424,1453,490,1431,634,1166,692,1016,637,926,503]
	]],
	"library":[540,[
		[187,144,309,168,305,220,341,255,351,281,353,421,188,414],
		[1777,343,1831,350,1862,338,1900,379,1962,382,1961,496,1829,499,1792,415]
	]]
}
const SHOTS=["correspondence","satchel","cartouche","letterdawn","oldpainting","redpainting","tea","leftknot","hush","jadejoined","sliver","crack","umbrella","ledgerpage","cakes","thirdwatch","lamplit","bellfox","emptybell","warden","tend","bluebook","backpage","tiles","dawnroad","dream_tea","drop","wrap","threading","pulltight","foxrain","stride_memory","oilpaper","footprints","mercy","hesitate","afterstrike","lightsout","silver","paperbridge"]
const BAMBOO=[533,[
	[521,0,1930,0,1900,145,1790,219,1661,246,1508,373,1390,463,1348,531,995,531,976,499,907,486,794,516,732,478,638,436,614,312,807,308,772,226,862,172,673,137]
],.15]
const ATLAS = {"provisions":[4,4,160,160],"cloudpass":[3,3,224,160],"gazetteer":[3,3,224,160],"persimmon":[4,3,192,192],"talisman":[4,4,96,96],"service":[3,2,64,64],"waymarks":[4,4,64,64],"borrowed":[4,4,112,112],"tokens":[4,4,64,64],"postmark":[4,4,96,96],"flashes":[4,4,128,128],"omens":[4,4,96,96],"arts":[4,4,64,64],"weather":[4,4,64,64],"relics":[4,4,64,64],"objects":[4,4,64,64]}
var src:String
var proof:String

func _initialize():
	var args=OS.get_cmdline_user_args()
	src=args[0].trim_suffix("/")+"/"
	proof=args[0].trim_suffix("/").get_base_dir()+"/export/"
	DirAccess.make_dir_recursive_absolute(TARGET)
	DirAccess.make_dir_recursive_absolute(proof)
	for id in CUTS:
		if args.size()>1 and not args.has(id):continue
		landscape(id,CUTS[id])
	for id in ["day","night","red"]:
		if args.size()>1 and not args.has(id):continue
		landscape(id,CUTS.inn)
	if args.size()==1 or args.has("silk"):
		var silk=read("silk")
		for i in 4:
			var edges=[72,375,619,905,1197]
			var part=silk.get_region(Rect2i(0,edges[i],silk.get_width(),edges[i+1]-edges[i]))
			for y in part.get_height():
				for x in part.get_width():
					if part.get_pixel(x,y).a<.3:part.set_pixel(x,y,Color.TRANSPARENT)
			part=part.get_region(part.get_used_rect())
			part.fix_alpha_edges()
			part.resize(480,92 if i==0 else 80,Image.INTERPOLATE_LANCZOS)
			write("silk"+str(i),part)
	if args.size()==1 or "haze" in args:
		var mist=read("haze")
		mist.fix_alpha_edges()
		mist.resize(512,171,Image.INTERPOLATE_LANCZOS)
		write("haze",mist,true)
	if args.size()==1 or "roofline" in args:railing()
	for id in ["mistnight","mistred"]:
		if args.size()>1 and not args.has(id):continue
		landscape(id,BAMBOO)
	if args.size()==1 or args.has("halfmoon"):
		var lead:Image=read("halfmoon")
		for y in lead.get_height():
			for x in lead.get_width():
				if lead.get_pixel(x,y).a<.58:lead.set_pixel(x,y,Color.TRANSPARENT)
		lead=lead.get_region(lead.get_used_rect())
		lead.fix_alpha_edges()
		lead.resize(roundi(610.*lead.get_width()/lead.get_height()),610,Image.INTERPOLATE_LANCZOS)
		write("halfmoon",lead,true)
	for id in SHOTS+["skylight"]:
		if args.size()>1 and not args.has(id):continue
		var still=read(id)
		if id=="umbrella":still=still.get_region(Rect2i(95,0,1488,837))
		still.resize(1152 if id=="skylight" else 960,384 if id=="skylight" else 540,Image.INTERPOLATE_LANCZOS)
		write("westward" if id=="dawnroad" else id,still,true)
		if id=="lightsout":windows(still)
		if id=="silver":reflection(still)
		if id=="paperbridge":balustrade(still)
		if id=="thirdwatch":
			# Two small registrations at the window. Animate only the light
			# on the cloud and moon disk. Leave the black eave in front.
			for variant in ["pale","rouge"]:
				var shard=still.get_region(Rect2i(564,36,160,152))
				for yy in 152:
					for xx in 160:
						var pixel=shard.get_pixel(xx,yy)
						var bias=(xx+yy*.7-169.)/78.
						var w=smoothstep(.21,.57,pixel.get_luminance())*smoothstep(-.53,.91,bias)
						w*=1.-smoothstep(72.,91.,Vector2((xx-72.)*.927,yy-68.).length())
						var tint=Color(.81,1.11,1.38) if variant=="pale" else Color(1.59,.23,.31)
						var tone=Color.WHITE.lerp(tint,w)
						if variant=="pale":
							var g=pixel.get_luminance()
							pixel=pixel.lerp(Color(g,g,g),minf(1.,w*2.))
						shard.set_pixel(xx,yy,pixel*tone)
				write("orbit_"+variant,shard,true)
		var memory={"umbrella":"rain","sliver":"ash","redpainting":"sleeve"}
		if id in memory:
			still.resize(512,288,Image.INTERPOLATE_LANCZOS)
			write("memory_"+memory[id],still,true)
		if id in ["oldpainting","redpainting"]:
			still.resize(152,86,Image.INTERPOLATE_LANCZOS)
			write("hung_"+id,still,true)
	for id in ATLAS:
		if args.size()>1 and not args.has(id):continue
		slice_sheet(id,ATLAS[id])
	quit()

func read(id):
	var image=Image.load_from_file(src+id+".png")
	assert(image!=null,id)
	image.convert(Image.FORMAT_RGBA8)
	return image

func write(name:String,im:Image,photo:=false):
	assert(im.save_webp(TARGET+name+".webp",photo,.932)==OK)
	assert(im.save_png(proof+name+".png")==OK)

func landscape(id:String,recipe:Array):
	var source:Image=read(id)
	var cut=roundi(source.get_height()*recipe[0]/724.)
	var far=Image.create(1280,249,false,Image.FORMAT_RGBA8)
	var sky=Image.create(1280,249,false,Image.FORMAT_RGBA8)
	var mid=source.get_region(Rect2i(0,0,source.get_width(),cut))
	var deck=source.get_region(Rect2i(0,cut,source.get_width(),source.get_height()-cut))
	var edge=Image.create(1280,56,false,Image.FORMAT_RGBA8)
	# Transform only the open sky strip containing the moon, narrowing along x
	# before mapping the 3:1 concept to the wider walking canvas.
	var orb={"mistnight":[1582,28,21,58],"mistred":[1520,50,44,114],"eaves":[1140,103,104,202],"red":[1401,189,114,290],"inn":[1402,208,54,130],"night":[1477,79,25,97],"gallery":[1349,127,50,82]}
	if id in orb:
		var q=orb[id]
		var center=Vector2i(q[0],q[1])
		var old=mid.duplicate()
		var aspect=1280.*recipe[0]/(249.*2172.)
		for x in range(q[0]-q[3],q[0]+q[3]):
			for y in range(maxi(0,q[1]-q[3]),mini(cut,q[1]+q[3])):
				var pt=Vector2i(x,y)
				var power=1.-smoothstep(q[2]*.83,q[3],Vector2(pt-center).length())
				var sample_x=clampi(roundi(q[0]+(x-q[0])*lerpf(1.,aspect,power)),0,mid.get_width()-1)
				mid.set_pixel(x,y,old.get_pixel(sample_x,y))
	mid.resize(1280,249,Image.INTERPOLATE_LANCZOS)
	deck.resize(1280,111,Image.INTERPOLATE_LANCZOS)
	var preview=Image.create(1280,360,false,Image.FORMAT_RGBA8)
	preview.blit_rect(mid,Rect2i(0,0,1280,249),Vector2i.ZERO)
	preview.blit_rect(deck,Rect2i(0,0,1280,111),Vector2i(0,249))
	preview.save_png(proof+id+"_base.png")
	var polygons=[]
	for row in recipe[1]:
		var mask=PackedVector2Array()
		for j in range(0,row.size(),2):
			mask.append(Vector2(row[j]*1280./2172.,row[j+1]*249./recipe[0]))
		polygons.append(mask)
	for y in 249:
		for x in 1280:
			for poly in polygons:
				if not Geometry2D.is_point_in_polygon(Vector2(x,y),poly):continue
				var p=mid.get_pixel(x,y)
				var high=y<roundi(249.*(recipe[2] if recipe.size()>2 else .42))
				var layer=sky if high else far
				layer.set_pixel(x,y,p)
				mid.set_pixel(x,y,Color.TRANSPARENT)
				break
	for layer in [sky,far]:
		# Edge padding is hidden under the architecture, used only for 1-4 px drift.
		for y in 249:
			var last=-100
			var v=Color.TRANSPARENT
			for x in 1280:
				var p=layer.get_pixel(x,y)
				if p.a>.4:
					for dx in range(1,mini(7,mini(x+1,(x-last+1)/2))):
						layer.set_pixel(x-dx,y,p)
					last=x
					v=p
				elif x-last<=6:layer.set_pixel(x,y,v)
	for x in 1280:
		var s=roundi(89-27*pow(absf(x-640)/640,6)+3*cos(x*.04))
		edge.blit_rect(deck,Rect2i(x,s,1,111-s),Vector2i(x,s-55))
		for j in range(s,111):deck.set_pixel(x,j,deck.get_pixel(x,2*s-1-j) if j-s<10 else Color.TRANSPARENT)
	for item in [["sky",sky],["far",far],["mid",mid],["floor",deck],["front",edge]]:
		write(id+"_"+item[0],item[1],true)

func slice_sheet(id:String,grid:Array):
	var source:Image=read(id)
	var cols=grid[0]
	var rows=grid[1]
	var w=grid[2]
	var h=grid[3]
	var atlas=Image.create(cols*w,rows*h,false,Image.FORMAT_RGBA8)
	var tiles=[]
	var idols=read("idols") if id=="tokens" else null
	var keeps=read("fourkeeps") if id=="provisions" else null
	for i in rows*cols:
		var x=roundi(source.get_width()*float(i%cols)/cols)
		var y=roundi(source.get_height()*float(i/cols)/rows)
		var x2=roundi(source.get_width()*float(i%cols+1)/cols)
		var y2=roundi(source.get_height()*float(i/cols+1)/rows)
		if id=="gazetteer":
			var edges=[0,473,959,1448]
			x=edges[i%3]
			x2=edges[i%3+1]
		if id=="persimmon":
			var sy=[0,365,716,1086]
			y=sy[i/4]
			y2=sy[i/4+1]
		if id=="postmark":
			var sx=[0,308,624,940,1254]
			var sy=[0,295,625,922,1254]
			x=roundi(sx[i%4]*source.get_width()/1254.)
			x2=roundi(sx[i%4+1]*source.get_width()/1254.)
			y=roundi(sy[i/4]*source.get_height()/1254.)
			y2=roundi(sy[i/4+1]*source.get_height()/1254.)
		if id=="flashes":
			var bounds=[0,310,611,914,1254]
			y=roundi(bounds[i/4]*source.get_height()/1254.)
			y2=roundi(bounds[i/4+1]*source.get_height()/1254.)
		if id=="omens":
			var sy=[0,321,606,909,1254]
			var sx=[0,336,620,926,1254]
			x=roundi(sx[i%4]*source.get_width()/1254.)
			x2=roundi(sx[i%4+1]*source.get_width()/1254.)
			y=roundi(sy[i/4]*source.get_height()/1254.)
			y2=roundi(sy[i/4+1]*source.get_height()/1254.)
		if id=="tokens":
			var margins=[0,314,610,940,1254]
			y=margins[i/4]
			y2=margins[i/4+1]
		var tile=source.get_region(Rect2i(x,y,x2-x,y2-y))
		if id=="provisions":
			match i:
				0:tile=keeps.get_region(Rect2i(0,0,626,626))
				1:tile=keeps.get_region(Rect2i(626,0,628,626))
				7:tile=keeps.get_region(Rect2i(582,626,672,628))
				9:tile=source.get_region(Rect2i(314,640,313,286))
				10:tile=keeps.get_region(Rect2i(0,626,582,628))
				13:tile=source.get_region(Rect2i(314,935,309,319))
				14:tile=source.get_region(Rect2i(623,935,312,319))
				15:tile=source.get_region(Rect2i(935,935,319,319))
		if id=="tokens" and i in [8,9,10]:tile=idols.get_region(Rect2i((i-8)*724,0,724,724))
		for ty in tile.get_height():
			for tx in tile.get_width():
				if tile.get_pixel(tx,ty).a<(.065 if id in ["weather","flashes","omens","postmark","borrowed","talisman"] else .64 if id in ["tokens","waymarks","service","persimmon","gazetteer","cloudpass","provisions"] else .22):tile.set_pixel(tx,ty,Color.TRANSPARENT)
		if id in ["flashes","omens","postmark","borrowed","talisman"]:
			for yy in tile.get_height():
				for xx in tile.get_width():
					var d=minf(minf(xx+1,tile.get_width()-xx),minf(yy+1,tile.get_height()-yy))
					if d<12:
						var pix=tile.get_pixel(xx,yy)
						pix.a*=smoothstep(0.,12.,d)
						tile.set_pixel(xx,yy,pix)
		var crop=tile.get_used_rect()
		assert(crop.has_area(),id+str(i))
		tiles.append(tile.get_region(crop))
	for i in tiles.size():
		var tile:Image=tiles[i]
		var ratio=minf((w-4.)/tile.get_width(),(h-4.)/tile.get_height())
		tile.fix_alpha_edges()
		tile.resize(maxi(1,roundi(tile.get_width()*ratio)),maxi(1,roundi(tile.get_height()*ratio)),Image.INTERPOLATE_LANCZOS)
		var shift=Vector2i((w-tile.get_width())/2,(h-tile.get_height())/2 if id in ["provisions","flashes","omens","postmark","borrowed","talisman"] else h-tile.get_height()-2)
		atlas.blit_rect(tile,Rect2i(Vector2i.ZERO,tile.get_size()),Vector2i(i%cols*w,i/cols*h)+shift)
		var part=atlas.get_region(Rect2i(i%cols*w,i/cols*h,w,h))
		part.save_png(proof+id+"_%02d.png"%i)
	write(id,atlas)

# The previous roof cut retained a strip of old sky above the stone rail.
# Isolate the original finials and keep the ground and pavilion registration.
func railing():
	var im:Image=read("roofline")
	var high=im.get_region(Rect2i(0,0,im.get_width(),roundi(im.get_height()*.738)))
	high.resize(1280,249,Image.INTERPOLATE_LANCZOS)
	var mid=Image.load_from_file(ProjectSettings.globalize_path("res://assets/inn/stages/roof_mid.webp"))
	mid.convert(Image.FORMAT_RGBA8)
	# An isolated point at the left eave is outside the new sky at camera zero.
	# Keep the source brushwork here when the obsolete far layer is absent.
	mid.set_pixel(159,171,high.get_pixel(159,171))
	for y in range(197,218):
		for x in range(439,1085):
			mid.set_pixel(x,y,Color.TRANSPARENT)
			if y<201:continue
			for center in [525,628,732,837,943,1050]:
				var width=[1,2,3,3,4,6,7,7,6,4,4,5,6,6,7,7,7][y-201]
				if absi(x-center)<=width:
					mid.set_pixel(x,y,high.get_pixel(x,y))
					break
	write("roofline",mid,true)

# Bake only lamp light and its reflection, excluding the moon and plum boughs.
# The projection below the town skyline fits a 960 × 396 overlay.
func windows(still:Image):
	var cold=Image.create(960,396,false,Image.FORMAT_RGBA8)
	for v in 396:
		for x in 960:
			var p=still.get_pixel(x,v+144)
			var light=smoothstep(.018,.225,p.r-p.b+.24*(p.g-p.b))
			light*=smoothstep(.088,.29,p.g)*smoothstep(.12,.42,p.r)
			if light<.005:continue
			var value=p.get_luminance()
			var night=Color(.067,.071,.144)+Color(.095,.123,.221)*value
			if v>128 and x>296 and x<695 and p.g<p.b+.04:
				night=Color(.12,.124,.24)+Color(.093,.126,.207)*value
			night.a=light
			cold.set_pixel(x,v,night)
	write("lamps",cold)

# Use the glass's own patina as an opacity mask. The scratched highlights
# and flowers stay in front of both versions of the downstairs painting.
func reflection(still:Image):
	var film=Image.create(432,216,false,Image.FORMAT_RGBA8)
	for side in 2:
		var old=read("oldpainting" if side==0 else "redpainting")
		old.resize(448,252,Image.INTERPOLATE_LANCZOS)
		old.flip_x()
		for y in 216:
			for x in 216:
				var glass=still.get_pixel(432+x,136+y)
				var ray=Vector2(x-108.,y-108.)
				var r=ray.length()/108.
				if r>=1.:continue
				var fade=1.-smoothstep(.72,1.,r)
				fade*=smoothstep(-.025,.068,glass.g-glass.r)
				fade*=1.-.83*smoothstep(.28,.78,glass.get_luminance())
				if fade<.01:continue
				var uv=Vector2i(Vector2(201,126)+ray*(1.04+.12*r*r))
				var color=old.get_pixelv(uv)
				color*=Color(.88,1.,.94,fade)
				film.set_pixel(x+216*side,y,color)
	write("glass",film,true)

# Preserve the open spaces in the painted stone rail as the figure crosses.
func balustrade(still:Image):
	var band=still.get_region(Rect2i(288,216,288,72))
	for x in 288:
		var offset=x+288.-473.
		var height=23.7+offset*offset*.00074
		var cap=false
		for upright in [312,363,416,533]:
			if absi(x+288-upright)<6:cap=true
		for y in 72:
			var p=band.get_pixel(x,y)
			if y<height-(10. if cap else 2.):
				p.a=0.
			elif y<height+8.:
				p.a=1.-smoothstep(.55,.81,p.get_luminance())
			band.set_pixel(x,y,p)
	band.fix_alpha_edges()
	write("paperrail",band)
