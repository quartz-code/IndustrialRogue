extends RefCounted

# Advance the real mounting tween including its confirmation callback.
static func complete(game) -> void:
	if game.assembly.busy():
		game.assembly.animation.custom_step(.72)
	if game.hood_busy:
		game.hood_motion.custom_step(.72)
	if game.lift.busy():
		game.lift.motion.custom_step(.72)

static func use(game,index:int) -> void:
	game.interact(index)
	complete(game)

static func store(game) -> void:
	game.put_back()
	complete(game)
