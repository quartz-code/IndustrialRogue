extends RefCounted

# Serial numbers are stable save keys. Shop indices are independent of serials.
const NAMES := ["Турбина","Магнит","Щит","Бронеплиты","Сканер","Зенит МК-II","Шины «Бархан»","АКБ «Резерв»","Бронепанель"]
const PRICE := [0,0,24,36,48,72,60,42,45]
const LINKS := ["Привод +25%","Находчивость +25%","Утилизация +1"]
const TYPES := [
	{kind="aux", title="Турбина", buy=0},
	{kind="aux", title="Магнит", buy=1},
	{kind="aux", title="Щит", buy=2},
	{kind="motor", title="Зенит МК-I", buy=-1, mesh="engine", speed=16, accel=15},
	{kind="motor", title="Зенит МК-II", buy=5, mesh="mk2", speed=21, accel=21},
	{kind="cell", title="АКБ 07", buy=-1, mesh="battery", factor=1.0},
	{kind="cell", title="АКБ «Резерв»", buy=7, mesh="cell", factor=.75},
	{kind="cooler", title="Радиатор Р-4", buy=-1, mesh="cooler", interval=.64},
	{kind="armor", title="Бронепанель", buy=8, mesh="armor", hp=35},
	{kind="wheel", title="Штатное колесо", buy=-1, mesh="wheel", grip=25},
	{kind="wheel", title="Колесо «Бархан»", buy=6, mesh="trail", grip=33}]
const INSTANCES := [0,1,2,3,4,5,6,7,8,9,9,9,9,10,10,10,10]
const HINGE := Vector3(0,1.43,-1.412)
const MOUNTS := {
	3:{key="aux_l",kind="aux",pos=Vector3(-.5,1.386,1.1),yaw=0.,required=false,side="back",title="Левое гнездо"},
	4:{key="aux_r",kind="aux",pos=Vector3(.5,1.386,1.1),yaw=0.,required=false,side="back",title="Правое гнездо"},
	8:{key="engine",kind="motor",pos=Vector3(0,1.225,-1.672),yaw=0.,required=true,side="bay",title="Двигатель"},
	9:{key="battery",kind="cell",pos=Vector3(-.526,1.225,-1.672),yaw=0.,required=true,side="bay",title="Аккумулятор"},
	10:{key="radiator",kind="cooler",pos=Vector3(.526,1.225,-1.672),yaw=0.,required=true,side="bay",title="Радиатор"},
	11:{key="panel",kind="armor",pos=Vector3(0,.757,1.91),yaw=0.,required=false,side="back",title="Бронепанель"},
	12:{key="fl",kind="wheel",pos=Vector3(-1.09,.565,-1.15),yaw=PI,required=true,side="wheel",title="Переднее левое колесо"},
	13:{key="fr",kind="wheel",pos=Vector3(1.09,.565,-1.15),yaw=0.,required=true,side="wheel",title="Переднее правое колесо"},
	14:{key="rl",kind="wheel",pos=Vector3(-1.09,.565,1.1),yaw=PI,required=true,side="wheel",title="Заднее левое колесо"},
	15:{key="rr",kind="wheel",pos=Vector3(1.09,.565,1.1),yaw=0.,required=true,side="wheel",title="Заднее правое колесо"}}
const BASE := {aux_l=-1,aux_r=-1,engine=3,battery=5,radiator=7,panel=-1,fl=9,fr=10,rl=11,rr=12}

static func spec(serial:int) -> Dictionary:
	return TYPES[INSTANCES[serial]]

static func title(serial:int) -> String:
	return spec(serial).title + (" №%d"%((serial-9)%4+1) if serial>=9 else "")

static func storage(serial:int) -> int:
	return serial if serial<3 else 16+serial

static func shelf(serial:int) -> Vector3:
	if serial<3:
		return Vector3(-4.3,1.185,2-2*serial)
	if serial<9:
		return Vector3(-6.56+(serial-3)*.875,1.185,-5.58)
	return Vector3(5.52,.72+1.35*int(serial>=13),-5.62+1.31*((serial-9)%4))
