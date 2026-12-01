extends Node2D

var g_recifs := {}; var g_terre := {}; var g_relief := {}; var g_forets := {}; var g_lacs := {}
var g_rivs := {}; var g_routes := {}; var g_bats := {}; var g_arbres := {}
var pois := Array(); var toponymes := Array()

func cl(x : float, y : float, t : float = 12000.0) -> String:
	return str(int(floor(x / t))) + "_" + str(int(floor(y / t)))

func ins(g : Dictionary, k : String, v):
	if not g.has(k): g[k] = Array()
	g[k].append(v)

func _lire_json(chemin : String):
	var f = File.new()
	if f.open(chemin, File.READ) != OK: return {}
	var j = JSON.parse(f.get_as_text()); f.close()
	return j.result if (j.error == OK and typeof(j.result) == TYPE_DICTIONARY) else {}

func _charger_tris(grille : Dictionary, liste : Array, def_code : int):
	for t in liste:
		var a := Array(t)
		if a.size() < 8: continue
		var cx : float = a.pop_front(); var cy : float = a.pop_front()
		var p0 := Vector2(a.pop_front(), a.pop_front()); var p1 := Vector2(a.pop_front(), a.pop_front()); var p2 := Vector2(a.pop_front(), a.pop_front())
		if abs((p1 - p0).cross(p2 - p0)) <= 100.0: continue
		var cd : int = int(a.pop_front()) if a.size() > 0 else def_code
		var it := [p0, p1, p2, cd]
		ins(grille, cl(cx, cy), it); ins(grille, cl(p0.x, p0.y), it); ins(grille, cl(p1.x, p1.y), it); ins(grille, cl(p2.x, p2.y), it)

func charger_tout():
	var p_ter := "res://SAVE_CARTE_PARFAITE_SCELLEE/terrain_scelle_rapide_MASTER.json"
	if not File.new().file_exists(p_ter): p_ter = "res://terrain_scelle_rapide.json"
	_charger_tris(g_terre, _lire_json(p_ter).get("tris", []), 1)
	_charger_tris(g_recifs, _lire_json("res://recifs_nc.json").get("recifs", []), 1)
	_charger_tris(g_relief, _lire_json("res://relief_nc_couches.json").get("relief", []), 1)
	_charger_tris(g_lacs, _lire_json("res://lacs_nc.json").get("eau_tris", []), 1)
	var d_fa = _lire_json("res://forets_et_arbres_nc.json")
	_charger_tris(g_forets, d_fa.get("forets_tris", []), 1)
	for ar in d_fa.get("arbres", []):
		var a := Array(ar); if a.size() < 3: continue
		var ap := Vector2(a.pop_front(), a.pop_front()); var ry : float = a.pop_front()
		ins(g_arbres, cl(ap.x, ap.y, 6000.0), [ap, ry])
	var d_cc = _lire_json("res://couches_completes_nc.json")
	for r in d_cc.get("routes", []):
		var a := Array(r); if a.size() < 5: continue
		var pa := Vector2(a.pop_front(), a.pop_front()); var pb := Vector2(a.pop_front(), a.pop_front()); var lg : float = a.pop_front()
		var it := [pa, pb, lg]
		ins(g_routes, cl(pa.x, pa.y), it); ins(g_routes, cl(pb.x, pb.y), it)
	for b in d_cc.get("bats", []):
		var a := Array(b); if a.size() < 4: continue
		var cb := Vector2(a.pop_front(), a.pop_front()); var dm := Vector2(a.pop_front(), a.pop_front())
		ins(g_bats, cl(cb.x, cb.y), [cb, dm])
	for rv in _lire_json("res://rivieres_et_sommets_nc.json").get("rivieres", []):
		var a := Array(rv); if a.size() < 5: continue
		var pa := Vector2(a.pop_front(), a.pop_front()); var pb := Vector2(a.pop_front(), a.pop_front()); var lg : float = a.pop_front()
		var it := [pa, pb, lg]
		ins(g_rivs, cl(pa.x, pa.y), it); ins(g_rivs, cl(pb.x, pb.y), it)
	for p in _lire_json("res://pois_nc.json").get("pois", []):
		pois.append([Vector2(float(p.get("x", 0)), float(p.get("y", 0))), str(p.get("cat", "")), str(p.get("nom", ""))])
	for t in _lire_json("res://nc_toponymes.json").get("toponymes", []):
		var lat := float(t.get("lat", -22.27)); var lon := float(t.get("lon", 166.44))
		var pos := Vector2((lon - 166.4410) * 16500000.0 * cos(deg2rad(-22.3015)), -(lat + 22.3015) * 16500000.0)
		toponymes.append({"nom": str(t.get("nom", "")), "cat": str(t.get("cat", "")), "pos": pos})
