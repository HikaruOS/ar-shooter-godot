class_name Mqtt
extends Node

## Минимальный MQTT-клиент поверх WebSocket: QoS 0, только publish/subscribe.
## Нужен, чтобы играть через интернет по коду комнаты без своего сервера.

signal message(payload: String)
signal status(text: String)

const BROKER := "wss://broker.hivemq.com:8884/mqtt"
const TOPIC_PREFIX := "arstrike/v3/"

var ws := WebSocketPeer.new()
var topic := ""
var connected := false

var _connecting := false
var _client_id := ""
var _keepalive := 0.0

func connect_room(room: String) -> void:
	topic = TOPIC_PREFIX + room.strip_edges()
	_client_id = "arstrike_" + str(randi() % 1000000)
	ws = WebSocketPeer.new()
	_connecting = true
	var err := ws.connect_to_url(BROKER)
	if err != OK:
		_connecting = false
		status.emit("Не удалось начать подключение")

func publish(text: String) -> void:
	if not connected:
		return
	var body := _utf8(topic)
	body.append_array(text.to_utf8_buffer())
	ws.send(_packet(0x30, body))

func close() -> void:
	connected = false
	_connecting = false
	ws.close()

func _process(delta: float) -> void:
	if not (_connecting or connected):
		return
	ws.poll()
	var state := ws.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN:
		if _connecting:
			_connecting = false
			connected = true
			ws.send(_connect_packet())
			ws.send(_subscribe_packet())
			status.emit("Комната " + topic.trim_prefix(TOPIC_PREFIX) + ": на связи")
	elif state == WebSocketPeer.STATE_CLOSED:
		if connected:
			status.emit("Связь с комнатой потеряна")
		connected = false
		_connecting = false
		return
	while ws.get_available_packet_count() > 0:
		_handle(ws.get_packet())
	if connected:
		_keepalive += delta
		if _keepalive > 20.0:
			_keepalive = 0.0
			ws.send(PackedByteArray([0xC0, 0x00]))

func _handle(pkt: PackedByteArray) -> void:
	if pkt.size() < 2:
		return
	var kind: int = pkt[0] >> 4
	var i := 1
	var mult := 1
	var length := 0
	while i < pkt.size():
		var b: int = pkt[i]
		i += 1
		length += (b & 0x7F) * mult
		mult *= 128
		if (b & 0x80) == 0:
			break
	if kind != 3 or i + 2 > pkt.size():
		return
	var tlen: int = (pkt[i] << 8) | pkt[i + 1]
	i += 2
	if i + tlen > pkt.size():
		return
	i += tlen
	message.emit(pkt.slice(i).get_string_from_utf8())

func _connect_packet() -> PackedByteArray:
	var body := _utf8("MQTT")
	body.append(4)
	body.append(0x02)
	body.append(0)
	body.append(60)
	body.append_array(_utf8(_client_id))
	return _packet(0x10, body)

func _subscribe_packet() -> PackedByteArray:
	var body := PackedByteArray([0x00, 0x01])
	body.append_array(_utf8(topic))
	body.append(0)
	return _packet(0x82, body)

func _packet(header: int, body: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray([header])
	var n := body.size()
	while true:
		var b := n % 128
		n = int(n / 128)
		if n > 0:
			b = b | 0x80
		out.append(b)
		if n == 0:
			break
	out.append_array(body)
	return out

func _utf8(s: String) -> PackedByteArray:
	var raw := s.to_utf8_buffer()
	var out := PackedByteArray()
	out.append((raw.size() >> 8) & 0xFF)
	out.append(raw.size() & 0xFF)
	out.append_array(raw)
	return out
