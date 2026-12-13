extends Node
## Net —— 局域网：UDP 广播发现 + probe/reply + TCP 端口探活测延迟
## 服务器列表风格对齐 Minecraft 1.8.9（直接连接 / 添加服务器 / 刷新 / 延迟）

const DEFAULT_PORT := 27015
const DISCOVER_PORT := 27016
const PROTO := 3
const GAME_VER := "2.3.0"

var servers: Array = []          # {name, ip, port, ping, players, max, motd, ver, last_seen}
var saved_servers: Array = []    # [{name, ip, port}]

var _udp: PacketPeerUDP
var _is_host := false
var _server: TCPServer
var _peers: Array = []
var _bcast: PacketPeerUDP
var _bsend := 0.0
var _listening := false

var host_name := "荒岛主机"
var host_players := 1
var host_max := 4

signal servers_updated
signal ping_result(key: String, ms: int)
signal connected_ok
signal connect_failed(reason: String)
signal peer_count_changed(n: int)

func _ready() -> void:
	_load_saved()
	set_process(true)

func _process(dt: float) -> void:
	_poll_udp()
	if _is_host:
		_bsend += dt
		if _bsend >= 1.0:
			_bsend = 0.0
			_host_reply()
		_poll_tcp()

# ---------------- 发现 ----------------
func start_discovery() -> void:
	if _udp == null:
		_udp = PacketPeerUDP.new()
		var err := _udp.bind(DISCOVER_PORT, "*")
		if err != OK:
			_udp = PacketPeerUDP.new()
			_udp.bind(0, "*")
		_udp.set_broadcast_enabled(true)
	servers.clear()
	_listening = true
	broadcast_probe()
	servers_updated.emit()

func stop_discovery() -> void:
	_listening = false
	if _udp:
		_udp.close()
		_udp = null

func broadcast_probe() -> void:
	if _udp == null:
		return
	var msg := JSON.stringify({"t": "probe", "proto": PROTO, "ver": GAME_VER}).to_utf8_buffer()
	_udp.set_dest_address("255.255.255.255", DISCOVER_PORT)
	_udp.put_packet(msg)
	_udp.set_dest_address("127.0.0.1", DISCOVER_PORT)
	_udp.put_packet(msg)

func _poll_udp() -> void:
	if _udp == null:
		return
	while _udp.get_available_packet_count() > 0:
		var pkt := _udp.get_packet()
		var ip := _udp.get_packet_ip()
		var j = JSON.parse_string(pkt.get_string_from_utf8())
		if typeof(j) != TYPE_DICTIONARY:
			continue
		var t := str(j.get("t", ""))
		if t == "probe" and _is_host:
			_send_reply_to(ip)
		elif t == "reply" and _listening:
			_upsert(str(j.get("name", "未命名")), ip, int(j.get("port", DEFAULT_PORT)),
				int(j.get("players", 0)), int(j.get("max", 4)),
				str(j.get("motd", "")), str(j.get("ver", "")))

func _send_reply_to(ip: String) -> void:
	if _udp == null:
		return
	var msg := JSON.stringify({
		"t": "reply", "name": host_name, "port": DEFAULT_PORT,
		"players": host_players, "max": host_max,
		"motd": "别往北岸飞。", "ver": GAME_VER, "proto": PROTO,
	}).to_utf8_buffer()
	_udp.set_dest_address(ip, DISCOVER_PORT)
	_udp.put_packet(msg)

func _upsert(nm: String, ip: String, port: int, players: int, mx: int, motd: String, ver: String) -> void:
	for s in servers:
		if str(s["ip"]) == ip and int(s["port"]) == port:
			s["name"] = nm; s["players"] = players; s["max"] = mx
			s["motd"] = motd; s["ver"] = ver
			s["last_seen"] = Time.get_ticks_msec()
			servers_updated.emit()
			return
	servers.append({"name": nm, "ip": ip, "port": port, "ping": -1,
		"players": players, "max": mx, "motd": motd, "ver": ver,
		"last_seen": Time.get_ticks_msec()})
	servers_updated.emit()

# ---------------- 开服 ----------------
func host(port: int = DEFAULT_PORT) -> bool:
	_server = TCPServer.new()
	if _server.listen(port, "*") != OK:
		return false
	_is_host = true
	if _udp == null:
		_udp = PacketPeerUDP.new()
		_udp.bind(DISCOVER_PORT, "*")
		_udp.set_broadcast_enabled(true)
	return true

func close_host() -> void:
	_is_host = false
	if _server:
		_server.stop()
		_server = null
	for p in _peers:
		p.disconnect_from_host()
	_peers.clear()

func _host_reply() -> void:
	if _udp == null:
		return
	_send_reply_to("255.255.255.255")

func _poll_tcp() -> void:
	if _server == null:
		return
	while _server.is_connection_available():
		var p := _server.take_connection()
		if p:
			_peers.append(p)
			peer_count_changed.emit(_peers.size())
	for p in _peers.duplicate():
		if p.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			_peers.erase(p)
			peer_count_changed.emit(_peers.size())

# ---------------- 延迟 ----------------
func ping_all() -> void:
	for s in servers:
		_ping_one(s)
	servers_updated.emit()

func _ping_one(s: Dictionary) -> void:
	var key := "%s:%d" % [str(s["ip"]), int(s["port"])]
	var t0 := Time.get_ticks_msec()
	var tcp := StreamPeerTCP.new()
	if tcp.connect_to_host(str(s["ip"]), int(s["port"])) != OK:
		s["ping"] = -1
		ping_result.emit(key, -1)
		return
	var deadline := t0 + 1200
	while Time.get_ticks_msec() < deadline:
		tcp.poll()
		var st := tcp.get_status()
		if st == StreamPeerTCP.STATUS_CONNECTED:
			s["ping"] = int(Time.get_ticks_msec() - t0)
			ping_result.emit(key, int(s["ping"]))
			tcp.disconnect_from_host()
			return
		if st == StreamPeerTCP.STATUS_ERROR:
			break
		OS.delay_msec(8)
	s["ping"] = -1
	ping_result.emit(key, -1)

func join(ip: String, port: int) -> void:
	var tcp := StreamPeerTCP.new()
	if tcp.connect_to_host(ip, port) != OK:
		connect_failed.emit("无法连接")
		return
	var deadline := Time.get_ticks_msec() + 2500
	while Time.get_ticks_msec() < deadline:
		tcp.poll()
		var st := tcp.get_status()
		if st == StreamPeerTCP.STATUS_CONNECTED:
			tcp.disconnect_from_host()
			connected_ok.emit()
			return
		if st == StreamPeerTCP.STATUS_ERROR:
			break
		OS.delay_msec(10)
	connect_failed.emit("连接超时")

# ---------------- 已保存服务器 ----------------
func add_saved(nm: String, ip: String, port: int) -> void:
	for s in saved_servers:
		if str(s["ip"]) == ip and int(s["port"]) == port:
			s["name"] = nm
			_save_saved()
			return
	saved_servers.append({"name": nm, "ip": ip, "port": port})
	_save_saved()

func remove_saved(ip: String, port: int) -> void:
	for s in saved_servers.duplicate():
		if str(s["ip"]) == ip and int(s["port"]) == port:
			saved_servers.erase(s)
	_save_saved()

func _save_saved() -> void:
	var f := FileAccess.open("user://servers.cfg", FileAccess.WRITE)
	if f == null:
		return
	for s in saved_servers:
		f.store_line("%s|%s|%d" % [str(s["name"]), str(s["ip"]), int(s["port"])])
	f.close()

func _load_saved() -> void:
	saved_servers.clear()
	if not FileAccess.file_exists("user://servers.cfg"):
		return
	var f := FileAccess.open("user://servers.cfg", FileAccess.READ)
	if f == null:
		return
	while not f.eof_reached():
		var l := f.get_line().strip_edges()
		if l == "":
			continue
		var p := l.split("|")
		if p.size() >= 3:
			saved_servers.append({"name": p[0], "ip": p[1], "port": int(p[2])})
	f.close()
