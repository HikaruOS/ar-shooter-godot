class_name Weapons
extends RefCounted

## Баланс оружия: урон, темп, магазин, перезарядка, сила отдачи.
const LIST: Array = [
	{
		"name": "GLOCK-17",
		"model": "res://assets/weapons/glock.glb",
		"damage": 18,
		"interval": 0.30,
		"mag": 12,
		"reload": 1.2,
		"recoil": 1.0,
		"scale": 0.55,
		"color": Color(0.0, 0.9, 1.0)
	},
	{
		"name": "M4A1",
		"model": "res://assets/weapons/m4.glb",
		"damage": 11,
		"interval": 0.105,
		"mag": 30,
		"reload": 2.0,
		"recoil": 0.7,
		"scale": 0.45,
		"color": Color(1.0, 0.18, 0.58)
	},
	{
		"name": "DMR-55",
		"model": "res://assets/weapons/sniper.glb",
		"damage": 55,
		"interval": 1.15,
		"mag": 5,
		"reload": 2.5,
		"recoil": 1.9,
		"scale": 0.50,
		"color": Color(0.7, 0.3, 1.0)
	}
]


static func get_weapon(index: int) -> Dictionary:
	return LIST[index % LIST.size()]


static func count() -> int:
	return LIST.size()
