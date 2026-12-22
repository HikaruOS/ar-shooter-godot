class_name Net
extends Node

## Сеть: локальная комната через ENet и интернет по коду через MQTT.

signal event(data: Dictionary)
signal status(text: String)

var mode := ""
var my_id := 1
var room_code := ""
var mqtt: Mqtt

func _ready() -> void:
	mqtt = Mqtt.new()
	mqtt.name = "Mqtt"
	add_child(mqtt)
	mqtt.message.connect(_on_mqtt)
	mqtt.status.connect(func(t: String) -> void: status.emit(t))

func is_active() -> bool:
	return mode != ""

func host_lan(port := 8765) -> bool:
	stop()
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(port, 3) != OK:
		status.emit("Не удалось открыть порт " + str(port))
		return false
	multiplayer.multiplayer_peer = peer
	mode = "lan_host"
	my_id = 1
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_left)
	status.emit("Локальная комната создана")
	return true

func join_lan(ip: String, port := 8765) -> bool:
	stop()
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(ip.strip_edges(), port) != OK:
		status.emit("Не подключиться к " + ip)
		return false
	multiplayer.multiplayer_peer = peer
	mode = "lan_client"
	multiplayer.connected_to_server.connect(func() -> void:
		my_id = multiplayer.get_unique_id()
		status.emit("Подключено к " + ip)
	)
	status.emit("Подключаюсь к " + ip)
	return true

func join_room(code: String) -> bool:
	stop()
	var c := code.strip_edges()
	if c.length() < 3:
		status.emit("Код комнаты слишком короткий")
		return false
	room_code = c
	mode = "room"
	my_id = randi() % 3 + 2
	mqtt.connect_room(c)
	return true

func make_code() -> String:
	return str(randi() % 9000 + 1000)

func send(data: Dictionary) -> void:
	if mode == "":
		return
	data["from"] = my_id
	if mode == "room":
		mqtt.publish(JSON.stringify(data))
	else:
		rpc_event.rpc(data)

func stop() -> void:
	mode = ""
	if mqtt:
		mqtt.close()
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null

@rpc("any_peer", "call_local", "unreliable")
func rpc_event(data: Dictionary) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if sender > 0:
		data["from"] = sender
	event.emit(data)

func _on_mqtt(payload: String) -> void:
	var parsed: Variant = JSON.parse_string(payload)
	if parsed is Dictionary:
		event.emit(parsed)

func _on_peer_connected(id: int) -> void:
	status.emit("Подключился игрок " + str(id))

func _on_peer_left(id: int) -> void:
	status.emit("Игрок " + str(id) + " вышел")
	event.emit({"t": "leave", "id": id, "from": id})
