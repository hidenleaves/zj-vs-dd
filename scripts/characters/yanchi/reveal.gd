extends RefCounted
## Local reveal masks for the painted spear sheets. Geometry is built once per
## atlas cell. No viewport capture, shader on the arena, or per-frame image copy.
enum { RISE, TO_LEFT, TO_RIGHT, OUTWARD, FEATHERS, SHARDS, ARC }
const ARC_HEAD := 1.60
static var masks:Dictionary = {}

var uv:=PackedVector2Array()
var vertices:=PackedVector2Array()
var triangles:=PackedInt32Array()
var delay:=PackedFloat32Array()
var flecks:=PackedFloat32Array()
var colors:=PackedColorArray()

func _init(sheet:Texture2D,cell:Rect2,kind:int)->void:
	var w:=24 if kind in [FEATHERS,SHARDS,ARC] else 16
	var h:=20 if kind in [FEATHERS,SHARDS,ARC] else 8
	var size:=sheet.get_size()
	for j in h+1:
		for i in w+1:
			var q:=Vector2(i,j)/Vector2(w,h)
			var v:=q-Vector2(.5,.5)
			var spread:=absf(2.*v.x)
			var rise:=maxf(0.,.90-q.y)
			var grain:=float((i*53+j*89+i*j*29+j*j*13)%97)/96.-.5
			var d:=0.
			match kind:
				RISE: d=.48*q.x+.52*(1.-q.y)
				TO_LEFT: d=1.-q.x
				TO_RIGHT: d=q.x
				OUTWARD: d=.85*spread+.15*rise
				FEATHERS:
					# Feather roots, shoulder joint, primaries, curled upper tips.
					d=.33*spread+.77*rise+.08*sin(14.*spread-7.*rise)
				SHARDS:
					# Stagger adjacent ice lances without moving their bases.
					d=.60*spread+.46*rise+.065*sin(24.*spread-6.*rise)
				ARC: d=(ARC_HEAD-v.angle())/PI
			vertices.append(v)
			uv.append((cell.position+q*cell.size)/size)
			delay.append(d+.075*grain)
			flecks.append(grain)
			if i==w or j==h:continue
			var n:=j*(w+1)+i
			triangles.append_array(PackedInt32Array([n,n+1,n+w+1,n+w+1,n+1,n+w+2]))
	colors.resize(vertices.size())

static func draw(c:CanvasItem,sheet:Texture2D,cell:Rect2,kind:int,alpha:float,front:float,erase:float=-.25,depth:=0,plane:=Vector2.ZERO)->void:
	if alpha<.012 or front<=erase:return
	# The same art is shared by both players. Cache only its mask, never the texture.
	var key:=Vector4i(int(cell.position.x),int(cell.position.y),int(cell.size.x),kind)
	if not masks.has(key):masks[key]=new(sheet,cell,kind)
	var mask=masks[key]
	mask._submit(c,sheet,alpha,front,erase,depth,plane)

func _submit(c:CanvasItem,sheet:Texture2D,alpha:float,front:float,erase:float,depth:int,plane:Vector2)->void:
	for i in delay.size():
		var d:=delay[i]
		if d>=front or d<=erase-.08:
			colors[i]=Color(1.,1.,1.,0.)
			continue
		var edge:=smoothstep(front-.18,front,d)
		var a:=alpha*(1.-edge)*smoothstep(erase-.02,erase+.15,d+flecks[i]*.11)
		if depth!=0:
			# Near and far fragments share UVs and meet at the same horizon.
			a*=smoothstep(-.065,.065,depth*vertices[i].dot(plane))
		colors[i]=Color(1.,1.+.12*edge,1.+.23*edge,a)
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),triangles,vertices,colors,uv,[],[],sheet.get_rid())
