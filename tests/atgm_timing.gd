extends SceneTree
# Pure timer and packet checks. No battle, physics or save files.
const Driver=preload("res://net/driver.gd")
const Sight=preload("res://targeting.gd")
var failures:=0

func check(ok:bool,label:String) -> void:
	if not ok:
		failures+=1
		push_error(label)

func _initialize() -> void:
	test.call_deferred()

func test() -> void:
	check(Sight.SPEC.straight_time==.25 and Sight.SPEC.straight_time*Sight.SPEC.velocity==7.75,"straight leg")
	for code:int in Sight.Parts.MODULES:
		var host:=Driver.new()
		var peer:=Driver.new()
		for d in [host,peer]:
			root.add_child(d.body)
			d.run.guns.configure({roof=code})
			d.run.configure(preload("res://profile.gd").new().stats(Sight.Parts.BASE),[-1,-1])
		var g:=host.run.guns.stations[0]
		var copy:=peer.run.guns.stations[0]
		var sight:=host.run.guns.sight
		for i in 8:
			var left:=3-i%4
			var seconds:=30. if left==0 else 6.
			sight.spent_round(g)
			check(g.missiles==left and g.missile_delay==seconds and g.lock_state==Sight.State.RELOAD,"start delay")
			sight.command(g,true)
			sight.command(g,false)
			if left==0:
				sight.advance_reload(seconds-Sight.SPEC.service,g)
				host.run.guns.supply.step(Sight.SPEC.service-.01,host.run.guns,host.body)
			else: sight.advance_reload(seconds-.01,g)
			check(g.lock_state==Sight.State.RELOAD and g.missiles==left and not sight.launch_requested,"no early refill or buffered launch")
			peer.unpack(host.pack(),0,false,0.)
			check(copy.missiles==left and is_equal_approx(copy.missile_delay,.01) and copy.lock_state==Sight.State.RELOAD,"reload snapshot")
			if left==0: host.run.guns.supply.step(.01,host.run.guns,host.body)
			else: sight.advance_reload(.01,g)
			sight.advance_reload(1.,g)
			check(g.lock_state==Sight.State.IDLE and g.missile_delay==0. and g.missiles==(4 if left==0 else left),"single refill")
			peer.unpack(host.pack(),0,false,0.)
			check(copy.missiles==g.missiles and copy.lock_state==Sight.State.IDLE,"ready snapshot")
			sight.command(g,false)
			check(g.lock_state==Sight.State.SEARCH,"new search")
		for d in [host,peer]:
			d.run.free()
			d.body.free()
	print("ATGM timer and replication failures: ",failures)
	quit(int(failures>0))
