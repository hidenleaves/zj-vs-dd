extends RefCounted
## Minimal read-only HTTP status page for the room server.
## No actions, no authentication: it listens on 127.0.0.1 unless the operator opts in.

const MAX_REQUEST := 8192
const MAX_CLIENTS := 32
const TIMEOUT_MS := 3000

const Protocol = preload("res://scripts/net/protocol.gd")

var tcp := TCPServer.new()
var provider: Callable
var clients: Array = []
var started := false
var port := 0
var bind := "127.0.0.1"

func start(bind_address: String, listen_port: int, data: Callable) -> Error:
	bind = bind_address
	port = listen_port
	provider = data
	var err := tcp.listen(port, bind)
	started = err == OK
	return err

func stop() -> void:
	for c in clients:
		var peer: StreamPeerTCP = c.peer
		peer.disconnect_from_host()
	clients.clear()
	tcp.stop()
	started = false

func poll(now: int) -> void:
	if not started:
		return
	while tcp.is_connection_available() and clients.size() < MAX_CLIENTS:
		var conn := tcp.take_connection()
		if conn == null:
			break
		conn.set_no_delay(true)
		clients.append({peer = conn, buf = PackedByteArray(), at = now})
	var keep := []
	for c in clients:
		var peer: StreamPeerTCP = c.peer
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			peer.disconnect_from_host()
			continue
		var avail := peer.get_available_bytes()
		if avail > 0:
			var take := mini(avail, MAX_REQUEST - c.buf.size())
			if take > 0:
				var got: Array = peer.get_partial_data(take)
				if int(got[0]) == OK:
					c.buf.append_array(got[1])
		if c.buf.size() >= MAX_REQUEST or _has_line(c.buf):
			_respond(peer, c.buf)
			peer.disconnect_from_host()
			continue
		if now - int(c.at) > TIMEOUT_MS:
			peer.disconnect_from_host()
			continue
		keep.append(c)
	clients = keep

func _has_line(buf: PackedByteArray) -> bool:
	for b in buf:
		if b == 10:
			return true
	return false

func _respond(peer: StreamPeerTCP, buf: PackedByteArray) -> void:
	var text := buf.get_string_from_utf8()
	var line := text.split("\n", false, 1)[0].strip_edges()
	var parts := line.split(" ", false)
	var method := String(parts[0]) if parts.size() > 0 else ""
	var path := String(parts[1]) if parts.size() > 1 else "/"
	var q := path.find("?")
	if q >= 0:
		path = path.substr(0, q)
	if method != "GET" and method != "HEAD":
		_send(peer, method, 405, "Method Not Allowed", "text/plain; charset=utf-8", "只支持 GET。")
		return
	var data: Dictionary = {}
	if provider.is_valid():
		var got = provider.call()
		if got is Dictionary:
			data = got
	path = path.to_lower()
	match path:
		"/", "/index.html", "/status":
			_send(peer, method, 200, "OK", "text/html; charset=utf-8", _html(data))
		"/status.json", "/api/status":
			_send(peer, method, 200, "OK", "application/json; charset=utf-8", JSON.stringify(data))
		_:
			_send(peer, method, 404, "Not Found", "text/plain; charset=utf-8", "未知路径。可用：/ 与 /status.json")

func _send(peer: StreamPeerTCP, method: String, status: int, reason: String, ctype: String, body: String) -> void:
	var body_bytes := body.to_utf8_buffer()
	var head := "HTTP/1.1 %d %s\r\nContent-Type: %s\r\nContent-Length: %d\r\nConnection: close\r\nCache-Control: no-store\r\n\r\n" % [status, reason, ctype, body_bytes.size()]
	var payload := head.to_utf8_buffer()
	if method != "HEAD":
		payload.append_array(body_bytes)
	peer.put_data(payload)

static func esc(value) -> String:
	var s := String(value)
	s = s.replace("&", "&amp;")
	s = s.replace("<", "&lt;")
	s = s.replace(">", "&gt;")
	s = s.replace("\"", "&quot;")
	return s

func _html(data: Dictionary) -> String:
	var rooms: Array = data.get("rooms", [])
	var rows := PackedStringArray()
	var phase_names := {
		"waiting": "等待对手", "room": "选角中", "loading": "载入中",
		"play": "对战中", "over": "结算",
	}
	var names := ["玄铃", "ZJ", "拳术师", "鸣人", "砚秋"]
	for room: Dictionary in rooms:
		var players: Array = room.get("players", [])
		var cells := PackedStringArray()
		for p: Dictionary in players:
			var seat := int(p.get("seat", 0)) + 1
			if not bool(p.get("online", false)):
				cells.append("P%d 离线" % seat)
			else:
				var choice := int(p.get("choice", -1))
				var who: String = names[choice] if choice >= 0 and choice < names.size() else "未选"
				var rtt := int(p.get("rtt", -1))
				cells.append("P%d · %s · %s" % [seat, who, ("%d ms" % rtt) if rtt >= 0 else "--"])
		while cells.size() < 2:
			cells.append("空位")
		rows.append("<tr><td class=code>%s</td><td>%s</td><td>%d</td><td>%d</td><td>%s</td><td>%s</td><td>%s</td></tr>" % [
			esc(Protocol.code_text(int(room.get("code", 0)))),
			esc(phase_names.get(String(room.get("phase", "")), room.get("phase", ""))),
			int(room.get("round", 0)),
			int(room.get("frame", 0)),
			cells[0],
			cells[1],
			esc(room.get("result", "")),
		])
	if rows.is_empty():
		rows.append("<tr><td colspan=7 class=empty>当前没有房间</td></tr>")
	var uptime := int(data.get("uptime", 0))
	var uptime_text := "%d 分 %02d 秒" % [int(uptime / 60), uptime % 60] if uptime >= 60 else "%d 秒" % uptime
	return """<!doctype html><html lang="zh-CN"><head><meta charset="utf-8">
<meta http-equiv="refresh" content="3">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>房间服务器 · %s</title>
<style>
:root{color-scheme:dark}
body{margin:0;background:#0b1020;color:#e8eef8;font:14px/1.5 "Microsoft YaHei UI","Segoe UI",sans-serif}
main{max-width:980px;margin:0 auto;padding:28px 20px 48px}
h1{font-size:22px;margin:0 0 4px;letter-spacing:.06em}
.sub{color:#8fa2bb;font-size:12px;margin-bottom:22px}
.cards{display:flex;gap:12px;flex-wrap:wrap;margin-bottom:18px}
.card{flex:1 1 150px;background:#111a30;border:1px solid #29395c;border-radius:8px;padding:12px 14px}
.card .k{color:#8fa2bb;font-size:11px;letter-spacing:.12em}
.card .v{font-size:26px;color:#ffd58f;margin-top:2px}
.info{color:#9fb1c9;font-size:12px;margin:0 0 16px}
table{width:100%%;border-collapse:collapse;background:#0f1729;border:1px solid #29395c;border-radius:8px;overflow:hidden}
th,td{padding:8px 9px;text-align:left;border-bottom:1px solid #1e2a44;font-size:12px;white-space:nowrap}
th{background:#16213a;color:#a9bcd6;font-weight:600}
td.code{font-family:Consolas,monospace;color:#ffd58f;font-size:13px}
tr:last-child td{border-bottom:0}
td.empty{text-align:center;color:#6f819c;padding:18px}
footer{margin-top:18px;color:#61748f;font-size:11px}
</style></head><body><main>
<h1>ZJ / VS / DD · 房间服务器</h1>
<div class="sub">%s · 只读状态页，每 3 秒刷新</div>
<div class="cards">
<div class="card"><div class="k">在线玩家</div><div class="v">%d</div></div>
<div class="card"><div class="k">房间总数</div><div class="v">%d</div></div>
<div class="card"><div class="k">等待中</div><div class="v">%d</div></div>
<div class="card"><div class="k">运行时长</div><div class="v" style="font-size:20px">%s</div></div>
</div>
<p class="info">Godot %s · %s · 服务端 %.1f ms/帧 · 引擎内存 %.1f MB · <a href="/status.json" style="color:#8fb8ff">status.json</a></p>
<table><thead><tr><th>房间号</th><th>状态</th><th>回合</th><th>帧</th><th>P1</th><th>P2</th><th>结果</th></tr></thead>
<tbody>%s</tbody></table>
<footer>默认只监听 127.0.0.1。需要局域网查看时用 --panel-bind 0.0.0.0 启动，并自行限制网络访问。</footer>
</main></body></html>""" % [
		esc(data.get("name", "zj vs dd")),
		esc(data.get("name", "zj vs dd")),
		int(data.get("online", 0)),
		int(data.get("room_count", 0)),
		int(data.get("open_rooms", 0)),
		uptime_text,
		esc(data.get("version", "")),
		esc(data.get("os", "")),
		float(data.get("process_ms", 0.0)),
		float(data.get("memory_mb", 0.0)),
		"\n".join(rows),
	]
