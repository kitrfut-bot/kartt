extends RefCounted

const Catalog := preload("res://scripts/weapons/catalog.gd")
const VERSION := 1
const STARTING_COINS := 2500
const SAVE_ERROR := "Could not save account changes. Try again later."
const MAX_CONTACTS := 64
const MAX_CACHED_PROFILES := 1024

var _directory: String
var _journal: String
var _available := false
var _cache := {}
var _pending := {}


func _init(directory: String) -> void:
	_directory = directory
	_journal = directory.path_join("pending.json")
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		return
	if FileAccess.file_exists(_journal):
		_pending = _read(_journal)
		if _pending.is_empty():
			push_error("Unreadable profile transaction. Refusing to overwrite it.")
			return
		_cache.merge(_pending)
		_flush()
	_available = true


func _path(id: String) -> String:
	return _directory.path_join(id + ".json")


func _write(path: String, records: Dictionary) -> bool:
	var staged := path + ".tmp"
	var file := FileAccess.open(staged, FileAccess.WRITE)
	if not file:
		return false
	var ok := file.store_string(JSON.stringify({"version": VERSION, "records": records}))
	file.close()
	return ok and DirAccess.rename_absolute(staged, path) == OK


func _read(path: String, account_id: String = "") -> Dictionary:
	var paths := [path] if account_id.is_empty() else [path, path + ".bak"]
	for candidate in paths:
		var json := JSON.new()
		var file := FileAccess.open(candidate, FileAccess.READ)
		if not file or json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
			continue
		if json.data.has("version") and json.data.version != VERSION:
			return {} # Never overwrite an incompatible save with an older backup.
		var records = json.data.get("records")
		if not json.data.has("version") or not records is Dictionary or records.is_empty():
			continue
		if not account_id.is_empty() and not records.has(account_id):
			continue
		var valid := true
		for id in records:
			if not id is String or not _valid_id(id) or not _valid_record(id, records[id]):
				valid = false
				break
			records[id].coins = int(records[id].coins)
		if valid:
			if candidate != path:
				push_warning("Recovered account from backup: " + account_id)
			return records
	return {}


func _valid_record(id: String, entry: Variant) -> bool:
	if not entry is Dictionary or not entry.get("name") is String or not _valid_name(entry.name):
		return false
	if not entry.get("hash") is String or entry.hash.length() != 64 or entry.hash.left(8).to_upper() != id:
		return false
	if not entry.get("coins") is float or entry.coins < 0 or not is_finite(entry.coins) or int(entry.coins) != entry.coins:
		return false
	if not entry.get("owned") is Array or not entry.owned.has("ump") or not entry.owned.has(entry.get("equipped")):
		return false
	for weapon in entry.owned:
		if not weapon is String or not Catalog.get_weapon(weapon):
			return false
	for field in ["friends", "requests"]:
		if not entry.get(field) is Array or entry[field].size() > MAX_CONTACTS:
			return false
		for ref in entry[field]:
			if not ref is String or not _valid_id(ref):
				return false
	return true


# A single rename commits both sides of a friendship or all awards for a match.
# Replay the journal after a crash; only changed accounts need to be written.
func _commit(records: Dictionary) -> bool:
	if not _available or not _flush() or not _write(_journal, records):
		return false
	_pending = records
	for id in records:
		_remember(id, records[id])
	if not _flush():
		push_warning("Profile transaction staged. Will retry before the next write.")
	return true


func _flush() -> bool:
	if _pending.is_empty():
		return true
	for id in _pending:
		var path := _path(id)
		if FileAccess.file_exists(path) and DirAccess.rename_absolute(path, path + ".bak") != OK:
			return false
		if not _write(path, {id: _pending[id]}):
			return false
	if DirAccess.remove_absolute(_journal) != OK:
		return false
	_pending = {}
	return true


func _valid_id(id: String) -> bool:
	return id.length() == 8 and id.is_valid_hex_number(false) and not id.begins_with("-") and not id.begins_with("+")


func _remember(id: String, record: Dictionary) -> void:
	if _cache.size() >= MAX_CACHED_PROFILES:
		var oldest := _cache.keys()
		for i in 256:
			_cache.erase(oldest[i])
	_cache[id] = record


func account(id: String) -> Dictionary:
	if not _available or not _valid_id(id):
		return {}
	if _pending.has(id):
		return _pending[id]
	if not _cache.has(id):
		var records := _read(_path(id), id)
		if not records.has(id):
			return {}
		_remember(id, records[id])
	return _cache[id]


func _valid_name(value: String) -> bool:
	if value.is_empty() or value.length() > 20:
		return false
	for index in value.length():
		var code := value.unicode_at(index)
		if code < 32 or code in [91, 93, 127] or (code >= 0x202A and code <= 0x202E):
			return false
	return true


func authenticate(token: String, display_name: String) -> Dictionary:
	if not _available:
		return {"error": SAVE_ERROR}
	var recovering := not token.is_empty()
	if token.length() == 64:
		var digest := token.sha256_text()
		var id := digest.left(8).to_upper()
		var record := account(id)
		if record.get("hash") == digest:
			return {"id": id, "token": token}
		# Preserve the client's only credential when an existing save cannot be read.
		if record.is_empty() and _exists(id):
			return {"error": "Could not load this account. Please retry later."}
	display_name = display_name.strip_edges()
	if display_name.is_empty():
		display_name = "Rookie"
	if not _valid_name(display_name):
		return {"error": "Use a name of 1–20 characters without brackets."}
	var id := ""
	var digest := ""
	var crypto := Crypto.new()
	while id.is_empty() or _exists(id):
		token = crypto.generate_random_bytes(32).hex_encode()
		if token.length() != 64:
			return {"error": SAVE_ERROR}
		digest = token.sha256_text()
		id = digest.left(8).to_upper()
	var record := {
		"hash": digest, "name": display_name, "coins": STARTING_COINS, "owned": ["ump"],
		"equipped": "ump", "requests": [], "friends": [],
	}
	if not _commit({id: record}):
		return {"error": SAVE_ERROR}
	return {"id": id, "token": token, "recovered": recovering}


func _exists(id: String) -> bool:
	return _pending.has(id) or FileAccess.file_exists(_path(id)) or FileAccess.file_exists(_path(id) + ".bak")


func public_profile(id: String, peers: Dictionary) -> Dictionary:
	var record := account(id)
	var friends := []
	var requests := []
	for target in record.friends:
		var other := account(target)
		if not other.is_empty():
			friends.append({"id": target, "name": other.name, "online": peers.has(target)})
	for target in record.requests:
		var other := account(target)
		if not other.is_empty():
			requests.append({"id": target, "name": other.name})
	return {
		"id": id, "name": record.name, "coins": record.coins, "owned": record.owned.duplicate(),
		"equipped": record.equipped, "friends": friends, "requests": requests,
	}


func rename(id: String, display_name: String) -> String:
	display_name = display_name.strip_edges()
	if not _valid_name(display_name):
		return "Use a name of 1–20 characters without brackets."
	var record := account(id).duplicate(true)
	if record.name == display_name:
		return ""
	record.name = display_name
	return "" if _commit({id: record}) else SAVE_ERROR


func shop(id: String, weapon: String, buy: bool) -> String:
	var item := Catalog.get_weapon(weapon)
	if not item:
		return "Unknown weapon."
	var record := account(id).duplicate(true)
	if buy:
		if weapon in record.owned:
			return "Already unlocked."
		if record.coins < item.price:
			return "Not enough coins."
		record.coins -= item.price
		record.owned.append(weapon)
	else:
		if not weapon in record.owned:
			return "Unlock this weapon first."
		if record.equipped == weapon:
			return ""
		record.equipped = weapon
	return "" if _commit({id: record}) else SAVE_ERROR


func contact(id: String, target: String, add: bool) -> String:
	if id == target or account(target).is_empty():
		return "Enter another player's ID."
	var me := account(id).duplicate(true)
	var other := account(target).duplicate(true)
	if not add:
		if not target in me.friends and not target in me.requests and not id in other.requests:
			return "No friend or pending request."
		me.friends.erase(target)
		other.friends.erase(id)
		me.requests.erase(target)
		other.requests.erase(id)
	elif target in me.friends or id in other.requests:
		return "Already friends or request pending."
	elif me.friends.size() >= MAX_CONTACTS or other.friends.size() >= MAX_CONTACTS:
		return "Friend list is full."
	elif target in me.requests:
		me.requests.erase(target)
		me.friends.append(target)
		other.friends.append(id)
	elif other.requests.size() >= MAX_CONTACTS:
		return "Their request list is full."
	else:
		other.requests.append(id)
		return "" if _commit({target: other}) else SAVE_ERROR
	return "" if _commit({id: me, target: other}) else SAVE_ERROR


func award(players: Dictionary, winner: int) -> bool:
	var records := {}
	for id in players:
		var record := account(id).duplicate(true)
		var reward := 150 if winner == -1 else (300 if players[id].team == winner else 100)
		record.coins += reward
		records[id] = record
	return _commit(records)
