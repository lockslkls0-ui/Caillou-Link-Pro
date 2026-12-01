extends Node2D

const Enseignes = preload("res://monde/RenduEnseignes.gd")
var pol : Font

var grille : Node2D
var centre_vue := Vector2.ZERO
var zoom_vue := 1.0
var _tri := PoolVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])

func _draw():
    if grille == null: return
    var gx := int(floor(centre_vue.x / 12000.0)); var gy := int(floor(centre_vue.y / 12000.0))
    var rc : int = int(clamp(ceil(zoom_vue * 0.65), 2, 45))
    var c_bar := PoolColorArray([Color(0.24, 0.86, 0.86, 0.84), Color(0.24, 0.86, 0.86, 0.84), Color(0.24, 0.86, 0.86, 0.84)])
    var c_plg := PoolColorArray([Color(0.94, 0.86, 0.58, 0.94), Color(0.94, 0.86, 0.58, 0.94), Color(0.94, 0.86, 0.58, 0.94)])
    var c_pat := PoolColorArray([Color(0.88, 0.76, 0.50, 0.86), Color(0.88, 0.76, 0.50, 0.86), Color(0.88, 0.76, 0.50, 0.86)])
    var c_ter := PoolColorArray([Color(0.22, 0.42, 0.20), Color(0.22, 0.42, 0.20), Color(0.22, 0.42, 0.20)])
    var c_rel := PoolColorArray([Color(0.46, 0.41, 0.30, 0.65), Color(0.46, 0.41, 0.30, 0.65), Color(0.46, 0.41, 0.30, 0.65)])
    var c_for := PoolColorArray([Color(0.12, 0.30, 0.13, 0.82), Color(0.12, 0.30, 0.13, 0.82), Color(0.12, 0.30, 0.13, 0.82)])
    var c_lac := PoolColorArray([Color(0.10, 0.44, 0.76, 0.95), Color(0.10, 0.44, 0.76, 0.95), Color(0.10, 0.44, 0.76, 0.95)])
    var c_pis := PoolColorArray([Color(0.24, 0.82, 0.96, 0.98), Color(0.24, 0.82, 0.96, 0.98), Color(0.24, 0.82, 0.96, 0.98)])
    for dx in range(-rc, rc + 1):
        for dy in range(-rc, rc + 1):
            var k := str(gx + dx) + "_" + str(gy + dy)
            if grille.g_recifs.has(k):
                for it in grille.g_recifs[k]:
                    var a := Array(it); if a.size() < 3: continue; _tri.set(0, a.pop_front()); _tri.set(1, a.pop_front()); _tri.set(2, a.pop_front()); var eb : int = a.pop_front()
                    draw_primitive(_tri, c_plg if eb == 3 else (c_bar if eb == 1 else c_pat), PoolVector2Array())
            if grille.g_terre.has(k):
                for it in grille.g_terre[k]:
                    var a := Array(it); if a.size() < 3: continue; _tri.set(0, a.pop_front()); _tri.set(1, a.pop_front()); _tri.set(2, a.pop_front()); draw_primitive(_tri, c_ter, PoolVector2Array())
            if grille.g_relief.has(k):
                for it in grille.g_relief[k]:
                    var a := Array(it); if a.size() < 3: continue; _tri.set(0, a.pop_front()); _tri.set(1, a.pop_front()); _tri.set(2, a.pop_front()); draw_primitive(_tri, c_rel, PoolVector2Array())
            if grille.g_forets.has(k):
                for it in grille.g_forets[k]:
                    var a := Array(it); if a.size() < 3: continue; _tri.set(0, a.pop_front()); _tri.set(1, a.pop_front()); _tri.set(2, a.pop_front()); draw_primitive(_tri, c_for, PoolVector2Array())
            if grille.g_lacs.has(k):
                for it in grille.g_lacs[k]:
                    var a := Array(it); if a.size() < 3: continue; _tri.set(0, a.pop_front()); _tri.set(1, a.pop_front()); _tri.set(2, a.pop_front()); var cd : int = a.pop_front()
                    draw_primitive(_tri, c_pis if cd == 3 else c_lac, PoolVector2Array())
            if grille.g_rivs.has(k):
                for rv in grille.g_rivs[k]:
                    var ar := Array(rv); if ar.size() < 3: continue; var pa : Vector2 = ar.pop_front(); var pb : Vector2 = ar.pop_front(); var lg : float = ar.pop_front()
                    draw_line(pa, pb, Color(0.14, 0.56, 0.88, 0.92), clamp(max(lg * 0.65, zoom_vue * 2.8), 28.0, 120.0))
            if grille.g_routes.has(k):
                for r in grille.g_routes[k]:
                    var ar := Array(r); if ar.size() < 3: continue; var pa : Vector2 = ar.pop_front(); var pb : Vector2 = ar.pop_front(); var lg : float = ar.pop_front()
                    draw_line(pa, pb, Color(0.68, 0.44, 0.24) if lg <= 35.0 else Color(0.18, 0.19, 0.22), clamp(zoom_vue * 4.5, 45.0, 180.0))
            if grille.g_bats.has(k):
                for b in grille.g_bats[k]:
                    var ab := Array(b); if ab.size() < 2: continue; var cb : Vector2 = ab.pop_front(); var dm : Vector2 = ab.pop_front()
                    draw_rect(Rect2(cb - dm + Vector2(6, 8), dm * 2.0), Color(0.05, 0.08, 0.06, 0.40))
                    draw_rect(Rect2(cb - dm, dm * 2.0), Color(0.82, 0.54, 0.40))
    if zoom_vue < 4.5:
        var ax := int(floor(centre_vue.x / 6000.0)); var ay := int(floor(centre_vue.y / 6000.0))
        for dx in [-1, 0, 1]:
            for dy in [-1, 0, 1]:
                var ka := str(ax + dx) + "_" + str(ay + dy)
                if grille.g_arbres.has(ka):
                    for ar in grille.g_arbres[ka]:
                        var aa := Array(ar); if aa.size() < 2: continue; var ap : Vector2 = aa.pop_front(); var ry : float = aa.pop_front()
                        if ap.distance_to(centre_vue) < 4800.0:
                            draw_circle(ap + Vector2(ry * 0.4, ry * 0.5), ry * 0.9, Color(0.04, 0.08, 0.04, 0.35))
                            draw_circle(ap, ry, Color(0.10, 0.34, 0.12))

    if pol == null:
        var tc := Control.new(); pol = tc.get_font("font", "Label"); tc.free()
    Enseignes.dessiner(self, centre_vue, zoom_vue, grille.pois, grille.toponymes, pol)
