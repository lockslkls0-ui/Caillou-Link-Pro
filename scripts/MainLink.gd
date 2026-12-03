extends Node2D

const ReseauScript = preload("res://scripts/ReseauVoixLink.gd")
const CarteGPU = preload("res://monde/MaillageCarteGPU.gd")
const ReseauGPU = preload("res://monde/MaillageReseauGPU.gd")
const RoutageScript = preload("res://monde/RoutageNC.gd")
var routage; var chemin_nav := PoolVector2Array()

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
var segs_recifs := Array()
var alerte_recif := false
var bip_player : AudioStreamPlayer
var _t_recif := 0.0

func _gps_vers_jeu(lat : float, lon : float) -> Vector2:
	return Vector2((lon - 166.4410) * 1650000.0 * cos(deg2rad(-22.3015)), -(lat - (-22.3415)) * 1650000.0)

func _ready():
	z_index = 20
	Engine.target_fps = 30
	cam = Camera2D.new(); cam.current = true; cam.zoom = Vector2(180.0, 180.0); add_child(cam)
	cam.position = _gps_vers_jeu(ma_lat, ma_lon)
	VisualServer.set_default_clear_color(Color(0.05, 0.24, 0.48))
	CarteGPU.construire_mesh(self)
	ReseauGPU.construire_reseau(self) # z_index = 3 / z_index = 4
	_charger_cret_recifs() # z_index = 1 / z_index = 2
	_charger_annuaire_leger()
	routage = RoutageScript.new(); add_child(routage); routage.construire_graphe()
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
					segs_recifs.append([Vector2(sx1, sy1), Vector2(sx2, sy2)])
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
	if OS.get_name() == "Android":
		if OS.has_method("request_permissions"):
			OS.request_permissions()
		for s_name in ["GodotGPS", "LocationPlugin", "AndroidLocation", "GPS"]:
			if Engine.has_singleton(s_name):
				var gps = Engine.get_singleton(s_name)
				var loc = gps.get_location() if gps.has_method("get_location") else gps.get_last_known_location()
				if typeof(loc) == TYPE_DICTIONARY and float(loc.get("lat", loc.get("latitude", 0.0))) != 0.0:
					ma_lat = float(loc.get("lat", loc.get("latitude")))
					ma_lon = float(loc.get("lon", loc.get("longitude")))
					ok_geo = true; break
	if not ok_geo and OS.get_name() == "X11":
		var out_hw := []
		var cmd_hw := "BIN=$(find /usr/lib* -name where-am-i 2>/dev/null | head -n 1); [ -n \"$BIN\" ] && timeout 3 \"$BIN\" -t 2 2>/dev/null || gpspipe -w -n 4 2>/dev/null || mmcli -m any --location-get 2>/dev/null"
		if OS.execute("bash", ["-c", cmd_hw], true, out_hw) == 0 and out_hw.size() > 0:
			var rx_la := RegEx.new(); rx_la.compile("Latitude:\\s*([-\\d.]+)")
			var rx_lo := RegEx.new(); rx_lo.compile("Longitude:\\s*([-\\d.]+)")
			var m_la := rx_la.search(str(out_hw[0])); var m_lo := rx_lo.search(str(out_hw[0]))
			if m_la != null and m_lo != null:
				ma_lat = float(m_la.get_string(1)); ma_lon = float(m_lo.get_string(1)); ok_geo = true
	if not ok_geo:
		var f_pos = File.new()
		if f_pos.open("user://ma_pos.json", File.READ) == OK:
			var jp = parse_json(f_pos.get_as_text()); f_pos.close()
			if typeof(jp) == TYPE_DICTIONARY and float(jp.get("lat", 0.0)) != 0.0:
				ma_lat = float(jp["lat"]); ma_lon = float(jp["lon"]); ok_geo = true
	if not ok_geo:
		var out_g := []
		var py_cmd := "import urllib.request,json; d=json.loads(urllib.request.urlopen('http://ip-api.com/json',timeout=3).read()); print(str(d.get('lat',0))+','+str(d.get('lon',0)))"
		var code := OS.execute("python3", ["-c", py_cmd], true, out_g)
		if code == 0 and out_g.size() > 0:
			var pts := str(out_g[0]).strip_edges().split(",")
			if pts.size() == 2 and float(pts[0]) != 0.0:
				ma_lat = float(pts[0]); ma_lon = float(pts[1]); ok_geo = true
	var p_moi := _gps_vers_jeu(ma_lat, ma_lon)
	positions_pairs["MOI (Position Reelle)"] = {"pos": p_moi, "sos": false}
	if p_moi.x > -550000.0 and p_moi.x < 350000.0 and p_moi.y > -450000.0 and p_moi.y < 150000.0:
		cam.position = p_moi
	cam.zoom = Vector2(180.0, 180.0)
	update()

func _trouver_lieu_proche(pos : Vector2) -> String:
	var topo_nom := ""; var d_topo := 1e18
	for t in topos_liste:
		var pt := _gps_vers_jeu(float(t.get("lat", 0)), float(t.get("lon", 0)))
		var d2 := pos.distance_squared_to(pt)
		if d2 < d_topo: d_topo = d2; topo_nom = str(t.get("nom", ""))
	var poi_nom := ""; var d_poi := 22500.0
	for p in pois_liste:
		var nm := str(p.get("nom", ""))
		if nm == "" or nm.to_lower() == "station-service": continue
		var pp := Vector2(float(p.get("x", 0)), float(p.get("y", 0)))
		var d := pos.distance_squared_to(pp)
		if d < d_poi: d_poi = d; poi_nom = nm
	var lat_c := -22.3415 - (pos.y / 1650000.0)
	var lon_c := 166.4410 + (pos.x / (1650000.0 * cos(deg2rad(-22.3015))))
	var g_s := " (" + str(stepify(lat_c, 0.0001)) + ", " + str(stepify(lon_c, 0.0001)) + ")"
	if topo_nom != "" and poi_nom != "": return topo_nom + " — " + poi_nom + g_s
	if topo_nom != "": return topo_nom + g_s
	return "Nouvelle-Calédonie" + g_s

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
	var b_cap := Button.new(); b_cap.text = "✖ Cap"; b_cap.rect_position = Vector2(560, 140); b_cap.rect_size = Vector2(95, 42); b_cap.modulate = Color(1.0, 0.55, 0.2); b_cap.connect("pressed", self, "_effacer_cap"); ui.add_child(b_cap)
	var sc := ScrollContainer.new(); sc.rect_position = Vector2(14, 92); sc.rect_size = Vector2(538, 150); ui.add_child(sc)
	box_msgs = VBoxContainer.new(); sc.add_child(box_msgs)
	inp_txt = LineEdit.new(); inp_txt.placeholder_text = "Message..."; inp_txt.rect_position = Vector2(14, 250); inp_txt.rect_size = Vector2(305, 48); ui.add_child(inp_txt)
	var b_env := Button.new(); b_env.text = "Envoyer"; b_env.rect_position = Vector2(325, 250); b_env.rect_size = Vector2(105, 48); b_env.connect("pressed", self, "_envoyer"); ui.add_child(b_env)
	var b_ptt := Button.new(); b_ptt.text = "🎙️ PARLER"; b_ptt.rect_position = Vector2(436, 250); b_ptt.rect_size = Vector2(116, 48); b_ptt.modulate = Color(0.2, 0.85, 0.45)
	b_ptt.connect("button_down", self, "_ptt", Array([true])); b_ptt.connect("button_up", self, "_ptt", Array([false])); ui.add_child(b_ptt)

	var postit := Panel.new(); postit.rect_position = Vector2(665, 92); postit.rect_size = Vector2(260, 72); postit.modulate = Color(1.0, 0.96, 0.72, 0.95); ui.add_child(postit)
	var postit_lbl := Label.new(); postit_lbl.rect_position = Vector2(8, 6); postit_lbl.add_color_override("font_color", Color(0.1, 0.1, 0.1)); postit_lbl.text = "📌 CAILLOU LINK PRO\nShift+Clic: Ma pos | Clic droit: Cap\n📍 Lieux: Chercher un point"; postit.add_child(postit_lbl)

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
			var pt_t := _gps_vers_jeu(float(t.get("lat", -22.27)), float(t.get("lon", 166.44)))
			bt.connect("pressed", self, "_aller_vers", Array([pt_t, nmt]))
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
	sos_actif = not sos_actif; btn_sos.text = "🚨 SOS ACTIF !" if sos_actif else "✅ FIN D'ALERTE"; btn_sos.modulate = Color(1,0.1,0.1) if sos_actif else Color(0.15,0.95,0.35); positions_pairs["🚨 SOS " + net.mon_nom] = {"pos": _gps_vers_jeu(ma_lat, ma_lon), "sos": sos_actif}; update()
	var gps_s := str(stepify(ma_lat, 0.0001)) + ", " + str(stepify(ma_lon, 0.0001)); var p_sos := _gps_vers_jeu(ma_lat, ma_lon); if sos_actif: cam.position = p_sos; cam.zoom = Vector2(18.0, 18.0)
	net.envoyer_message("TOUS", ("🚨 ALERTE SOS — GPS: " + gps_s) if sos_actif else ("✅ FIN D'ALERTE SOS (" + gps_s + ")"), sos_actif, ma_lat, ma_lon)

func _envoyer():
	if inp_txt.text.strip_edges() == "": return
	net.envoyer_message(opt_cible.get_item_text(opt_cible.selected), inp_txt.text.strip_edges(), false, ma_lat, ma_lon); inp_txt.text = ""

func _input(event):
	if event is InputEventMouseButton:
		if event.button_index == BUTTON_LEFT:
			if event.pressed and event.shift:
				var p_cal : Vector2 = cam.position + (event.position - get_viewport().size * 0.5) * cam.zoom
				ma_lat = -22.3415 - (p_cal.y / 1650000.0)
				ma_lon = 166.4410 + (p_cal.x / (1650000.0 * cos(deg2rad(-22.3015))))
				positions_pairs["MOI (Position Reelle)"] = {"pos": p_cal, "sos": false}
				var f_save = File.new()
				if f_save.open("user://ma_pos.json", File.WRITE) == OK:
					f_save.store_string(to_json({"lat": ma_lat, "lon": ma_lon})); f_save.close()
				if nav_active: chemin_nav = routage.calculer_itineraire(p_cal, cible_nav)
				update()
			else:
				drag = event.pressed
		if event.button_index == BUTTON_RIGHT and event.pressed:
			cible_nav = cam.position + (event.position - get_viewport().size * 0.5) * cam.zoom; nom_cible_nav = _trouver_lieu_proche(cible_nav) + " [" + str(int(cible_nav.x)) + "," + str(int(cible_nav.y)) + "]"; var p_ori := _gps_vers_jeu(ma_lat, ma_lon)
			var ch : PoolVector2Array = routage.calculer_itineraire(p_ori, cible_nav)
			var l_tot := 0.0
			for idx_c in range(ch.size() - 1): l_tot += ch[idx_c].distance_to(ch[idx_c + 1])
			chemin_nav = ch if (ch.size() >= 2 and l_tot <= p_ori.distance_to(cible_nav) * 2.2) else PoolVector2Array([p_ori, cible_nav])
			nav_active = true; update()
		if event.button_index == BUTTON_WHEEL_UP and event.pressed: _zoom(0.8)
		if event.button_index == BUTTON_WHEEL_DOWN and event.pressed: _zoom(1.25)
	if event is InputEventMouseMotion and drag: cam.position -= event.relative * cam.zoom.x; _maj_carte()

var _nb_m := 0
var _derniere_cam := Vector2(999999, 999999); var _dernier_z := -1.0
func _effacer_cap():
	nav_active = false; chemin_nav = PoolVector2Array(); update()

func _bip_alarme():
	if bip_player == null:
		bip_player = AudioStreamPlayer.new()
		var gen := AudioStreamGenerator.new(); gen.mix_rate = 16000.0; gen.buffer_length = 0.15
		bip_player.stream = gen; add_child(bip_player)
	bip_player.play()
	var pb = bip_player.get_stream_playback()
	if pb != null:
		for i in range(min(pb.get_frames_available(), 1800)):
			var s := sin(float(i) * TAU * 880.0 / 16000.0) * 0.45
			pb.push_frame(Vector2(s, s))

func _verifier_recifs(p_moi : Vector2):
	alerte_recif = false
	for seg in segs_recifs:
		var d := Geometry.get_closest_point_to_segment_2d(p_moi, seg[0], seg[1]).distance_to(p_moi)
		if d < 2475.0:
			alerte_recif = true; _bip_alarme(); break

func _process(_d):
	_t_recif += _d
	if _t_recif >= 1.5:
		_t_recif = 0.0
		_verifier_recifs(_gps_vers_jeu(ma_lat, ma_lon))
	if not net.en_train_de_parler:
		var nav_info := (" | " + _cap_et_distance(_gps_vers_jeu(ma_lat, ma_lon), cible_nav) + " -> " + nom_cible_nav) if nav_active else ""
		lbl_statut.text = ("🚨🚨 ALERTE SOS ACTIVE — POSITION : " + str(stepify(ma_lat, 0.0001)) + ", " + str(stepify(ma_lon, 0.0001)) + " 🚨🚨") if sos_actif else (("⚠️ RÉCIF < 150m ! | " if alerte_recif else "") + net.mode_reseau + " | " + _calcul_maree_nc() + nav_info); lbl_statut.add_color_override("font_color", Color(1, 0.2, 0.2) if sos_actif else Color(1, 1, 1))
	var sel_act = opt_cible.get_item_text(opt_cible.selected) if opt_cible.get_item_count() > 0 else "TOUS"
	var nb_attendu = 1 + net.pairs.size()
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
	if nav_active:
		var p_dep := _gps_vers_jeu(ma_lat, ma_lon)
		if chemin_nav.size() >= 2: draw_polyline(chemin_nav, Color(1.0, 0.65, 0.05, 0.98), max(3.0, 5.0 * cam.zoom.x * 0.15))
		else: draw_line(p_dep, cible_nav, Color(1.0, 0.65, 0.05, 0.98), max(3.0, 5.0 * cam.zoom.x * 0.15))
		draw_circle(cible_nav, max(2.0, 6.0 * cam.zoom.x * 0.12), Color(1.0, 0.55, 0.1))
	if cam.zoom.x < 15.0:
		var rp : float = max(1.5, 4.0 * cam.zoom.x * 0.2)
		for poi in pois_liste:
			var pp := Vector2(float(poi.get("x", 0)), float(poi.get("y", 0)))
			if pp.distance_squared_to(cam.position) < 36000000.0: draw_circle(pp, rp, Color(1.0, 0.85, 0.15))
	var r : float = max(1.5, 8.0 * cam.zoom.x * 0.12)
	for nom in positions_pairs.keys():
		var inf = positions_pairs.get(nom); var p : Vector2 = inf.get("pos")
		if inf.get("sos", false): draw_circle(p, r * 3.2, Color(1, 0.05, 0.05, 0.45)); draw_circle(p, r * 1.5, Color(1, 0.05, 0.05))
		if not inf.get("sos", false): draw_circle(p, r, Color(0.15, 0.90, 0.35))
		draw_line(p - Vector2(r * 2.0, 0), p + Vector2(r * 2.0, 0), Color.white, max(1.0, r * 0.25))
		draw_line(p - Vector2(0, r * 2.0), p + Vector2(0, r * 2.0), Color.white, max(1.0, r * 0.25))
