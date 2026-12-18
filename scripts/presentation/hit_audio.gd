extends RefCounted

const BANK = [
	[preload("res://assets/audio/combat/hits/zj_light_1.wav"), preload("res://assets/audio/combat/hits/zj_light_2.wav")],
	[preload("res://assets/audio/combat/hits/zj_heavy_1.wav"), preload("res://assets/audio/combat/hits/zj_heavy_2.wav")],
	[preload("res://assets/audio/combat/hits/boxer_light_1.wav"), preload("res://assets/audio/combat/hits/boxer_light_2.wav")],
	[preload("res://assets/audio/combat/hits/boxer_heavy_1.wav"), preload("res://assets/audio/combat/hits/boxer_heavy_2.wav")],
	[preload("res://assets/audio/combat/hits/naruto_light_1.wav"), preload("res://assets/audio/combat/hits/naruto_light_2.wav")],
	[preload("res://assets/audio/combat/hits/naruto_heavy_1.wav"), preload("res://assets/audio/combat/hits/naruto_heavy_2.wav")],
	[preload("res://assets/audio/combat/hits/yanqiu_light_1.wav"), preload("res://assets/audio/combat/hits/yanqiu_light_2.wav")],
	[preload("res://assets/audio/combat/hits/yanqiu_heavy_1.wav"), preload("res://assets/audio/combat/hits/yanqiu_heavy_2.wav")],
	[preload("res://assets/audio/combat/hits/xuanling_light_1.wav"), preload("res://assets/audio/combat/hits/xuanling_light_2.wav")],
	[preload("res://assets/audio/combat/hits/xuanling_heavy_1.wav"), preload("res://assets/audio/combat/hits/xuanling_heavy_2.wav")],
	[preload("res://assets/audio/combat/hits/guard_light_1.wav"), preload("res://assets/audio/combat/hits/guard_light_2.wav")],
	[preload("res://assets/audio/combat/hits/perfect_light_1.wav"), preload("res://assets/audio/combat/hits/perfect_light_2.wav")],
	[preload("res://assets/audio/combat/hits/xuanling_light_1.wav"), preload("res://assets/audio/combat/hits/xuanling_light_2.wav")],
	[preload("res://assets/audio/combat/hits/xuanling_heavy_1.wav"), preload("res://assets/audio/combat/hits/xuanling_heavy_2.wav")],
	[preload("res://assets/audio/combat/hits/yanqiu_light_1.wav"), preload("res://assets/audio/combat/hits/yanqiu_light_2.wav")],
	[preload("res://assets/audio/combat/hits/yanqiu_heavy_1.wav"), preload("res://assets/audio/combat/hits/yanqiu_heavy_2.wav")],
]

var variants := PackedByteArray()

func _init():
	variants.resize(BANK.size())

func pick(fighter: int, heavy: bool, blocked: bool, perfect: bool) -> AudioStream:
	var slot := 11 if perfect else 10 if blocked else fighter * 2 + int(heavy)
	if not blocked and not perfect and fighter >= 5:
		slot = 12 + (fighter - 5) * 2 + int(heavy)
	var index := variants[slot]
	variants[slot] = 1-index
	return BANK[slot][index]
