extends RefCounted

# Wall time of synchronous draws only, without PNG encoding or the test clock.
static func measure(tree:SceneTree,label:String) -> void:
	var times:Array[float]=[]
	var lights:=0
	for lamp in tree.root.find_children("*","Light3D",true,false):
		if lamp.is_visible_in_tree(): lights+=1
	for i in 23:
		var start:=Time.get_ticks_usec()
		RenderingServer.force_draw()
		if i>=3: times.append((Time.get_ticks_usec()-start)*.001)
	times.sort()
	print("BENCH ",label," nodes=",tree.get_node_count()," lights=",lights,
		" calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		" primitives=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		" objects=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		" bytes=",OS.get_static_memory_usage()," median_ms=",(times[9]+times[10])*.5," p95_ms=",times[18])
