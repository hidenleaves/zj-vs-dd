extends Node2D
## Cached extension beyond the visible play area for a high launch, wall cast or
## shake. Side paintings are mirror continuations, darkened beyond the boundary.
const ART:="res://assets/arena/duel/"
const JADE=preload(ART+"post_jade.png")
const POSTS=[null,preload(ART+"post_tea.png"),JADE,JADE,preload(ART+"post_stone.png"),preload(ART+"post_rail.png")]
const TINT:=[Color.WHITE,Color("ffdcca"),Color("bca9e0"),Color("84beda"),Color("b2b6df"),Color("e0d6ff")]
var map:=0

func _draw():
	for k in 2:
		draw_set_transform(Vector2(preload("res://scripts/combat/stage_platforms.gd").width_for(map)*k,0),0,Vector2(1-k*2,1))
		for x in range(0,352,4):
			var dim:=.68*smoothstep(-3.,79.,x)+.19*smoothstep(57.,160.,x)
			draw_rect(Rect2(-4-x,-265,4,745),Color("12112a",dim))
		if map==0:continue
		# At the jump apex the camera can reveal up to two bays. Frame the
		# reflected landmarks with a near post and a recessed second bay.
		var post:Texture2D=POSTS[map]
		var base:=-post.get_width()-3
		for y in [83,165,233,277]:
			draw_rect(Rect2(-257,y,209,7),Color("19182ccb"))
			draw_rect(Rect2(-257,y,209,1),Color("be91ae6f"))
		draw_texture(post,Vector2(base-99,-44),TINT[map]*Color("9086af"))
		draw_texture(post,Vector2(base,-44),TINT[map])
	draw_set_transform(Vector2.ZERO)
