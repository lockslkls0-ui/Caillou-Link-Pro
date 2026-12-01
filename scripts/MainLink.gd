extends Node2D

const ReseauScript = preload("res://scripts/ReseauVoixLink.gd")
const CarteGPU = preload("res://monde/MaillageCarteGPU.gd")
const ReseauGPU = preload("res://monde/MaillageReseauGPU.gd")

var net
var cam : Camera2D
var sos_actif := false
var positions_pairs := Dictionary()
var pois_liste := Array()
var topos_liste := Array()
var cible_nav := Vector2.ZERO
var nom_cible_nav := ""
var nav_active := false
var ma_lat := -22.2758
var ma_lon := 166.4580
var lbl_statut : Label
var box_msgs : VBoxContainer
var inp_txt : LineEdit
var opt_cible : OptionButton
var btn_sos : Button
var panel_annuaire : Panel
var inp_recherche : LineEdit
var liste_annuaire : VBoxContainer
var drag := false

func _gps_vers_jeu(lat : float, lon : float) -> Vector2:
	return Vector2((lon - 166.4410) * 1650000.0 * cos(deg2rad(-22.3015)), -(lat - (-22.3015)) * 1650000.0)

func _ready():
	Engine.target_fps = 30
	cam = Camera2D.new(); cam.current = true; cam.zoom = Vector2(180.0, 180.0); add_child(cam)
	cam.position = Vector2(-1109123.9, -1277261.4)
	VisualServer.set_default_clear_color(Color(0.05, 0.24, 0.48))
	CarteGPU.construire_mesh(self)
	ReseauGPU.construire_reseau(self) # z_index = 3 / z_index = 4
	_charger_cret_recifs() # z_index = 1 / z_index = 2
	_charger_annuaire_leger()
	net = ReseauScript.new(); add_child(net)
	_creer_hud()
	_creer_annuaire_lieux()
	_localiser_pc_reel()

func _charger_cret_recifs():
	var fr = File.new()
	if fr.open("res://recifs_lignes_nc.json", File.READ) == OK:
		var dr = parse_json(fr.get_as_text()); fr.close()
		if typeof(dr) == TYPE_DICTIONARY and dr.has("lignes"):
			var st_r := SurfaceTool.new(); st_r.begin(Mesh.PRIMITIVE_LINES)
			var cr := Color(0.25, 0.98, 1.0, 0.95)
			for seg in dr.get("lignes"):
				if typeof(seg) == TYPE_ARRAY and seg.size() >= 4:
					var s := Array(seg)
					var sx1 := float(s.pop_front()); var sy1 := float(s.pop_front())
					var sx2 := float(s.pop_front()); var sy2 := float(s.pop_front())
					st_r.add_color(cr); st_r.add_vertex(Vector3(sx1, sy1, 0))
					st_r.add_color(cr); st_r.add_vertex(Vector3(sx2, sy2, 0))
			var mi_r := MeshInstance2D.new(); mi_r.mesh = st_r.commit(); mi_r.material = CanvasItemMaterial.new(); mi_r.z_index = 2; add_child(mi_r)

func _charger_annuaire_leger():
	var fp = File.new()
	if fp.open("res://pois_nc.json", File.READ) == OK:
		var d = parse_json(fp.get_as_text()); fp.close()
		if typeof(d) == TYPE_DICTIONARY and d.has("pois"): pois_liste = d.get("pois")
	var ft = File.new()
	if ft.open("res://nc_toponymes.json", File.READ) == OK:
		var dt = parse_json(ft.get_as_text()); ft.close()
		if typeof(dt) == TYPE_DICTIONARY and dt.has("toponymes"): topos_liste = dt.get("toponymes")


func _localiser_pc_reel():
	var ok_geo := false
	var out_g := []
	var code := OS.execute("python3", ["-c", "import urllib.request,json; d=json.loads(urllib.request.urlopen('https://ipinfo.io).read()); print(d.get('loc',''))"], true, out_g)
	if code == 0 and out_g.size() > 0:
		var pts := str(out_g[0]).strip_edges().split(",")
		if pts.size() == 2 and float(pts[0]) != 0.0:
			ma_lat = float(pts[0]); ma_lon = float(pts[1]); ok_geo = true
	var p_moi := _gps_vers_jeu(ma_lat, ma_lon)
	positions_pairs["MOI (Position Reelle)"] = {"pos": p_moi, "sos": false}
	cam.position = p_moi; cam.zoom = Vector2(2.5, 2.5)
	update()

func _trouver_lieu_proche(pos : Vector2) -> String:
	var meilleur := "Point Carte"; var d_min := 1e18
	for p in pois_liste:
		var pp := Vector2(float(p.get("x", 0)), float(p.get("y", 0)))
		var d := pos.distance_squared_to(pp)
		if d < d_min: d_min = d; meilleur = str(p.get("nom", ""))
	for t in topos_liste:
		var lat := float(t.get("lat", 0)); var lon := float(t.get("lon", 0))
		var pt := _gps_vers_jeu(lat, lon)
		var d2 := pos.distance_squared_to(pt)
		if d2 < d_min: d_min = d2; meilleur = str(t.get("nom", ""))
	return meilleur

func _calcul_maree_nc() -> String:
	var phase : float = fmod(float(OS.get_unix_time()), 44714.0) / 44714.0
	return ("🌊 Montante " if phase < 0.5 else "🏖️ Descendante ") + str(int(sin(phase * PI) * 100.0)) + "%"

func _cap_et_distance(p1 : Vector2, p2 : Vector2) -> String:
	var diff := p2 - p1; var dist_m := diff.length()
	var angle := fmod(rad2deg(atan2(diff.x, -diff.y)) + 360.0, 360.0)
	var d_str := str(int(dist_m)) + "m" if dist_m < 1000.0 else str(stepify(dist_m / 1000.0, 0.1)) + "km"
	return "🧭 " + str(int(angle)) + "° | " + d_str

func _creer_hud():
	var ui := CanvasLayer.new(); ui.layer = 10; add_child(ui)
	lbl_statut = Label.new(); lbl_statut.rect_position = Vector2(14, 10); ui.add_child(lbl_statut)
	opt_cible = OptionButton.new(); opt_cible.rect_position = Vector2(14, 38); opt_cible.rect_size = Vector2(180, 46); opt_cible.add_item("TOUS"); ui.add_child(opt_cible)
	btn_sos = Button.new(); btn_sos.text = "🆘 SOS OFF"; btn_sos.rect_position = Vector2(200, 38); btn_sos.rect_size = Vector2(125, 46); btn_sos.modulate = Color(0.95, 0.25, 0.25)
	btn_sos.connect("pressed", self, "_toggle_sos"); ui.add_child(btn_sos)
	var b_lieux := Button.new(); b_lieux.text = "📍 Lieux"; b_lieux.rect_position = Vector2(332, 38); b_lieux.rect_size = Vector2(95, 46); b_lieux.modulate = Color(0.95, 0.75, 0.15)
	b_lieux.connect("pressed", self, "_ouvrir_annuaire"); ui.add_child(b_lieux)
	var b_zp := Button.new(); b_zp.text = "🔍+"; b_zp.rect_position = Vector2(434, 38); b_zp.rect_size = Vector2(56, 46); b_zp.connect("pressed", self, "_zoom", Array([0.6])); ui.add_child(b_zp)
	var b_zm := Button.new(); b_zm.text = "🔭-"; b_zm.rect_position = Vector2(496, 38); b_zm.rect_size = Vector2(56, 46); b_zm.connect("pressed", self, "_zoom", Array([1.6])); ui.add_child(b_zm)
	var b_moi := Button.new(); b_moi.text = "🎯 Moi"; b_moi.rect_position = Vector2(560, 92); b_moi.rect_size = Vector2(95, 42); b_moi.modulate = Color(0.25, 0.85, 1.0); b_moi.connect("pressed", self, "_localiser_pc_reel"); ui.add_child(b_moi)
	var sc := ScrollContainer.new(); sc.rect_position = Vector2(14, 92); sc.rect_size = Vector2(538, 150); ui.add_child(sc)
	box_msgs = VBoxContainer.new(); sc.add_child(box_msgs)
	inp_txt = LineEdit.new(); inp_txt.placeholder_text = "Message..."; inp_txt.rect_position = Vector2(14, 250); inp_txt.rect_size = Vector2(305, 48); ui.add_child(inp_txt)
	var b_env := Button.new(); b_env.text = "Envoyer"; b_env.rect_position = Vector2(325, 250); b_env.rect_size = Vector2(105, 48); b_env.connect("pressed", self, "_envoyer"); ui.add_child(b_env)
	var b_ptt := Button.new(); b_ptt.text = "🎙️ PARLER"; b_ptt.rect_position = Vector2(436, 250); b_ptt.rect_size = Vector2(116, 48); b_ptt.modulate = Color(0.2, 0.85, 0.45)
	b_ptt.connect("button_down", self, "_ptt", Array([true])); b_ptt.connect("button_up", self, "_ptt", Array([false])); ui.add_child(b_ptt)

	var postit := Panel.new(); postit.rect_position = Vector2(565, 12); postit.rect_size = Vector2(260, 72); postit.modulate = Color(1.0, 0.96, 0.72, 0.95); ui.add_child(postit)
	var postit_lbl := Label.new(); postit_lbl.rect_position = Vector2(8, 6); postit_lbl.add_color_override("font_color", Color(0.1, 0.1, 0.1)); postit_lbl.text = "📌 CAILLOU LINK PRO\nMolette: Zoom | Clic droit: Cap\n📍 Lieux: Chercher un point"; postit.add_child(postit_lbl)

func _creer_annuaire_lieux():
	var ui2 := CanvasLayer.new(); ui2.layer = 15; add_child(ui2)
	panel_annuaire = Panel.new(); panel_annuaire.rect_position = Vector2(16, 92); panel_annuaire.rect_size = Vector2(536, 400); panel_annuaire.visible = false; ui2.add_child(panel_annuaire)
	inp_recherche = LineEdit.new(); inp_recherche.placeholder_text = "Magasin, dispensaire, quartier..."; inp_recherche.rect_position = Vector2(10, 10); inp_recherche.rect_size = Vector2(430, 42)
	inp_recherche.connect("text_changed", self, "_filtrer_annuaire"); panel_annuaire.add_child(inp_recherche)
	var b_f := Button.new(); b_f.text = "✖"; b_f.rect_position = Vector2(448, 10); b_f.rect_size = Vector2(76, 42); b_f.connect("pressed", self, "_ouvrir_annuaire"); panel_annuaire.add_child(b_f)
	var sc2 := ScrollContainer.new(); sc2.rect_position = Vector2(10, 60); sc2.rect_size = Vector2(514, 330); panel_annuaire.add_child(sc2)
	liste_annuaire = VBoxContainer.new(); sc2.add_child(liste_annuaire)

func _ouvrir_annuaire():
	panel_annuaire.visible = not panel_annuaire.visible
	if panel_annuaire.visible: _filtrer_annuaire(inp_recherche.text)

func _filtrer_annuaire(q : String):
	for c in liste_annuaire.get_children(): c.queue_free()
	var ql := q.strip_edges().to_lower(); var nb := 0
	for p in pois_liste:
		var nm := str(p.get("nom", "")); var ct := str(p.get("cat", ""))
		if ql == "" or ql in nm.to_lower() or ql in ct.to_lower():
			var b := Button.new(); b.text = "🏪 " + nm + " [" + ct + "]"
			b.connect("pressed", self, "_aller_vers", Array([Vector2(float(p.get("x", 0)), float(p.get("y", 0))), nm]))
			liste_annuaire.add_child(b); nb += 1
			if nb >= 35: break
	for t in topos_liste:
		if nb >= 55: break
		var nmt := str(t.get("nom", ""))
		if ql != "" and ql in nmt.to_lower():
			var bt := Button.new(); bt.text = "🗺️ " + nmt
			bt.connect("pressed", self, "_aller_vers", Array([Vector2(float(t.get("x", 0)), float(t.get("y", 0))), nmt]))
			liste_annuaire.add_child(bt); nb += 1

func _aller_vers(pos : Vector2, nom : String):
	cible_nav = pos; nom_cible_nav = nom; nav_active = true; cam.position = pos; cam.zoom = Vector2(1.5, 1.5); panel_annuaire.visible = false; _maj_carte()

func _maj_carte():
	update()

func _zoom(f : float):
	cam.zoom = Vector2(clamp(cam.zoom.x * f, 0.25, 1800.0), clamp(cam.zoom.y * f, 0.25, 1800.0))
	_maj_carte()

func _ptt(on : bool):
	if on and not net._audio_pret:
		net._audio_pret = true
		net._init_audio()
	net.en_train_de_parler = on
	lbl_statut.text = "🎙️ ÉMISSION VOIX EN DIRECT..." if on else net.mode_reseau

func _toggle_sos():
	sos_actif = not sos_actif; btn_sos.text = "✅ STOP SOS" if sos_actif else "🆘 SOS OFF"
	net.envoyer_message("TOUS", "🆘 ALERTE SOS !" if sos_actif else "✅ FIN D'ALERTE SOS", sos_actif, ma_lat, ma_lon)

func _envoyer():
	if inp_txt.text.strip_edges() == "": return
	net.envoyer_message(opt_cible.get_item_text(opt_cible.selected), inp_txt.text.strip_edges(), false, ma_lat, ma_lon); inp_txt.text = ""

func _input(event):
	if event is InputEventMouseButton:
		if event.button_index == BUTTON_LEFT: drag = event.pressed
		if event.button_index == BUTTON_RIGHT and event.pressed:
			cible_nav = get_global_mouse_position(); nom_cible_nav = _trouver_lieu_proche(cible_nav); nav_active = true; update()
		if event.button_index == BUTTON_WHEEL_UP and event.pressed: _zoom(0.8)
		if event.button_index == BUTTON_WHEEL_DOWN and event.pressed: _zoom(1.25)
	if event is InputEventMouseMotion and drag: cam.position -= event.relative * cam.zoom.x; _maj_carte()

var _nb_m := 0
var _derniere_cam := Vector2(999999, 999999); var _dernier_z := -1.0
func _process(_d):
	if not net.en_train_de_parler:
		var nav_info := (" | " + _cap_et_distance(_gps_vers_jeu(ma_lat, ma_lon), cible_nav) + " -> " + nom_cible_nav) if nav_active else ""
		lbl_statut.text = net.mode_reseau + " | " + _calcul_maree_nc() + nav_info
	var sel_act := opt_cible.get_item_text(opt_cible.selected) if opt_cible.get_item_count() > 0 else "TOUS"
	var nb_attendu := 1 + net.pairs.size()
	if opt_cible.get_item_count() != nb_attendu:
		opt_cible.clear(); opt_cible.add_item("TOUS")
		for ip in net.pairs.keys():
			var nm_p := str(net.pairs[ip].get("nom", ip))
			opt_cible.add_item(nm_p)
		for idx_o in range(opt_cible.get_item_count()):
			if opt_cible.get_item_text(idx_o) == sel_act: opt_cible.select(idx_o)
	if net.messages.size() != _nb_m:
		_nb_m = net.messages.size()
		for c in box_msgs.get_children(): c.queue_free()
		for m in net.messages:
			var dst := str(m.get("dst", "TOUS")); var src := str(m.get("src", ""))
			if dst != "TOUS" and dst != net.mon_nom and src != net.mon_nom: continue
			var tag_p := "🔒 [PRIVÉ] " if dst != "TOUS" else "🌐 "
			var l := Label.new(); l.text = tag_p + src + " -> " + dst + " : " + str(m.get("txt", ""))
			if m.get("sos", false): l.add_color_override("font_color", Color(1, 0.3, 0.3))
			box_msgs.add_child(l)
			if m.get("lat") != null:
				var inf := Dictionary(); inf["pos"] = _gps_vers_jeu(float(m.get("lat")), float(m.get("lon"))); inf["sos"] = bool(m.get("sos", false))
				positions_pairs[m.get("src")] = inf
		update()

func _draw():
	z_index = 20
	if nav_active:
		var p_dep := _gps_vers_jeu(ma_lat, ma_lon)
		draw_line(p_dep, cible_nav, Color(1.0, 0.55, 0.1, 0.95), max(1.5, 3.0 * cam.zoom.x * 0.1))
		draw_circle(cible_nav, max(2.0, 6.0 * cam.zoom.x * 0.12), Color(1.0, 0.55, 0.1))
	if cam.zoom.x < 15.0:
		var rp : float = max(1.5, 4.0 * cam.zoom.x * 0.2)
		for poi in pois_liste:
			var pp := Vector2(float(poi.get("x", 0)), float(poi.get("y", 0)))
			if pp.distance_squared_to(cam.position) < 36000000.0: draw_circle(pp, rp, Color(1.0, 0.85, 0.15))
	var r : float = max(1.5, 8.0 * cam.zoom.x * 0.12)
	for nom in positions_pairs.keys():
		var inf = positions_pairs.get(nom); var p : Vector2 = inf.get("pos")
		draw_circle(p, r, Color(1, 0.2, 0.2) if inf.get("sos", false) else Color(0.2, 0.85, 1.0))
		draw_line(p - Vector2(r * 2.0, 0), p + Vector2(r * 2.0, 0), Color.white, max(1.0, r * 0.25))
		draw_line(p - Vector2(0, r * 2.0), p + Vector2(0, r * 2.0), Color.white, max(1.0, r * 0.25))
