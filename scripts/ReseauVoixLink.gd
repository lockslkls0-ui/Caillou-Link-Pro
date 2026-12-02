extends Node

const PORT_DATA := 8920
const PORT_VOIX := 8921

var udp_data := PacketPeerUDP.new()
var udp_voix := PacketPeerUDP.new()
var pairs := Dictionary()
var messages := Array()
var vus := Dictionary()
var file_attente := Array()
var numero_secours_nc := "+687000000"
var mode_reseau := "Analyse..."
var est_passerelle := false
var mon_nom := "Mobile-NC"
var _t_ping := 0.0

var capture : AudioEffectCapture
var lecteur_voix : AudioStreamPlayer
var gen_voix : AudioStreamGeneratorPlayback
var en_train_de_parler := false
var _audio_pret := false

func _ready():
	mon_nom = "NC-" + str(OS.get_unique_id().hash() % 900 + 100)
	udp_data.listen(PORT_DATA)
	udp_voix.listen(PORT_VOIX)
	_charger_outbox()
	# Audio initialise au premier appui PTT
	_charger_outbox()
	_detecter_entonnoir()

func _init_audio():
	var idx := AudioServer.get_bus_index("Master")
	var rec_bus := AudioServer.get_bus_count()
	AudioServer.add_bus(rec_bus)
	AudioServer.set_bus_name(rec_bus, "MicroPTT")
	AudioServer.set_bus_mute(rec_bus, true)
	capture = AudioEffectCapture.new()
	AudioServer.add_bus_effect(rec_bus, capture)
	var mic := AudioStreamPlayer.new()
	mic.stream = AudioStreamMicrophone.new()
	mic.bus = "MicroPTT"
	add_child(mic); mic.play()

	lecteur_voix = AudioStreamPlayer.new()
	var st := AudioStreamGenerator.new()
	st.mix_rate = 16000.0; st.buffer_length = 0.25
	lecteur_voix.stream = st
	add_child(lecteur_voix); lecteur_voix.play()
	gen_voix = lecteur_voix.get_stream_playback()

func _detecter_entonnoir():
	var has_lan := false
	for ip in IP.get_local_addresses():
		var s := str(ip)
		if "." in s and not s.begins_with("127."):
			has_lan = true
	var sim_ok := false
	if OS.has_method("get_granted_permissions"):
		for p in OS.get_granted_permissions():
			if "PHONE" in str(p) or "SMS" in str(p): sim_ok = true
	if sim_ok and has_lan:
		est_passerelle = true
		mode_reseau = "🌐 PASSERELLE SIM + LOCAL (Relais Actif)"
	elif has_lan:
		est_passerelle = false
		mode_reseau = "📡 MESH DIRECT SANS SIM (WiFi/Hotspot)"
	else:
		est_passerelle = false
		mode_reseau = "🔋 MODE HORS-LIGNE PUR (File d'attente)"

func _diffuser_paquet(pkt : Dictionary, port : int):
	var raw := to_json(pkt).to_utf8()
	udp_data.set_broadcast_enabled(true)
	udp_data.set_dest_address("255.255.255.255", port)
	udp_data.put_packet(raw)
	for ip in pairs.keys():
		if str(ip).count(".") != 3: continue
		udp_data.set_dest_address(str(ip), port)
		udp_data.put_packet(raw)

func envoyer_message(cible : String, texte : String, sos : bool, lat : float, lon : float):
	var mid := str(OS.get_unix_time()) + "_" + str(randi() % 99999)
	var pkt := Dictionary()
	pkt["t"] = "MSG"; pkt["id"] = mid; pkt["src"] = mon_nom; pkt["dst"] = cible
	pkt["txt"] = texte; pkt["sos"] = sos; pkt["lat"] = lat; pkt["lon"] = lon; pkt["ttl"] = 6
	_traiter_message(pkt)
	if pkt.get("t") == "SOS":
		_relayer_sms_nc(str(pkt.get("txt", "")))
	if pairs.empty() and "HORS-LIGNE" in mode_reseau:
		file_attente.append(pkt)
		_sauver_outbox()
	else:
		_diffuser_paquet(pkt, PORT_DATA)

func _traiter_message(pkt : Dictionary):
	var mid := str(pkt.get("id", ""))
	if mid == "" or vus.has(mid): return
	vus[mid] = true
	messages.append(pkt)
	if messages.size() > 150: messages.pop_front()
	var ttl := int(pkt.get("ttl", 0))
	if ttl > 1:
		pkt["ttl"] = ttl - 1
		_diffuser_paquet(pkt, PORT_DATA)

func _process(delta):
	_t_ping += delta
	if _t_ping >= 2.0:
		_t_ping = 0.0
		_detecter_entonnoir()
		var ping := Dictionary()
		ping["t"] = "PING"; ping["nom"] = mon_nom; ping["gw"] = est_passerelle
		_diffuser_paquet(ping, PORT_DATA)

	while udp_data.get_available_packet_count() > 0:
		var ip_src := udp_data.get_packet_ip()
		var txt := udp_data.get_packet().get_string_from_utf8()
		var d = parse_json(txt)
		if typeof(d) == TYPE_DICTIONARY:
			if d.get("t") == "PING":
				pairs[ip_src] = {"nom": str(d.get("nom", ip_src)), "gw": bool(d.get("gw", false)), "vu": OS.get_unix_time()}
				_vider_outbox()
			elif d.get("t") == "MSG":
				_traiter_message(d)

	if en_train_de_parler and capture != null:
		var frames := capture.get_frames_available()
		if frames >= 256:
			var buf := capture.get_buffer(min(frames, 512))
			var bytes := PoolByteArray()
			for v in buf:
				var s := int(clamp((v.x + v.y) * 0.5 * 32767.0, -32768.0, 32767.0))
				bytes.append(s & 255); bytes.append((s >> 8) & 255)
			udp_voix.set_broadcast_enabled(true)
			udp_voix.set_dest_address("255.255.255.255", PORT_VOIX)
			udp_voix.put_packet(bytes)

	while udp_voix.get_available_packet_count() > 0:
		var raw_v := udp_voix.get_packet()
		if not en_train_de_parler and gen_voix != null:
			var i := 0
			while i + 1 < raw_v.size():
				var val := raw_v[i] | (raw_v[i + 1] << 8)
				if val >= 32768: val -= 65536
				var f_val := float(val) / 32768.0
				gen_voix.push_frame(Vector2(f_val, f_val))
				i += 2


func _sauver_outbox():
	var f = File.new()
	if f.open("user://outbox.json", File.WRITE) == OK:
		f.store_string(to_json(file_attente))
		f.close()

func _charger_outbox():
	var f = File.new()
	if f.open("user://outbox.json", File.READ) == OK:
		var res = parse_json(f.get_as_text())
		f.close()
		if typeof(res) == TYPE_ARRAY:
			file_attente = res

func _vider_outbox():
	if file_attente.empty(): return
	for pkt in file_attente:
		_diffuser_paquet(pkt, PORT_DATA)
	file_attente.clear()
	_sauver_outbox()


func _relayer_sms_nc(msg_sos : String):
	if OS.get_name() == "Android":
		var corps := msg_sos.percent_encode()
		OS.shell_open("sms:" + numero_secours_nc + "?body=" + corps)
