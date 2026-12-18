extends RefCounted

# Keep the adapter name supplied by the OS, including virtual interfaces.
static func list(interfaces:Array) -> Array[Dictionary]:
	var choices:Array[Dictionary]=[]
	var seen:={}
	for adapter:Dictionary in interfaces:
		var name:=str(adapter.get("friendly","")).strip_edges()
		if name.is_empty(): name=str(adapter.get("name","Сеть"))
		for ip:String in adapter.addresses:
			if not ip.is_valid_ip_address() or ":" in ip or ip.begins_with("127.") or ip=="0.0.0.0" or seen.has(ip): continue
			seen[ip]=true
			choices.append({ip=ip,label=name})
	choices.append({ip="127.0.0.1",label="localhost  •  Только этот ПК"})
	return choices
