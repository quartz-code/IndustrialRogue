extends RefCounted

const NAMES := ["Турбина", "Магнит", "Щит", "Бронеплиты", "Сканер"]
const EFFECTS := ["Скорость +6 м/с", "Сбор опыта +7 м", "Прочность +50", "Прочность +25", "Поиск +4 м"]
const PRICE := [0, 0, 24, 36, 48]

const ROLE := ["Быстрый выход из окружения","Дистанционный сбор опыта","Запас прочности при столкновениях"]
const LINKS := ["Привод +25%","Находчивость +25%","Утилизация +1"]
const UNITS := ["м/с","м сбора","прочности"]
const DELTAS := [6,7,50]

static func compare(profile: RefCounted, id: int) -> String:
	var before: int = [profile.speed(),profile.radius(),profile.hull()][id]
	var after: int = before + (-1 if id in profile.slots else 1)*DELTAS[id]
	return "%s   •   %d → %d %s   •   %s"%[NAMES[id],before,after,UNITS[id],LINKS[id]]
