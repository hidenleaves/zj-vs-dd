extends SceneTree
## Render the same layered 640 x 360 venue used in the fight. No HUD or actors.
const Scenery=preload("res://scripts/presentation/adventure_backdrop.gd")
const Details=preload("res://scripts/presentation/venues.gd")
const Surfaces=preload("res://scripts/combat/stage_platforms.gd")
const FILES=["rooftop","liuhunjie_640x360","zoulang_640x360","louding_640x360","pubu_640x360","shuangji_640x360"]
const DEST="res://assets/ui/map_thumbs/duel"

func _initialize():call_deferred("run")

func run():
	root.get_node("NetRoom").block_auto=true
	root.get_node("VersionClient").checked=true
	if DirAccess.make_dir_recursive_absolute(DEST)!=OK:quit(2);return
	var area:=SubViewport.new()
	area.size=Vector2i(640,360)
	area.canvas_item_default_texture_filter=Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	area.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(area)
	for i in 6:
		var holder:=Node2D.new()
		area.add_child(holder)
		var bg=Scenery.new()
		bg.configure_versus(i)
		bg.z_index=-1
		holder.add_child(bg)
		if i==5:
			holder.scale=Vector2.ONE*2./3.
			holder.position.y=60
			bg.follow_vertical(60,2./3.)
		var stage:=Details.new()
		stage.setup(i,Surfaces.for_map(i))
		holder.add_child(stage)
		stage.frame=143
		stage.t=143./60.
		if stage.water:stage.water.flow.set_shader_parameter("seconds",stage.t)
		for j in 3:await process_frame
		await RenderingServer.frame_post_draw
		var img:=area.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		if img.save_png(DEST+"/"+FILES[i]+".png")!=OK:quit(1);return
		print("VENUE ",FILES[i]," ",img.get_size())
		holder.queue_free()
		await process_frame
	quit()
