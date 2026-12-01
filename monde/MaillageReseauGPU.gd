extends Node2D

var tuiles := Array()
var _t_vis := 0.0

static func _quad(st : SurfaceTool, pa : Vector2, pb : Vector2, demi : float, col : Color):
    var dir := (pb - pa)
    if dir.length_squared() < 36.0: return
    var n := Vector2(-dir.y, dir.x).normalized() * demi
    var v0 := Vector3(pa.x - n.x, pa.y - n.y, 0.0); var v1 := Vector3(pa.x + n.x, pa.y + n.y, 0.0)
    var v2 := Vector3(pb.x + n.x, pb.y + n.y, 0.0); var v3 := Vector3(pb.x - n.x, pb.y - n.y, 0.0)
    st.add_color(col); st.add_vertex(v0); st.add_color(col); st.add_vertex(v1); st.add_color(col); st.add_vertex(v2)
    st.add_color(col); st.add_vertex(v0); st.add_color(col); st.add_vertex(v2); st.add_color(col); st.add_vertex(v3)

func _process(delta):
    _t_vis += delta
    if _t_vis < 0.35: return
    _t_vis = 0.0
    var m = get_tree().get_root().get_node_or_null("MainLink")
    if m == null or m.get("cam") == null: return
    var pj : Vector2 = m.cam.position
    for t in tuiles:
        t["node"].visible = (t["centre"].distance_to(pj) < max(130000.0, 26000.0 * m.cam.zoom.x))

func construire_tuiles():
    var f = File.new()
    if f.open("res://triangulation/nc_reseau_arbres.bin", File.READ) != OK: return
    var nr : int = f.get_32(); var nb : int = f.get_32(); var nrv : int = f.get_32(); var _na : int = f.get_32()
    var sts_r := Dictionary(); var sts_b := Dictionary(); var centres := Dictionary()
    var PAS := 95000.0
    var c_rt := Color(0.18, 0.19, 0.22); var c_pi := Color(0.68, 0.44, 0.24); var c_riv := Color(0.14, 0.56, 0.88); var c_bl := Color(0.95, 0.95, 0.92, 0.88)
    for ir in range(nr):
        var pa := Vector2(f.get_float(), f.get_float()); var pb := Vector2(f.get_float(), f.get_float()); var lg : float = f.get_float()
        if lg <= 35.0 and ir % 2 != 0: continue
        var k := str(int(floor(pa.x / PAS))) + "_" + str(int(floor(pa.y / PAS)))
        if not sts_r.has(k):
            var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); sts_r[k] = st
            centres[k] = Vector2((floor(pa.x / PAS) + 0.5) * PAS, (floor(pa.y / PAS) + 0.5) * PAS)
        _quad(sts_r[k], pa, pb, 38.0 if lg > 35.0 else 16.0, c_rt if lg > 35.0 else c_pi)
        if lg >= 52.0:
            var dist_seg := pa.distance_to(pb)
            if dist_seg > 42.0:
                var dir_u := (pb - pa) / dist_seg
                var pos_d := 12.0
                while pos_d + 16.0 < dist_seg:
                    _quad(sts_r[k], pa + dir_u * pos_d, pa + dir_u * (pos_d + 16.0), 1.3, c_bl)
                    pos_d += 44.0
    var cols_t := Array(); cols_t.append(Color(0.82, 0.54, 0.40)); cols_t.append(Color(0.72, 0.76, 0.80)); cols_t.append(Color(0.32, 0.54, 0.74)); cols_t.append(Color(0.76, 0.36, 0.28))
    for ib in range(nb):
        var cb := Vector2(f.get_float(), f.get_float()); var dm := Vector2(f.get_float(), f.get_float())
        var k2 := str(int(floor(cb.x / PAS))) + "_" + str(int(floor(cb.y / PAS)))
        if not sts_b.has(k2):
            var stb := SurfaceTool.new(); stb.begin(Mesh.PRIMITIVE_TRIANGLES); sts_b[k2] = stb
            centres[k2] = Vector2((floor(cb.x / PAS) + 0.5) * PAS, (floor(cb.y / PAS) + 0.5) * PAS)
        var dy_b : float = max(dm.y, 4.0)
        _quad(sts_b[k2], Vector2(cb.x - dm.x, cb.y), Vector2(cb.x + dm.x, cb.y), dy_b, Color(0.34, 0.32, 0.30))
        _quad(sts_b[k2], Vector2(cb.x - dm.x - 2.0, cb.y - 7.0), Vector2(cb.x + dm.x - 2.0, cb.y - 7.0), dy_b, cols_t[ib % 4])
    for irv in range(nrv):
        var ra := Vector2(f.get_float(), f.get_float()); var rb := Vector2(f.get_float(), f.get_float()); var rlg : float = f.get_float()
        if irv % 2 != 0 and rlg < 60.0: continue
        var k3 := str(int(floor(ra.x / PAS))) + "_" + str(int(floor(ra.y / PAS)))
        if sts_r.has(k3): _quad(sts_r[k3], ra, rb, clamp(rlg * 0.35, 18.0, 55.0), c_riv)
    f.close()
    var mat := CanvasItemMaterial.new()
    for k_all in centres:
        var grp := Node2D.new(); add_child(grp)
        if sts_r.has(k_all):
            var mr := MeshInstance2D.new(); mr.mesh = sts_r[k_all].commit(); mr.material = mat; mr.z_index = 3; grp.add_child(mr)
        if sts_b.has(k_all):
            var mb := MeshInstance2D.new(); mb.mesh = sts_b[k_all].commit(); mb.material = mat; mb.z_index = 4; grp.add_child(mb)
        var rec := Dictionary(); rec["node"] = grp; rec["centre"] = centres[k_all]; tuiles.append(rec)

static func construire_reseau(parent : Node2D):
    var inst = load("res://monde/MaillageReseauGPU.gd").new()
    parent.add_child(inst); inst.construire_tuiles()
