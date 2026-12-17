extends RefCounted
## JSON commands and events; only the server publishes compressed simulation states.

const PATH := "/breakline"
const PROTOCOL := "breakline-2"
const PORT := 24771
const GRACE_MS := 30000
const LEAVE := 4000

static func socket() -> WebSocketPeer:
	var peer := WebSocketPeer.new()
	peer.supported_protocols = PackedStringArray([PROTOCOL])
	peer.heartbeat_interval = 5.0
	return peer

static func pack(state: Dictionary) -> PackedByteArray:
	return var_to_bytes(state).compress(FileAccess.COMPRESSION_DEFLATE)

static func unpack(packet: PackedByteArray) -> Dictionary:
	var data = bytes_to_var(packet.decompress_dynamic(65536, FileAccess.COMPRESSION_DEFLATE))
	return data if data is Dictionary else {}
