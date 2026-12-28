extends RefCounted

# Prototype for one authoritative simulation. No scene, profile or reward side effects.
enum Kind { THISTLE, REGENT }
enum Phase { I = 1, II, III }
enum Call { READY, WARNING, ACTIVE, DONE }
const WARNING_TIME := 3.0
const ASSIST_TIME := 18.0
const BOSS_LIMIT := 2
const ENEMY_LIMIT := 40

var phase := Phase.I
var call_state := Call.READY
var call_kind := Kind.THISTLE
var call_rank := 0
var remaining := 0.0
var relay_hits := 0
var _seen: Dictionary[int, bool] = {}
var _best_kind := Kind.THISTLE
var _best_rank := 0

func reset_sortie() -> void:
	_seen.clear()
	_best_kind = Kind.THISTLE
	_best_rank = 0
	begin_encounter()

func begin_encounter() -> void:
	phase = Phase.I
	call_state = Call.READY
	call_kind = Kind.THISTLE
	call_rank = 0
	remaining = 0.0
	relay_hits = 0

# True once per original defeat. The caller must not pay or count a summoned copy.
func record_victory(serial: int, rank: int, summoned := false, kind := Kind.THISTLE) -> bool:
	if serial <= 0 or rank < 1 or rank > 6 or _seen.has(serial):
		return false
	_seen[serial] = true
	if summoned:
		if call_state == Call.ACTIVE:
			_finish()
		return false
	# Prefer the latest victory on a tie. A warning locks both values.
	if rank >= _best_rank:
		_best_rank = rank
		_best_kind = kind
	return true

func _finish() -> void:
	call_state = Call.DONE
	remaining = 0.0

# Inputs are sampled by the host. Both counts include BM-09. Hits are new impacts
# on the relay during a visible warning, not a cumulative count.
func step(dt: float, hp_percent: float, bosses: int, enemies: int, safe_entry: bool,
		hits := 0, paused := false, grounded := true) -> void:
	if paused or dt < 0.0:
		return
	if hp_percent <= 30.0:
		phase = Phase.III
		_finish()
		return
	if hp_percent <= 65.0 and phase == Phase.I:
		phase = Phase.II
	if grounded and call_state == Call.READY and phase == Phase.II and hp_percent <= 50.0 and _best_rank > 0:
		call_state = Call.WARNING
		call_kind = _best_kind
		call_rank = mini(_best_rank, 2)
		remaining = WARNING_TIME
	elif call_state == Call.WARNING:
		relay_hits += maxi(hits, 0)
		if relay_hits >= 2:
			_finish()
			return
	if call_state != Call.WARNING and call_state != Call.ACTIVE:
		return
	remaining -= dt
	if remaining > 1e-8:
		return
	if call_state == Call.WARNING and safe_entry and bosses < BOSS_LIMIT and enemies < ENEMY_LIMIT:
		# Carry excess time forward. A large step can consume both windows.
		remaining += ASSIST_TIME
		if remaining > 1e-8:
			call_state = Call.ACTIVE
			return
	_finish()
