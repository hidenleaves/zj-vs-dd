extends RefCounted
## The last body-only spear drawing has both hands closed on a vertical shaft.
## Release the wide stance, lift the butt, plant it and let the scarf settle.
const PHOTO:=Vector2(432,288)
const CROP:=Rect2(31,20,92,75)
const ROOT:=Vector2(77,89)
const BELT:=Vector2(79,56)
const LOWER:=Vector2(90.5,52.)
const UPPER:=Vector2(90.5,44.)
const X:=[31,49,58,63,68,73,77,82,85,88,91,94,101,123]
const Y:=[20,27,36,40,43,46,49,52,55,60,68,74,80,85,89,95]
var grip:=Vector2.ZERO
var axis:=Vector2.UP
var held_at:=0
var lift:=0.
var lean:=0.
var shift:=Vector2.ZERO
var butt:=0.
var cloth:=0.
var mesh:ArrayMesh
var frame:=-1
var tex:Texture2D
var pole:Texture2D


func _init():
	tex=load("res://assets/characters/yanchi/forms.png")
	pole=load("res://assets/characters/yanchi/lance.png")


func _joint(v:Vector2)->Vector2:
	var fixed:=v-ROOT
	var torso:=BELT+(v-BELT).rotated(lean)+shift-ROOT
	var planted:=smoothstep(56.,87.,v.y)
	var rear:=1.-smoothstep(69.,83.,v.x)
	fixed.x+=lerpf(2.,-7.,rear)*(1.-lift)
	fixed.y-=rear*3.*sin(PI*lift)
	var pt:=torso.lerp(fixed,planted)
	# Two separate grips. The forward wrist rolls around the rear one,
	# so no frame can put either fist off the shaft.
	var hand:=smoothstep(80.,89.,v.x)*smoothstep(38.,43.,v.y)*(1.-smoothstep(53.,58.,v.y))
	var upper:=1.-smoothstep(45.,51.,v.y)
	var wrist:=grip+axis*8.*upper+v-LOWER+Vector2(0.,8.*upper)
	pt=pt.lerp(wrist,hand)
	pt.y+=cloth*(1.-smoothstep(47.,74.,v.x))*(1.-smoothstep(51.,61.,v.y))
	return pt


func _rebuild(t:int,skin):
	frame=t
	var r:=smoothstep(24.,71.,t)
	var seat:=smoothstep(71.,84.,t)
	var recovery:=smoothstep(84.,101.,t)
	lift=smoothstep(32.,76.,t)
	lean=.19*(1.-r)+.065*(seat-recovery)+.065*(smoothstep(102.,120.,t)-smoothstep(150.,182.,t))
	shift=Vector2(1.-r,6.*(1.-r)+2.*(seat-recovery)+.48*sin(t*.11))
	axis=Vector2.UP.rotated(.91*(1.-r)-.042*(seat-recovery))
	grip=LOWER-ROOT+Vector2(-3.*(1.-r),shift.y-3.1*(smoothstep(50.,69.,t)-seat))
	butt=lerpf(32.,grip.y/axis.y,seat)
	cloth=2.8*sin(.15*t)*(1.-.5*recovery)+3.*(smoothstep(76.,87.,t)-smoothstep(87.,112.,t))
	var vertices:=PackedVector2Array()
	var uvs:=PackedVector2Array()
	var indices:=PackedInt32Array()
	var cols:=X.size()
	for row in Y.size():
		for col in X.size():
			var v:=Vector2(X[col],Y[row])
			var i:=vertices.size()
			vertices.append(_joint(v))
			# The light pass reads the same atlas cell used for the shadow.
			if skin:uvs.append(Vector2(-8.*(1.+skin.seat),-8.)+(v-CROP.position)/CROP.size)
			else:uvs.append((PHOTO+v)/tex.get_size())
			if col==0 or row==0:continue
			indices.append_array(PackedInt32Array([i-cols-1,i-cols,i,i-cols-1,i,i-1]))
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_TEX_UV]=uvs
	arrays[Mesh.ARRAY_INDEX]=indices
	mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)


func paint(c,p,t:int,skin):
	var key:=t-t%2
	if key!=frame:_rebuild(key,skin)
	var feet:=Vector2(p.x,p.y+280)
	var side:=Vector2(p.face,1)
	c.draw_set_transform(feet,0,side)
	c.draw_mesh(mesh,tex)
	if not c.debug_suppress_weapons:
		c.draw_set_transform(feet+grip*side,axis.angle()*p.face,side)
		c.draw_texture_rect(pole,Rect2(-butt,-10,90,20),false)
		c.draw_set_transform(feet,0,side)
		for palm in [LOWER,UPPER]:
			c.draw_texture_rect_region(tex,Rect2(_joint(palm)-Vector2(2,2),Vector2(4,4)),Rect2(PHOTO+palm-Vector2(2,2),Vector2(4,4)))
	c.draw_set_transform(Vector2.ZERO)
