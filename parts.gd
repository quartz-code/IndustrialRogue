extends RefCounted

# v2 serials now identify catalogue positions. Profile.stock maps physical IDs to them.
const NAMES := ["Турбина","Магнит","Щит","Бронеплиты","Сканер","Зенит МК-II","Шины «Бархан»","АКБ «Резерв»","Бронепанель","Радиатор Р-8","Турбина","Магнит","Зенит МК-I","Штатные шины","АКБ 07","Радиатор Р-4","ПТ-7 «Шершень»","АП-30 «Кувалда»","ДР-12 «Буран»","РК-4 «Град»","СУО МК-I","Бахча-У","Бережок","DragonFire","Василёк","РМ-127 «Арбалет»","Дрон снабжения"]
const PRICE := [0,0,24,36,48,72,60,42,45,65,30,28,24,24,15,20,65,135,85,175,75,260,245,225,205,170,90]
# Shop indices 0 and 1 are reserved for the two original starter modules.
const PRODUCTS := [-1,-1,2,-1,-1,4,13,6,8,17,0,1,3,9,5,7,18,19,20,21,22,23,24,25,26,27,-1]
const SECTIONS := ["Модули","Моторы и броня","Радиаторы","Аккумуляторы","Колёса","Пулемёт и пушка","Дробовик и ракеты","Автоогонь","Улучшения парка","Боевые модули","Миномёты"]
const SHOP := [[2,10,11],[12,5,8],[15,9],[14,7],[13,6],[16,17],[18,19],[20],[3,4,26],[21,22,25],[23,24]]
const STATIONS := ["Модули","Запчасти","Колёса","Оружие"]
const LOCATION := ["слева от машины","слева от выезда","справа от выезда","за машиной"]

const LINKS := ["Привод +25%","Находчивость +25%","Утилизация +1"]
const TYPES := [
	{kind="aux", title="Турбина", buy=0, mass=45, boost_speed=6, boost_accel=3, boost_heat=5, drain=8},
	{kind="aux", title="Магнит", buy=1, mass=35, collection=7},
	{kind="aux", title="Щит", buy=2, mass=80, hp=50, drain=4, mitigation=.25},
	{kind="motor", title="Зенит МК-I", buy=-1, mesh="engine", mass=180, power=180, heat=3, speed=16, accel=15},
	{kind="motor", title="Зенит МК-II", buy=5, mesh="mk2", mass=260, power=280, heat=7, speed=21, accel=21},
	{kind="cell", title="АКБ 07", buy=-1, mesh="battery", mass=30, capacity=100, regen=5, factor=1.0},
	{kind="cell", title="АКБ «Резерв»", buy=7, mesh="cell", mass=55, capacity=160, regen=7, factor=.75},
	{kind="cooler", title="Радиатор Р-4", buy=-1, mesh="cooler", mass=40, cooling=5, interval=.64},
	{kind="armor", title="Бронепанель", buy=8, mesh="armor", mass=200, hp=35},
	{kind="wheel", title="Штатное колесо", buy=-1, mesh="wheel", mass=25, grip=25},
	{kind="wheel", title="Колесо «Бархан»", buy=6, mesh="trail", mass=38, grip=33},
	{kind="cooler", title="Радиатор Р-8", buy=9, mesh="dual", mass=70, cooling=8, interval=.64},
	{kind="gun",title=NAMES[16],buy=16,mesh="hornet",magazine=120,reload=2.0,mass=55,damage=4,period=.066,reach=32.,spread=.012,slew=7.5,energy=.14,thermal=.14,auto=false,pellets=1,pierce=1,velocity=0.,blast=0.,description="Пулемёт непрерывной поддержки"},
	{kind="gun",title=NAMES[17],buy=17,mesh="hammer",magazine=24,reload=2.6,mass=145,damage=21,period=.24,burst=3,gap=.11,reach=55.,spread=.004,slew=2.2,energy=0.,thermal=1.6,auto=false,pellets=1,pierce=3,velocity=0.,blast=0.,description="Очередь по три • пробитие до трёх целей"},
	{kind="gun",title=NAMES[18],buy=18,mesh="blizzard",magazine=12,reload=1.9,mass=70,damage=8,period=.72,reach=14.,spread=.21,slew=3.7,energy=0.,thermal=2.6,auto=false,pellets=8,pierce=1,velocity=0.,blast=0.,description="Дробовик • урон падает с расстоянием"},
	{kind="gun",title=NAMES[19],buy=19,mesh="hail",magazine=4,reload=3.2,mass=180,damage=62,period=1.05,reach=60.,spread=.002,slew=1.6,energy=5.,thermal=6.,auto=false,pellets=1,pierce=1,velocity=34.,blast=5.,description="Четыре контейнера • взрыв в радиусе 5 м"},
	{kind="control",title=NAMES[20],buy=20,mesh="mk1",mass=15,energy=2.5,thermal=1.,description="Автоогонь основного орудия"},
	{kind="gun",title=NAMES[21],buy=21,mesh="bakhcha",mass=285,damage=12,period=.15,reach=54.,spread=.006,slew=2.65,energy=0.,thermal=.71,auto=false,pellets=1,pierce=1,velocity=0.,blast=0.,
		label="30 мм",magazine=30,reload=2.4,description="30 мм, 100 мм и ПТУР",
		secondary={label="100 мм",damage=54,period=1.65,magazine=4,reload=4.5,energy=3.,thermal=4.5,velocity=46.,reach=58.,blast=4.2}},
	{kind="gun",title=NAMES[22],buy=22,mesh="berezhok",mass=255,damage=9,period=.115,reach=47.,spread=.009,slew=3.25,energy=0.,thermal=.54,auto=false,pellets=1,pierce=1,velocity=0.,blast=0.,
		label="Автопушка",magazine=36,reload=2.1,description="Автопушка, АГС и ПТУР",
		secondary={label="АГС",damage=18,period=.32,magazine=6,reload=2.8,energy=1.,thermal=1.45,velocity=24.,reach=36.,blast=3.1}},
	{kind="gun",family="mortar",title=NAMES[23],buy=23,maker="Miller Weaponary Technology",mesh="dragonfire",mass=235,damage=155,blast=6.4,
		reach=43.,minimum=6.,flight=1.65,arc=11.,magazine=1,volley=1,gap=.3,prepare=.48,eject=0.,reload=4.8,
		energy=5.,thermal=4.,description="Крыша или борт • одиночный удар по площади"},
	{kind="gun",family="mortar",title=NAMES[24],buy=24,maker="ВЕКТОР",mesh="vasilek",mass=165,damage=47,blast=4.1,
		reach=36.,minimum=5.,flight=1.19,arc=7.,magazine=3,volley=3,gap=.28,prepare=.32,eject=.84,reload=2.35,
		energy=1.5,thermal=1.2,description="Крыша или борт • серия по одной точке"},
	{kind="gun",title=NAMES[25],buy=25,maker="ВЕКТОР",mesh="rm127",mass=136,damage=6,period=.09,reach=40.,spread=.009,slew=4.8,
		energy=.18,thermal=.2,auto=false,pellets=1,pierce=1,velocity=0.,blast=0.,magazine=200,reload=2.3,description="Дистанционный пулемёт"}]
const DRONE_PRODUCT:=26
const DRONE_PRICES:=[PRICE[DRONE_PRODUCT],150,230,320,430]
const SERVICE_RATE:=1.
const PAIR_RATE:=1.6
const TURRET_SCALE:=1.14

static func drone_cost(count:int) -> int:
	return DRONE_PRICES[count-1] if count>=1 and count<=DRONE_PRICES.size() else 0

const ATGM:={rounds=4,straight_time=.25,lock_time=.65,search_time=2.,reload=6.,refill=30.,service=2.4,reach=60.,damage=120,blast=3.6,velocity=31.,energy=5.,thermal=6.}
const GUN_CODES:=[18,19,20,21,23,24,25,26,27]
const MORTARS:=[25,26]
const MODULES:=[23,24]
const INSTANCES := [0,1,2,3,4,5,6,7,8,9,9,9,9,10,10,10,10,11,12,13,14,15,16,17,18,19,20,21]
const BENCH := [3,4,5,6,7,17,8]
const HINGE := Vector3(0,1.43,-1.412)
const GUNS := ["roof","port","starboard"]
const CONTROLS := ["roof_ai","port_ai","starboard_ai"]
const MOUNTS := {
	40:{key="roof",kind="gun",pos=Vector3(0,2.315,-.28),yaw=0.,required=false,side="roof",title="Крыша",allowed=GUN_CODES},
	41:{key="port",kind="gun",pos=Vector3(-1.525,1.365,-.08),yaw=0.,required=false,side="flank",title="Левый борт",allowed=[18,20,25,26]},
	42:{key="starboard",kind="gun",pos=Vector3(1.525,1.365,-.08),yaw=0.,required=false,side="flank",title="Правый борт",allowed=[18,20,25,26]},
	43:{key="roof_ai",kind="control",pos=Vector3(0,2.71,-.19),yaw=0.,required=false,side="roof",title="СУО • крыша"},
	44:{key="port_ai",kind="control",pos=Vector3(-1.525,1.81,.01),yaw=0.,required=false,side="flank",title="СУО • левый борт"},
	45:{key="starboard_ai",kind="control",pos=Vector3(1.525,1.81,.01),yaw=0.,required=false,side="flank",title="СУО • правый борт"},
	3:{key="aux_l",kind="aux",pos=Vector3(-.5,1.386,1.1),yaw=0.,required=false,side="back",title="Левое гнездо"},
	4:{key="aux_r",kind="aux",pos=Vector3(.5,1.386,1.1),yaw=0.,required=false,side="back",title="Правое гнездо"},
	8:{key="engine",kind="motor",pos=Vector3(0,1.225,-1.672),yaw=0.,required=true,side="bay",title="Двигатель"},
	9:{key="battery",kind="cell",pos=Vector3(-.526,1.225,-1.672),yaw=0.,required=true,side="bay",title="Аккумулятор"},
	10:{key="radiator",kind="cooler",pos=Vector3(.526,1.225,-1.672),yaw=0.,required=true,side="bay",title="Радиатор"},
	11:{key="panel",kind="armor",pos=Vector3(0,.757,1.91),yaw=0.,required=false,side="back",title="Бронепанель"},
	12:{key="fl",kind="wheel",steer=true,pos=Vector3(-1.09,.565,-1.15),yaw=PI,required=true,side="wheel",title="Переднее левое колесо"},
	13:{key="fr",kind="wheel",steer=true,pos=Vector3(1.09,.565,-1.15),yaw=0.,required=true,side="wheel",title="Переднее правое колесо"},
	14:{key="rl",kind="wheel",pos=Vector3(-1.09,.565,1.1),yaw=PI,required=true,side="wheel",title="Заднее левое колесо"},
	15:{key="rr",kind="wheel",pos=Vector3(1.09,.565,1.1),yaw=0.,required=true,side="wheel",title="Заднее правое колесо"}}
const BASE := {roof=18,port=-1,starboard=-1,roof_ai=-1,port_ai=-1,starboard_ai=-1,aux_l=-1,aux_r=-1,engine=3,battery=5,radiator=7,panel=-1,fl=9,fr=10,rl=11,rr=12}

static func shelf_product(code:int) -> int:
	# Starter parts and their spare copies have distinct purchase IDs.
	match code:
		0: return 10
		1: return 11
		3: return 12
		9,10,11,12: return 13
		5: return 14
		7: return 15
	return spec(code).buy


static func station(code:int) -> int:
	if code<3: return 0
	if code in BENCH: return 1
	return 2 if spec(code).kind=="wheel" else 3

# Departments follow the physical stands. Permanent upgrades have no shelf.
static func department(page:int) -> int:
	var code:int=PRODUCTS[SHOP[page][0]]
	return station(code) if code>=0 else STATIONS.size()

static func shop_page(product:int) -> int:
	for i in SHOP.size():
		if product in SHOP[i]: return i
	return -1

static func spec(serial:int) -> Dictionary:
	return TYPES[INSTANCES[serial]]

static func title(serial:int) -> String:
	return spec(serial).title + (" №%d"%((serial-9)%4+1) if spec(serial).kind=="wheel" else "")

static func storage(serial:int) -> int:
	# 40..45 are already occupied by the weapon and controller sockets.
	if serial in MODULES or serial in MORTARS or serial==27: return 48+serial
	return serial if serial<3 else 16+serial

static func shelf_code(index:int) -> int:
	if index>=48: return index-48
	return index if index<3 else index-16

static func shelf(serial:int) -> Vector3:
	if serial<3:
		return Vector3(-4.3,1.185,2-2*serial)
	if serial==27: return Vector3(0,2.05,5.58)
	if serial in MORTARS: return Vector3(4.16 if serial==25 else -4.16,1.14,5.58)
	if serial in MODULES: return Vector3(3.12 if serial==23 else -3.12,1.14,5.58)
	if serial>=18: return Vector3(2.08-(serial-18)*1.04,1.14,5.58)
	if serial in BENCH:
		return Vector3(-4.3+(BENCH.find(serial)-3)*.77,1.185,-5.58)
	return Vector3(5.52,.72+1.35*int(serial>=13),-5.62+1.31*((serial-9)%4))

static func adapter(code:int) -> Vector3:
	if code==27: return Vector3(0,.41,.58)
	if code==23: return Vector3(0,.37,.49)*TURRET_SCALE
	if code==24: return Vector3(0,.39,.45)*TURRET_SCALE
	return Vector3(0,.61,.09) if code==21 else Vector3(0,.39,.09)

static func mount_point(site:Dictionary,code:int) -> Vector3:
	if code in MORTARS and site.side=="flank":
		return Vector3(signf(site.pos.x)*2.49,site.pos.y+.15,site.pos.z)
	return site.pos
