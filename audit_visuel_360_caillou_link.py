import os, struct, subprocess, re

ROOT = os.path.expanduser("~/Caillou_Link_Pro")
print("=== 🔬 AUDIT VISUEL & RENDU GPU 360° — CAILLOU LINK PRO ===\n")

# 1. Compilation réelle des 4 scripts GDScript
for gd in ["scripts/MainLink.gd", "scripts/ReseauVoixLink.gd", "monde/MaillageCarteGPU.gd", "monde/MaillageReseauGPU.gd"]:
    r = subprocess.run(["godot3", "--no-window", "--path", ROOT, "--check-only", "--script", f"res://{gd}"], capture_output=True, text=True)
    err = [l for l in (r.stdout + "\n" + r.stderr).splitlines() if "ERROR" in l or "at:" in l]
    if err:
        print(f"[❌ SYNTAXE] {gd} -> {' | '.join(err)}")
        print(f"   ↳ Solution : Corriger la ligne indiquée dans {gd}")
    else:
        print(f"[✅ SYNTAXE] {gd} : OK")

# 2. Vérification de la position caméra vs coordonnées réelles des triangles GPU
p_bin = os.path.join(ROOT, "triangulation/nc_monde_propre.bin")
xs, ys = [], []
with open(p_bin, "rb") as f:
    nb, = struct.unpack("<I", f.read(4))
    for i in range(min(nb, 20000)):
        raw = f.read(34)
        if len(raw) < 34: break
        _, _, _, _, x0, y0, _, _, _, _ = struct.unpack("<BB8f", raw)
        xs.append(x0); ys.append(y0)
cx_med, cy_med = sorted(xs)[len(xs)//2], sorted(ys)[len(ys)//2]
print(f"\n[📍 COORDONNÉES CARTE] Centre réel des triangles : X={cx_med:.1f}, Y={cy_med:.1f}")
main_txt = open(os.path.join(ROOT, "scripts/MainLink.gd"), encoding="utf-8").read()
m_cam = re.search(r"cam\.position\s*=\s*Vector2\(([-\d.]+),\s*([-\d.]+)\)", main_txt)
if m_cam:
    cx, cy = float(m_cam.group(1)), float(m_cam.group(2))
    print(f"[🎥 CAMÉRA ACTUELLE ] X={cx:.1f}, Y={cy:.1f}")
    if abs(cx - cx_med) > 400000 or abs(cy - cy_med) > 400000:
        print(f"[❌ CAMÉRA HORS CARTE] La caméra regarde dans le vide bleu ! Action : centrer sur Vector2({cx_med:.1f}, {cy_med:.1f})")
    else:
        print("[✅ CAMÉRA ALIGNÉE ] La caméra pointe bien sur l'archipel.")

# 3. Détection des maillages parasites ou doublons qui occultent la vraie carte
parasites = []
for ligne in main_txt.splitlines():
    s = ligne.strip()
    if s.startswith("#"): continue
    if "_charger_maillages_rapides" in s or "nc_carte_rapide.json" in s or "tris_map" in s:
        parasites.append(s)
if parasites:
    print(f"\n[❌ SURPLUS PARASITE] Maillage approximatif détecté ({len(parasites)} ligne(s)) qui recouvre la NC !")
    print("   ↳ Solution : Désactiver _charger_maillages_rapides() et nc_carte_rapide.json dans MainLink.gd")
else:
    print("\n[✅ ZÉRO PARASITE     ] Aucun maillage doublon ou fausse terre n'occulte la carte GPU.")

if "get_viewport_rect" in main_txt:
    print("[❌ API NODE2D] get_viewport_rect() invalide sur Node2D ! Utiliser get_viewport().size")
