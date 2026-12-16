extends RefCounted

enum Kind { POWER, RATE, MAGNET, HULL, SCAN, BARRIER, REPAIR, DRIVE, EXPERIENCE }

const CARDS := [
	{"name":"Разряд", "unit":"урон", "step":2.0, "desc":"Увеличивает урон каждого импульса."},
	{"name":"Ритм", "unit":"атак/с", "step":.3, "desc":"Сокращает задержку между импульсами."},
	{"name":"Притяжение", "unit":"м сбора", "step":2.0, "desc":"Притягивает шестерёнки с большего расстояния."},
	{"name":"Обшивка", "unit":"прочность", "step":12.0, "desc":"Укрепляет корпус и сразу восполняет прибавку."},
	{"name":"Дальний поиск", "unit":"м поиска", "step":3.0, "desc":"Раньше обнаруживает дальние цели."},
	{"name":"Барьер", "unit":"с защиты", "step":.15, "desc":"Продлевает защиту после попадания."},
	{"name":"Утилизация", "unit":"ОЗ за 5 роботов", "step":2.0, "desc":"Чинит корпус за каждых пять роботов.",
	 "module":2, "combo":"Щит  •  ещё +1 к ремонту"},
	{"name":"Привод", "unit":"с отката за робота", "step":.15, "desc":"За победу над роботом ускоряет возврат Q и F.",
	 "module":0, "combo":"Турбина  •  бонус карты +25%"},
	{"name":"Находчивость", "unit":"доп. опыта за сбор", "step":.2, "desc":"Дробный опыт за шестерёнки копится до целого.",
	 "module":1, "combo":"Магнит  •  бонус карты +25%"}
]
const RARITY := ["Обычная","Необычная","Редкая","Эпическая","Легендарная"]
const COLORS := [Color("e4dfcb"),Color("a9ca8a"),Color("9cc7d8"),Color("e7a49a"),Color("ffbb43")]
const POWER_CAP := 36

static func rarity(r: float) -> int:
	# Cumulative thresholds give 42%, 28%, 17%, 10%, 3%.
	return int(r >= .42) + int(r >= .7) + int(r >= .87) + int(r >= .97)

static func synergy(id: int, slots: Array[int]) -> String:
	var data: Dictionary = CARDS[id]
	return data.combo if data.has("module") and data.module in slots else ""

static func improved(id: int, before: float, tier: int, slots: Array[int]) -> float:
	var gain: float = CARDS[id].step * (1.0 + tier * .5)
	if not synergy(id,slots).is_empty():
		gain = gain + 1 if id == Kind.REPAIR else gain * 1.25
	if id == Kind.POWER:
		return minf(POWER_CAP, before + gain)
	return before + gain

static func choices(power: int, excluded: Array[int]) -> Array[int]:
	var pool: Array[int] = []
	for id in CARDS.size():
		if id == Kind.POWER and power >= POWER_CAP:
			continue
		if id not in excluded:
			pool.append(id)
	pool.shuffle()
	pool.resize(3)
	return pool
