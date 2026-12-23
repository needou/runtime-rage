class_name TankConfig
extends RefCounted
## 四种坦克职业的数据配置与技能定义。纯数据，无节点依赖。

enum Role { GUARDIAN, RANGER, CANNON, SUPPORT }

enum SkillType {
	PROJECTILE,  # 直线弹道伤害
	AOE,         # 目标区域范围伤害
	SHIELD,      # 护盾
	HEAL,        # 治疗
	DASH,        # 冲刺
	BUFF,        # 增益（提升攻速/移速/减伤）
	CHANNEL,     # 持续范围伤害
	ULTIMATE,    # 大招（特殊）
}

const ROLE_NAMES := ["守护者", "疾风者", "烈焰炮", "守护之光"]
const ROLE_TITLES := ["防御型", "速度型", "火力型", "辅助型"]
const ROLE_COLORS := [
	Color(0.30, 0.60, 0.85),  # 蓝 - 守护者
	Color(0.35, 0.82, 0.45),  # 绿 - 疾风者
	Color(0.92, 0.42, 0.25),  # 橙红 - 烈焰炮
	Color(0.75, 0.50, 0.95),  # 紫 - 守护之光
]


## 返回某职业的完整配置字典
static func get_config(role: int) -> Dictionary:
	match role:
		Role.GUARDIAN: return _guardian()
		Role.RANGER: return _ranger()
		Role.CANNON: return _cannon()
		Role.SUPPORT: return _support()
	return _guardian()


static func _guardian() -> Dictionary:
	return {
		"role": Role.GUARDIAN,
		"name": "守护者",
		"title": "防御型",
		"color": ROLE_COLORS[Role.GUARDIAN],
		"desc": "高血量高护甲，移动缓慢。适合正面抗伤、保护基地。",
		"pros": "血量厚 · 护甲高 · 护盾强",
		"cons": "移速慢 · 射程短 · 伤害低",
		"max_hp": 520.0,
		"max_energy": 100.0,
		"energy_regen": 5.0,
		"speed": 3.6,
		"armor": 9.0,
		"damage": 16.0,
		"range": 6.0,
		"attack_interval": 1.0,
		"projectile_speed": 17.0,
		"skills": [
			{"key": "Q", "name": "钢铁护盾", "desc": "获得120点护盾，持续6秒",
			 "type": SkillType.SHIELD, "cooldown": 11.0, "cost": 28.0, "value": 120.0, "duration": 6.0, "range": 0.0},
			{"key": "W", "name": "威慑怒吼", "desc": "嘲讽周围敌人3秒并减速30%",
			 "type": SkillType.BUFF, "cooldown": 14.0, "cost": 32.0, "value": 0.0, "duration": 3.0, "range": 6.0, "taunt": true},
			{"key": "E", "name": "震荡波", "desc": "对周围敌人造成70伤害并减速2秒",
			 "type": SkillType.AOE, "cooldown": 9.0, "cost": 38.0, "value": 70.0, "duration": 2.0, "range": 5.0},
			{"key": "R", "name": "不朽壁垒", "desc": "8秒内减伤70%并持续回血",
			 "type": SkillType.ULTIMATE, "cooldown": 45.0, "cost": 70.0, "value": 0.7, "duration": 8.0, "range": 0.0},
		],
	}


static func _ranger() -> Dictionary:
	return {
		"role": Role.RANGER,
		"name": "疾风者",
		"title": "速度型",
		"color": ROLE_COLORS[Role.RANGER],
		"desc": "极高的移动与攻击速度，血量薄，靠机动性风筝敌人。",
		"pros": "移速极快 · 攻速快 · 灵活",
		"cons": "血量薄 · 护甲低 · 单发伤害低",
		"max_hp": 240.0,
		"max_energy": 120.0,
		"energy_regen": 7.0,
		"speed": 7.6,
		"armor": 2.0,
		"damage": 13.0,
		"range": 6.0,
		"attack_interval": 0.36,
		"projectile_speed": 22.0,
		"skills": [
			{"key": "Q", "name": "疾风冲刺", "desc": "瞬间冲刺到目标点（最多9米）",
			 "type": SkillType.DASH, "cooldown": 6.0, "cost": 18.0, "value": 9.0, "duration": 0.0, "range": 9.0},
			{"key": "W", "name": "连环射击", "desc": "4秒内攻速提升200%",
			 "type": SkillType.BUFF, "cooldown": 15.0, "cost": 34.0, "value": 2.0, "duration": 4.0, "range": 0.0, "attack_speed": true},
			{"key": "E", "name": "幻影闪避", "desc": "2秒无敌并提升移速60%",
			 "type": SkillType.BUFF, "cooldown": 12.0, "cost": 28.0, "value": 0.6, "duration": 2.0, "range": 0.0, "evade": true},
			{"key": "R", "name": "旋风斩", "desc": "4秒内每0.4秒对周围敌人造成30伤害",
			 "type": SkillType.CHANNEL, "cooldown": 40.0, "cost": 65.0, "value": 30.0, "duration": 4.0, "range": 3.5},
		],
	}


static func _cannon() -> Dictionary:
	return {
		"role": Role.CANNON,
		"name": "烈焰炮",
		"title": "火力型",
		"color": ROLE_COLORS[Role.CANNON],
		"desc": "超远射程与巨额伤害，护甲薄、攻速慢，一炮定胜负。",
		"pros": "伤害最高 · 射程最远 · 爆发强",
		"cons": "护甲薄 · 攻速慢 · 血量低",
		"max_hp": 260.0,
		"max_energy": 100.0,
		"energy_regen": 5.5,
		"speed": 3.9,
		"armor": 1.0,
		"damage": 44.0,
		"range": 11.0,
		"attack_interval": 1.35,
		"projectile_speed": 15.0,
		"skills": [
			{"key": "Q", "name": "穿甲弹", "desc": "高速穿甲弹，160伤害并穿透目标",
			 "type": SkillType.PROJECTILE, "cooldown": 5.0, "cost": 25.0, "value": 160.0, "duration": 0.0, "range": 12.0, "pierce": 3},
			{"key": "W", "name": "榴弹轰击", "desc": "目标区域爆炸，4米范围120伤害",
			 "type": SkillType.AOE, "cooldown": 9.0, "cost": 40.0, "value": 120.0, "duration": 0.0, "range": 10.0, "radius": 4.0},
			{"key": "E", "name": "集束轰炸", "desc": "向目标区域发射5发炮弹，每发65伤害",
			 "type": SkillType.AOE, "cooldown": 16.0, "cost": 55.0, "value": 65.0, "duration": 0.0, "range": 11.0, "radius": 5.0, "count": 5},
			{"key": "R", "name": "毁灭炮击", "desc": "巨型炮弹，6米范围造成320伤害",
			 "type": SkillType.ULTIMATE, "cooldown": 50.0, "cost": 80.0, "value": 320.0, "duration": 0.0, "range": 13.0, "radius": 6.0},
		],
	}


static func _support() -> Dictionary:
	return {
		"role": Role.SUPPORT,
		"name": "守护之光",
		"title": "辅助型",
		"color": ROLE_COLORS[Role.SUPPORT],
		"desc": "能量充沛、技能全面，兼具控制、治疗与穿透伤害。",
		"pros": "能量多 · 能治疗 · 控制强",
		"cons": "属性均衡无峰值 · 需操作",
		"max_hp": 300.0,
		"max_energy": 190.0,
		"energy_regen": 11.0,
		"speed": 4.9,
		"armor": 3.0,
		"damage": 20.0,
		"range": 8.0,
		"attack_interval": 0.7,
		"projectile_speed": 19.0,
		"skills": [
			{"key": "Q", "name": "能量波", "desc": "穿透能量波，85伤害并回复20能量",
			 "type": SkillType.PROJECTILE, "cooldown": 4.0, "cost": 18.0, "value": 85.0, "duration": 0.0, "range": 11.0, "pierce": 2, "energy_return": 20.0},
			{"key": "W", "name": "冰封术", "desc": "冻结目标3秒并造成55伤害",
			 "type": SkillType.PROJECTILE, "cooldown": 12.0, "cost": 40.0, "value": 55.0, "duration": 3.0, "range": 9.0, "freeze": true},
			{"key": "E", "name": "治疗光环", "desc": "6秒内为周围友军每秒回复22血",
			 "type": SkillType.HEAL, "cooldown": 18.0, "cost": 50.0, "value": 22.0, "duration": 6.0, "range": 6.0},
			{"key": "R", "name": "能量超载", "desc": "8秒内冷却减半、能量翻倍、伤害+50%",
			 "type": SkillType.ULTIMATE, "cooldown": 55.0, "cost": 75.0, "value": 0.5, "duration": 8.0, "range": 0.0},
		],
	}


## 技能类型对应的中文标签
static func type_label(t: int) -> String:
	match t:
		SkillType.PROJECTILE: return "弹道"
		SkillType.AOE: return "范围"
		SkillType.SHIELD: return "护盾"
		SkillType.HEAL: return "治疗"
		SkillType.DASH: return "位移"
		SkillType.BUFF: return "增益"
		SkillType.CHANNEL: return "持续"
		SkillType.ULTIMATE: return "终极"
	return "技能"
