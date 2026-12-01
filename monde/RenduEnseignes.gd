extends Node

static func dessiner(n : Node2D, ctr : Vector2, z : float, pois : Array, toponymes : Array, pol : Font):
    var r_vue : float = max(25000.0, 2200.0 * z)
    var s_ico : float = clamp(z * 7.5, 16.0, 72.0)
    for po in pois:
        var a := Array(po)
        if a.size() < 3: continue
        var pp : Vector2 = a.pop_front()
        if pp.distance_to(ctr) < r_vue * 1.25:
            var cat : String = a.pop_front(); var nom_p : String = a.pop_front()
            n.draw_circle(pp + Vector2(3, 4), s_ico * 1.05, Color(0.03, 0.04, 0.06, 0.55))
            if cat == "hopital":
                n.draw_circle(pp, s_ico, Color(0.88, 0.14, 0.16)); n.draw_circle(pp, s_ico * 0.84, Color(0.98, 0.98, 0.99))
                n.draw_rect(Rect2(pp - Vector2(s_ico * 0.52, s_ico * 0.18), Vector2(s_ico * 1.04, s_ico * 0.36)), Color(0.88, 0.12, 0.14))
                n.draw_rect(Rect2(pp - Vector2(s_ico * 0.18, s_ico * 0.52), Vector2(s_ico * 0.36, s_ico * 1.04)), Color(0.88, 0.12, 0.14))
            elif cat == "police":
                n.draw_circle(pp, s_ico, Color(0.95, 0.96, 1.0)); n.draw_circle(pp, s_ico * 0.84, Color(0.10, 0.32, 0.78))
                n.draw_rect(Rect2(pp - Vector2(s_ico * 0.36, s_ico * 0.36), Vector2(s_ico * 0.72, s_ico * 0.72)), Color(0.98, 0.82, 0.18))
            elif cat == "station":
                n.draw_circle(pp, s_ico, Color(0.98, 0.95, 0.90)); n.draw_circle(pp, s_ico * 0.84, Color(0.94, 0.34, 0.10))
                n.draw_rect(Rect2(pp - Vector2(s_ico * 0.34, s_ico * 0.46), Vector2(s_ico * 0.62, s_ico * 0.92)), Color(0.98, 0.96, 0.92))
            else:
                n.draw_circle(pp, s_ico, Color(0.98, 0.96, 0.90)); n.draw_circle(pp, s_ico * 0.84, Color(0.92, 0.64, 0.12))
                n.draw_rect(Rect2(pp - Vector2(s_ico * 0.48, s_ico * 0.36), Vector2(s_ico * 0.96, s_ico * 0.28)), Color(0.86, 0.20, 0.18))
            if pol != null and z < 3.5 and nom_p != "":
                n.draw_string(pol, pp + Vector2(s_ico + 8.0, 5.0), nom_p, Color(1.0, 0.92, 0.48))
    if pol != null:
        var sc_com := clamp(z * 3.8, 3.5, 65.0); var sc_lieu := clamp(z * 2.4, 2.2, 12.0)
        for l in toponymes:
            var lp : Vector2 = l["pos"]; var est_com : bool = (l.get("cat", "") == "commune")
            if est_com and z >= 1.3 and lp.distance_to(ctr) < r_vue * 1.8:
                n.draw_set_transform(lp, 0.0, Vector2(sc_com, sc_com))
                n.draw_string(pol, Vector2.ZERO, str(l["nom"]).to_upper(), Color(1.0, 0.90, 0.28))
            elif not est_com and z < 6.0 and lp.distance_to(ctr) < 15000.0 * max(1.0, z):
                n.draw_set_transform(lp, 0.0, Vector2(sc_lieu, sc_lieu))
                n.draw_string(pol, Vector2.ZERO, str(l["nom"]), Color(0.98, 0.96, 0.88))
        n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
