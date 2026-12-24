extends Node

const Kit = preload("res://scripts/menu_kit.gd")
const Saves = preload("res://scripts/platform_services.gd")
const URL := "https://starrun-saves.killjoy00.workers.dev/v1/backup"
const LINK := "user://backup-link.save"
const JOURNAL := "user://restore.save"
const TEMP := "user://cloud.encrypted"
const LOCAL_ONLY := ["remove_ads", "game_center_synced"]
var host
var link := {}
var pending := {}
var operation := ""
var key := ""
var message := ""
var panel: Control
var http := HTTPRequest.new()
var last_uploaded := ""

func setup(owner_node) -> void:
	host = owner_node
	link = host.services.read_save(LINK)
	http.timeout = 18
	http.max_redirects = 0
	http.body_size_limit = 1250000
	add_child(http)
	http.request_completed.connect(_response)

static func snapshot(profile: Dictionary, flight: Dictionary) -> Dictionary:
	var safe := profile.duplicate(true)
	for field in LOCAL_ONLY:
		safe.erase(field)
	return {"version":1, "profile":safe, "flight":flight}

static func _signature(code: String, bytes: PackedByteArray) -> String:
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, ("mac:"+code).sha256_buffer(), bytes).hex_encode()

static func encode(code: String, data: Dictionary) -> String:
	var file := FileAccess.open_encrypted(TEMP, FileAccess.WRITE, ("enc:"+code).sha256_buffer())
	if not file:
		return ""
	file.store_var(data, false)
	file.close()
	var bytes := FileAccess.get_file_as_bytes(TEMP)
	DirAccess.remove_absolute(TEMP)
	if bytes.is_empty() or bytes.size() > 899900:
		return ""
	return _signature(code, bytes) + ":" + Marshalls.raw_to_base64(bytes)

static func decode(code: String, value: String) -> Dictionary:
	if value.length() < 128 or value.length() > 1200000 or value[64] != ":":
		return {}
	var bytes := Marshalls.base64_to_raw(value.substr(65))
	if not Crypto.new().constant_time_compare(_signature(code, bytes).to_ascii_buffer(), value.left(64).to_ascii_buffer()):
		return {}
	var file := FileAccess.open(TEMP, FileAccess.WRITE)
	if not file:
		return {}
	file.store_buffer(bytes)
	file.close()
	file = FileAccess.open_encrypted(TEMP, FileAccess.READ, ("enc:"+code).sha256_buffer())
	var result: Variant = file.get_var(false) if file else null
	if file:
		file.close()
	DirAccess.remove_absolute(TEMP)
	if not result is Dictionary or result.get("version") != 1 or not result.get("flight") is Dictionary:
		return {}
	if not result.get("profile") is Dictionary or not result.profile.get("cores") is int or not result.profile.get("runs") is int:
		return {}
	return result

func _current() -> Dictionary:
	return snapshot(host.profile, host.services.read_save(Saves.RUN))

func auto_backup() -> void:
	if not link.get("auto",false) or operation != "" or not pending.is_empty():
		return
	var data := _current()
	if last_uploaded != str(hash(data)):
		_send("save", link.code, data)

func _send(action: String, code: String, data: Dictionary = {}) -> void:
	if operation != "":
		return
	key = code.strip_edges().to_lower().replace(" ", "").replace("-", "")
	if key.length() != 40 or not key.is_valid_hex_number() or key.begins_with("+"):
		_status("Enter your 40-character recovery code.")
		return
	var headers := PackedStringArray(["Authorization: Bearer " + ("auth:"+key).sha256_text()])
	var method := HTTPClient.METHOD_GET
	var body := ""
	if action == "save":
		method = HTTPClient.METHOD_PUT
		body = encode(key, data)
		if body.is_empty() or decode(key,body).is_empty():
			_status("Could not prepare backup. Your local save is unchanged.")
			return
		last_uploaded = str(hash(data))
	elif action == "delete":
		method = HTTPClient.METHOD_DELETE
	headers.append("X-Save-Revision: " + str(link.get("revision","new")))
	operation = action
	if http.request(URL,headers,method,body) != OK:
		operation = ""
		last_uploaded = ""
		_status("Connection failed. Try again later.")
	else:
		_status("Contacting backup service…")

func _remember(data: Dictionary) -> bool:
	link = data
	return host.services.write_atomic(LINK, link)

func _response(result: int, status: int, _headers: PackedStringArray, bytes: PackedByteArray) -> void:
	var action := operation
	operation = ""
	if result != HTTPRequest.RESULT_SUCCESS or status != 200:
		last_uploaded = ""
		if status == 409:
			if not link.is_empty():
				link.auto = false
				_remember(link)
			_status("Backup changed on another device. Automatic saves paused. Preview it before restoring, or unlink to keep this device separate.")
		elif status == 404:
			_status("No backup found for this code.")
		else:
			_status("Cloud unavailable. Your local save is safe. Retry later.")
		return
	if action == "delete":
		_remember({})
		_status("Backup deleted. Local progress retained.")
		return
	var payload: Variant = JSON.parse_string(bytes.get_string_from_utf8())
	if not payload is Dictionary or not payload.get("revision") is String:
		_status("Invalid server response.")
		return
	if action == "save":
		var ok := _remember({"code":key,"revision":payload.revision,"auto":true})
		_status("Backup saved. Keep your code somewhere private." if ok else "Backup sent. Record your code now. This device could not save the link.")
		return
	pending = decode(key,str(payload.get("blob","")))
	if pending.is_empty():
		_status("Backup unreadable or from a different version. Nothing restored.")
		return
	pending.link = {"code":key,"revision":payload.revision,"auto":true}
	_status("Cloud: %s runs, %s Cores. Here: %s runs, %s Cores. Replace local progress and saved flight? This cannot be undone." % [pending.profile.runs,pending.profile.cores,host.profile.runs,host.profile.cores])

# Replay an interrupted, explicitly confirmed replacement before loading either file.
static func finish_restore(saves) -> bool:
	var data: Dictionary = saves.read_save(JOURNAL)
	if data.is_empty():
		return true
	if not saves.write_atomic(Saves.PROFILE,data.profile) or not saves.write_atomic(Saves.RUN,data.flight) or not saves.write_atomic(LINK,data.link):
		return false
	for suffix in [".bak",".tmp",""]:
		if FileAccess.file_exists(JOURNAL+suffix) and DirAccess.remove_absolute(JOURNAL+suffix) != OK:
			return false
	return true

func _restore() -> void:
	if host.mode != "settings" or host.sheet_base != "menu" or pending.is_empty():
		return
	for field in LOCAL_ONLY:
		pending.profile.erase(field)
		if host.profile.has(field):
			pending.profile[field] = host.profile[field]
	if not host.services.write_atomic(JOURNAL,pending):
		_status("Cannot start restore. Free some device storage and retry.")
		return
	host.get_tree().call_deferred("reload_current_scene")

func _status(line: String) -> void:
	message = line
	if is_instance_valid(panel) and panel.is_inside_tree() and not panel.is_queued_for_deletion() and host.mode == "settings":
		show_panel()

func _back() -> void:
	panel = null
	pending = {}
	message = ""
	host._show_settings()

func _unlink() -> void:
	if _remember({}):
		_status("Unlinked. You need the saved code to access the backup again.")
	else:
		_status("Could not save settings. Retry after freeing device storage.")

func show_panel(reveal := false, deleting := false) -> void:
	if host.sheet_base != "menu" or host.mode != "settings":
		return
	host._render_base("menu")
	host.mode = "settings"
	var box: VBoxContainer = host._sheet("Cloud save","Settings",_back,false)
	panel = box
	Kit.label(box,"Encrypted progress and flights are backed up on return to the menu. Purchases stay with your store. Anyone with your code can restore or delete your backup. Lost codes cannot be recovered.",15,Kit.MUTED,true)
	if message != "":
		Kit.label(box,message,16,Kit.CYAN,true)
	if operation != "":
		pass
	elif not pending.is_empty():
		host._ui_button(box,"Replace local save",_restore)
	elif deleting:
		host._ui_button(box,"Permanently delete backup",_send.bind("delete",link.code))
	else:
		var input := LineEdit.new()
		input.placeholder_text = "Recovery code"
		input.max_length = 60
		input.custom_minimum_size.y = 48
		box.add_child(input)
		if link.is_empty():
			host._ui_button(box,"Enable and back up",func(): _send("save",Crypto.new().generate_random_bytes(20).hex_encode(),_current()))
		else:
			if reveal:
				input.text = link.code
				Kit.label(box,link.code.left(20)+"\n"+link.code.substr(20),16,Kit.CYAN,true)
			else:
				host._ui_button(box,"Show recovery code",show_panel.bind(true))
			if link.auto:
				host._ui_button(box,"Back up now",func(): _send("save",link.code,_current()))
			host._ui_button(box,"Unlink this device",_unlink,"ghost")
			host._ui_button(box,"Delete cloud backup…",show_panel.bind(false,true),"ghost")
		host._ui_button(box,"Preview restore",func(): _send("read",input.text if not input.text.is_empty() else link.get("code","")))
	host._ui_button(box,"Back",_back,"primary")
