extends Node

var grille := {}
var adj := {}

func _cle(v : Vector2) -> String:
	return str(int(round(v.x))) + "_" + str(int(round(v.y)))

func _cell(v : Vector2) -> String:
	return str(int(floor(v.x / 5000.0))) + "_" + str(int(floor(v.y / 5000.0)))

func construire_graphe():
	var f = File.new()
	if f.open("res://couches_completes_nc.json", File.READ) != OK: return
	var d = parse_json(f.get_as_text()); f.close()
	if typeof(d) != TYPE_DICTIONARY or not d.has("routes"): return
	for r in d["routes"]:
		if typeof(r) != TYPE_ARRAY or r.size() < 4: continue
		var pa := Vector2(float(r[0]), float(r[1]))
		var pb := Vector2(float(r[2]), float(r[3]))
		var ka := _cle(pa); var kb := _cle(pb)
		if ka == kb: continue
		var ca := _cell(pa)
		if not grille.has(ca): grille[ca] = []
		grille[ca].append([ka, pa])
		var dist := pa.distance_to(pb)
		if not adj.has(ka): adj[ka] = []
		if not adj.has(kb): adj[kb] = []
		adj[ka].append([kb, pb, dist])
		adj[kb].append([ka, pa, dist])

func _noeud_proche(p : Vector2) -> Array:
	var best := p; var bk := ""; var dmin := 1e18
	var gx := int(floor(p.x / 5000.0)); var gy := int(floor(p.y / 5000.0))
	for dx in range(-3, 4):
		for dy in range(-3, 4):
			for item in grille.get(str(gx + dx) + "_" + str(gy + dy), []):
				var d := p.distance_squared_to(item[1])
				if d < dmin: dmin = d; bk = item[0]; best = item[1]
	return [bk, best]

func calculer_itineraire(dep : Vector2, arr : Vector2) -> PoolVector2Array:
	var res := PoolVector2Array([dep])
	var nd := _noeud_proche(dep); var na := _noeud_proche(arr)
	var k_start : String = nd[0]; var k_goal : String = na[0]
	if k_start == "" or k_goal == "" or k_start == k_goal or dep.distance_to(arr) > 35000.0:
		res.append(arr); return res
	var p_goal : Vector2 = na[1]
	var open := [k_start]; var came := {}; var g := {k_start: 0.0}
	var pos_map := {k_start: nd[1], k_goal: p_goal}
	var iters := 0
	while open.size() > 0 and iters < 2500:
		iters += 1
		var cur : String = open[0]; var f_best : float = g[cur] + pos_map[cur].distance_to(p_goal) * 1.1
		for k in open:
			var fk : float = g[k] + pos_map[k].distance_to(p_goal) * 1.1
			if fk < f_best: f_best = fk; cur = k
		if cur == k_goal:
			var chemin := [arr]
			var c := cur
			while came.has(c):
				chemin.append(pos_map[c]); c = came[c]
			chemin.append(nd[1]); chemin.append(dep)
			chemin.invert()
			return PoolVector2Array(chemin)
		open.erase(cur)
		for edge in adj.get(cur, []):
			var nxt : String = edge[0]; var p_nxt : Vector2 = edge[1]; var w : float = edge[2]
			var tg : float = g[cur] + w
			if not g.has(nxt) or tg < g[nxt]:
				came[nxt] = cur; g[nxt] = tg; pos_map[nxt] = p_nxt
				if not open.has(nxt): open.append(nxt)
	res.append(arr); return res
