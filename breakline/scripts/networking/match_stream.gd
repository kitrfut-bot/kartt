extends Node

# The spawner uses this synchronizer's visibility for both spawn and updates.
var packed := PackedByteArray()
var sync := MultiplayerSynchronizer.new()
var audience: Array = []

func _init() -> void:
	var config := SceneReplicationConfig.new()
	config.add_property(^".:packed")
	config.property_set_replication_mode(^".:packed", SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	sync.replication_config = config
	sync.public_visibility = false
	sync.replication_interval = 0.05
	sync.name = "State"
	add_child(sync)

func publish(peers: Array, state: Dictionary) -> void:
	packed = var_to_bytes(state).compress(FileAccess.COMPRESSION_DEFLATE)
	if peers == audience:
		return
	for peer in audience:
		if not peers.has(peer) and multiplayer.get_peers().has(peer):
			sync.set_visibility_for(peer, false)
	for peer in peers:
		if not audience.has(peer):
			sync.set_visibility_for(peer, true)
	audience = peers.duplicate()

func read_state() -> Dictionary:
	if packed.is_empty():
		return {}
	var value = bytes_to_var(packed.decompress_dynamic(65536, FileAccess.COMPRESSION_DEFLATE))
	return value if value is Dictionary else {}
