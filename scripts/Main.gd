extends Node

## Точка входа: меню и бой.

var menu: Menu
var game: Game
var net: Net

func _ready() -> void:
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE)
	net = Net.new()
	net.name = "Net"
	add_child(net)
	net.status.connect(_on_status)
	show_menu()

func show_menu() -> void:
	if game != null:
		game.queue_free()
		game = null
	if net.is_active():
		net.stop()
	menu = Menu.new()
	menu.name = "Menu"
	menu.net = net
	var menu_layer := CanvasLayer.new()
	menu_layer.name = "MenuLayer"
	add_child(menu_layer)
	menu_layer.add_child(menu)
	menu.start_training.connect(func() -> void: start_game(true))
	menu.start_room.connect(func() -> void: start_game(false))

func start_game(training: bool) -> void:
	if menu != null:
		menu.queue_free()
		menu = null
	game = Game.new()
	game.name = "Game"
	game.training = training
	game.net = net
	game.my_id = net.my_id
	game.exit_requested.connect(show_menu)
	add_child(game)

func _on_status(text: String) -> void:
	if menu != null:
		menu._set_status(text)
