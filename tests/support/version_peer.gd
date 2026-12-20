extends SceneTree
## Local version compatibility test only. Start against a different version.
## The host and client use the same RPCs as a normal session.
const Wire=preload("res://scripts/net/protocol.gd")
func _initialize():call_deferred("run")
func run():
	var args:=OS.get_cmdline_user_args()
	if not "--loopback-test" in args or args.size()<3:
		quit(2)
		return
	var role:=args[0]
	var port:=int(args[1])
	var dedicated:=role in ["enet","ws"]
	var room=root.get_node("NetRoom")
	room.block_auto=true
	root.get_node("VersionClient").checked=true
	var net=room if dedicated else root.get_node("NetDuel")
	if dedicated:
		room.connect_server("ws://127.0.0.1" if role=="ws" else "127.0.0.1",port)
	else:
		net.open(role=="host","127.0.0.1",port)
	print("VERSION_CHECK ",role," ",Wire.VERSION if dedicated else net.VERSION)
	var end:=Time.get_ticks_msec()+12500
	while net.phase!=net.OFF and Time.get_ticks_msec()<end:
		if net.phase>(net.CONNECTING if dedicated else net.WAITING):
			printerr("FAIL mixed versions admitted")
			quit(1)
			return
		await process_frame
	var reason:String=net.note
	var ok:bool=net.phase==net.OFF and "版本" in reason
	# An unchanged old guest can only report that the host closed ENet.
	if not dedicated and role=="guest" and net.VERSION==28:
		ok=net.phase==net.OFF and ("断开" in reason or "离线" in reason or "版本" in reason)
	print("VERSION_REJECT ",role," ",reason," pass=",ok)
	quit(0 if ok else 1)
