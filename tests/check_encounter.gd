extends SceneTree

const Encounter = preload("res://director/encounter.gd")
const Call = Encounter.Call
const Phase = Encounter.Phase
var checks := 0
var failures := 0

func _initialize() -> void:
	exercise.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func exercise() -> void:
	var e := Encounter.new()
	e.step(1, 65.01, 1, 1, true)
	check(e.phase == Phase.I, "above 65%")
	e.step(1, 65, 1, 1, true)
	check(e.phase == Phase.II and e.call_state == Call.READY, "at 65%")
	check(not e.record_thistle(0, 1) and not e.record_thistle(1, 0)
		and not e.record_thistle(1, 7), "invalid serial or rank")
	e.step(10, 50, 1, 1, true)
	check(e.call_state == Call.READY, "no history")
	check(e.record_thistle(1, 1) and not e.record_thistle(1, 6), "one credit per serial")
	e.step(0, 50.01, 1, 1, true)
	check(e.call_state == Call.READY, "above 50%")
	e.step(.75,50,1,1,true,0,false,false)
	check(e.call_state==Call.READY,"hold relay until touchdown")
	e.step(0, 50, 1, 1, true)
	check(e.call_state == Call.WARNING and e.call_rank == 1 and e.remaining==3., "at 50%, duplicate ignored")
	e.step(30, 20, 1, 1, true, 2, true)
	check(e.phase == Phase.II and e.remaining == 3 and e.relay_hits == 0, "paused warning")
	e.step(2.99, 45, 1, 1, false, 1)
	check(e.call_state == Call.WARNING and e.relay_hits == 1, "first hit")
	e.step(0.01, 45, 1, 1, true, 1)
	check(e.call_state == Call.DONE, "second hit interrupts even at deadline")
	e.step(3, 40, 1, 1, true)
	check(e.call_state == Call.DONE, "no retry")

	for rank in range(1, 7):
		e.begin_encounter()
		check(e.record_thistle(10 + rank, rank), "accept rank %d" % rank)
		e.step(3, 30.01, 1, 39, true)
		check(e.call_state == Call.ACTIVE and e.call_rank == mini(rank, 2), "cap rank %d" % rank)
	e.step(20, 30.01, 2, 40, true, 0, true)
	check(e.remaining == 18, "paused assistant")
	e.step(0, 30, 2, 40, true)
	check(e.call_state == Call.DONE and e.phase == Phase.III, "withdraw at 30%")
	e.begin_encounter()
	e.step(2.9, 40, 1, 1, true)
	e.step(1, 30, 1, 1, true)
	check(e.call_state == Call.DONE, "phase III cancels warning")
	e.begin_encounter()
	e.step(4, 20, 1, 1, true)
	check(e.phase == Phase.III and e.call_rank == 0, "skip phase II")

	for case: Array in [[1, 39, false], [2, 39, true], [1, 40, true]]:
		e.begin_encounter()
		e.step(2, 50, 1, 1, true)
		e.step(1, 45, case[0], case[1], case[2])
		e.step(1, 40, 1, 1, true)
		check(e.call_state == Call.DONE, "blocked at deadline %s" % [case])

	e.begin_encounter()
	e.step(4.5, 50, 1, 1, true)
	check(e.call_state == Call.ACTIVE and e.remaining == 16.5, "warning overshoot")
	check(not e.record_thistle(99, 2, true) and e.call_state == Call.DONE, "assistant killed")
	check(not e.record_thistle(99, 2), "no replay reward")
	e.begin_encounter()
	e.step(21.1, 40, 1, 1, true)
	check(e.call_state == Call.DONE and e.remaining == 0, "large step consumes both windows")
	e.begin_encounter()
	for i in 180: e.step(1.0 / 60, 48, 1, 39, true)
	check(e.call_state == Call.ACTIVE and is_equal_approx(e.remaining, 18), "180 ticks")
	for i in 1079: e.step(1.0 / 60, 45, 2, 40, true)
	check(e.call_state == Call.ACTIVE, "before timeout")
	e.step(1.0 / 60, 45, 2, 40, true)
	check(e.call_state == Call.DONE, "18 seconds")
	e.reset_sortie()
	e.step(3, 40, 1, 1, true)
	check(e.call_state == Call.READY and e.record_thistle(1, 1), "new sortie clears history")
	e.step(3, 40, 1, 1, true)
	check(e.call_rank == 1, "rank reset")
	e.record_thistle(2, 1, true)
	e.begin_encounter()
	e.step(1, 40, 1, 1, true)
	e.record_thistle(3, 6)
	e.step(2, 40, 1, 1, true)
	check(e.call_state == Call.ACTIVE and e.call_rank == 1, "rank fixed when warning starts")
	e.begin_encounter()
	e.record_thistle(4, 1)
	e.step(3, 40, 1, 1, true)
	check(e.call_state == Call.ACTIVE and e.call_rank == 2, "highest victory, not latest")
	e.step(18, 40, 2, 40, true)
	e.step(3, 35, 1, 1, true)
	check(e.call_state == Call.DONE, "timeout cannot trigger a second assistant")
	print("ENCOUNTER checks=", checks, " failed=", failures)
	quit(int(failures > 0))
