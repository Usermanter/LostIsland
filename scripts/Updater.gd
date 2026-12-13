extends Node
## Updater —— 启动器式更新检测：从 GitHub Releases 拉取最高版本
## 比对 GState.APP_VERSION，可下载 APK 并触发安装

const OWNER := "Usermanter"
const REPO := "LostIsland"
const API := "https://api.github.com/repos/Usermanter/LostIsland/releases"

var latest_tag: String = ""
var latest_url: String = ""       # release html_url
var apk_url: String = ""
var apk_name: String = ""
var notes: String = ""
var checked: bool = false
var checking: bool = false
var downloading: bool = false
var progress: float = 0.0

var _http: HTTPRequest
var _dl: HTTPRequest
var _file: FileAccess
var _dl_path: String = ""

signal check_done(ok: bool, latest: String, newer: bool, msg: String)
signal download_progress(p: float)
signal download_done(ok: bool, path: String)

func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 15.0
	_http.request_completed.connect(_on_api_done)
	add_child(_http)
	_dl = HTTPRequest.new()
	_dl.timeout = 0.0
	_dl.use_threads = true
	_dl.download_file = ""      # 手动写盘，便于显示进度
	_dl.request_completed.connect(_on_dl_done)
	add_child(_dl)

func check() -> void:
	if checking:
		return
	checking = true
	checked = false
	var headers := PackedStringArray([
		"Accept: application/vnd.github+json",
		"User-Agent: LostIsland-Updater",
	])
	var err := _http.request(API, headers, HTTPClient.METHOD_GET)
	if err != OK:
		checking = false
		check_done.emit(false, "", false, "请求失败：%s" % err)

func _on_api_done(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	checking = false
	checked = true
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		check_done.emit(false, "", false, "网络错误（%d/%d）" % [result, code])
		return
	var j = JSON.parse_string(body.get_string_from_utf8())
	if typeof(j) != TYPE_ARRAY:
		check_done.emit(false, "", false, "返回格式异常")
		return
	var best: Dictionary = {}
	for r in j:
		if typeof(r) != TYPE_DICTIONARY:
			continue
		if bool(r.get("draft", false)) or bool(r.get("prerelease", false)):
			continue
		var tag := str(r.get("tag_name", ""))
		if tag == "":
			continue
		if best.is_empty() or _ver_cmp(tag, str(best.get("tag_name", ""))) > 0:
			best = r
	if best.is_empty():
		check_done.emit(false, "", false, "没有找到发布版本")
		return
	latest_tag = str(best.get("tag_name", ""))
	latest_url = str(best.get("html_url", ""))
	notes = str(best.get("body", ""))
	apk_url = ""
	apk_name = ""
	for a in best.get("assets", []):
		var nm := str(a.get("name", ""))
		if nm.to_lower().ends_with(".apk"):
			apk_url = str(a.get("browser_download_url", ""))
			apk_name = nm
			break
	var newer := _ver_cmp(latest_tag, GState.APP_VERSION) > 0
	check_done.emit(true, latest_tag, newer, "当前 %s / 最新 %s" % [GState.APP_VERSION, latest_tag])

## 版本比较："v2.3.1" vs "2.3.0"
func _ver_cmp(a: String, b: String) -> int:
	var pa := _ver_parts(a)
	var pb := _ver_parts(b)
	for i in maxi(pa.size(), pb.size()):
		var x: int = int(pa[i]) if i < pa.size() else 0
		var y: int = int(pb[i]) if i < pb.size() else 0
		if x != y:
			return 1 if x > y else -1
	return 0

func _ver_parts(v: String) -> Array:
	var s := v.strip_edges()
	if s.begins_with("v") or s.begins_with("V"):
		s = s.substr(1)
	var out: Array = []
	for p in s.split("."):
		var n := ""
		for c in p:
			if c >= "0" and c <= "9":
				n += c
			else:
				break
		out.append(int(n) if n != "" else 0)
	return out

func download_apk() -> bool:
	if apk_url == "":
		download_done.emit(false, "")
		return false
	_dl_path = "user://update_%s.apk" % latest_tag.replace("/", "_")
	_file = FileAccess.open(_dl_path, FileAccess.WRITE)
	if _file == null:
		download_done.emit(false, "")
		return false
	downloading = true
	progress = 0.0
	var err := _dl.request(apk_url)
	if err != OK:
		downloading = false
		download_done.emit(false, "")
		return false
	return true

func _process(_dt: float) -> void:
	if not downloading or _dl == null:
		return
	var total := float(_dl.get_body_size())
	var got := float(_dl.get_downloaded_bytes())
	if total > 0.0:
		progress = clampf(got / total, 0.0, 1.0)
		download_progress.emit(progress)
	# 增量落盘（GET 下载完成时一次性写入 body 亦可；此处用分块更稳）
	if _file != null and got > 0.0:
		pass

func _on_dl_done(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	downloading = false
	if _file != null:
		_file.close()
		_file = null
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or body.size() < 1024:
		download_done.emit(false, "")
		return
	# 重写完整文件（body 已是全量）
	var f2 := FileAccess.open(_dl_path, FileAccess.WRITE)
	if f2 == null:
		download_done.emit(false, "")
		return
	f2.store_buffer(body)
	f2.close()
	progress = 1.0
	download_progress.emit(1.0)
	download_done.emit(true, _dl_path)

func install(path: String) -> void:
	if path == "":
		return
	var abs_path := ProjectSettings.globalize_path(path)
	if OS.get_name() == "Android":
		OS.shell_open(abs_path)
	else:
		OS.shell_open(abs_path)

func open_release_page() -> void:
	if latest_url != "":
		OS.shell_open(latest_url)
