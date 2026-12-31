extends Node

signal network_status(text: String)
signal remote_player_moved(peer_id: int, position: Vector3, yaw: float)
signal remote_player_connected(peer_id: int)
signal remote_player_disconnected(peer_id: int)
signal remote_music_changed(playing: bool)

const PORT := 7777

var peer: ENetMultiplayerPeer
var local_position := Vector3.ZERO
var local_yaw := 0.0
var broadcast_timer := 0.0

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(func(): network_status.emit("Conectado ao host"))
	multiplayer.connection_failed.connect(func(): network_status.emit("Falha ao conectar"))

func host_game() -> bool:
	peer = ENetMultiplayerPeer.new()
	if peer.create_server(PORT) != OK:
		network_status.emit("Não foi possível abrir o host")
		return false
	multiplayer.multiplayer_peer = peer
	network_status.emit("Host LAN ativo — porta %d" % PORT)
	return true

func join_game(address: String) -> bool:
	address = address.strip_edges()
	if address.is_empty():
		address = "127.0.0.1"
	peer = ENetMultiplayerPeer.new()
	if peer.create_client(address, PORT) != OK:
		network_status.emit("Endereço inválido")
		return false
	multiplayer.multiplayer_peer = peer
	network_status.emit("Conectando a %s:%d" % [address, PORT])
	return true

func close_game() -> void:
	if is_instance_valid(peer):
		peer.close()
	multiplayer.multiplayer_peer = null
	network_status.emit("LAN encerrada")

func broadcast_music(playing: bool) -> void:
	_set_music.rpc(playing)

@rpc("any_peer", "call_remote", "reliable")
func _set_music(playing: bool) -> void:
	remote_music_changed.emit(playing)

func set_local_state(position: Vector3, yaw: float) -> void:
	local_position = position
	local_yaw = yaw

func _process(delta: float) -> void:
	if multiplayer.multiplayer_peer == null:
		return
	broadcast_timer -= delta
	if broadcast_timer <= 0:
		broadcast_timer = 0.10
		_broadcast.rpc(local_position, local_yaw)

@rpc("any_peer", "call_remote", "unreliable")
func _broadcast(position: Vector3, yaw: float) -> void:
	var id := multiplayer.get_remote_sender_id()
	if id == 0:
		id = multiplayer.get_unique_id()
	remote_player_moved.emit(id, position, yaw)

func _on_peer_connected(peer_id: int) -> void:
	remote_player_connected.emit(peer_id)
	network_status.emit("Jogador entrou — ID %d" % peer_id)

func _on_peer_disconnected(peer_id: int) -> void:
	remote_player_disconnected.emit(peer_id)
