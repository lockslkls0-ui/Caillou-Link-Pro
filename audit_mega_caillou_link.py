import os, json, struct

ROOT = os.path.expanduser("~/Caillou_Link_Pro")
print("=== 🚀 SUPER MÉGA-AUDIT DIAGNOSTIQUE — CAILLOU LINK PRO ===\n")

# 1. FICHIERS & VOLUMES
print("--- 1. INTÉGRITÉ DES DONNÉES CARTOGRAPHIQUES ---")
fichiers = [
    ("Monde & Récifs (Binaire GPU)", "triangulation/nc_monde_propre.bin"),
    ("Routes & Bâtiments (Binaire GPU)", "triangulation/nc_reseau_arbres.bin"),
    ("Crêtes Récifales & Passes", "recifs_lignes_nc.json"),
    ("977 Enseignes & Secours", "pois_nc.json"),
    ("1111 Toponymes & Lieux", "nc_toponymes.json"),
    ("Sommets de la Chaîne", "sommets_nc.json"),
]
for label, rel in fichiers:
    p = os.path.join(ROOT, rel)
    if not os.path.exists(p) or os.path.getsize(p) < 100:
        print(f"[❌ MANQUANT] {label} -> Fichier absent : {p}. Action : cp ~/Caillou_Survival/{rel} {p}")
    else:
        print(f"[✅ OK] {label} ({os.path.getsize(p)//1024} Ko)")

# 2. TRIANGULATION & CLASSES DE TERRAIN
print("\n--- 2. TRIANGULATION & CLASSES DE TERRAIN ---")
p_bin = os.path.join(ROOT, "triangulation/nc_monde_propre.bin")
if os.path.exists(p_bin):
    with open(p_bin, "rb") as f:
        nb, = struct.unpack("<I", f.read(4))
        classes = {}
        for _ in range(nb):
            raw = f.read(34)
            if len(raw) < 34: break
            c, cd = struct.unpack("<BB", raw.rjust(34)[:2])
            classes[c] = classes.get(c, 0) + 1
    if classes.get(1, 0) == 0 or classes.get(2, 0) == 0:
        print(f"[❌ TRIANGULATION INCOMPLÈTE] Terre={classes.get(1,0)}, Récifs={classes.get(2,0)} -> Recompiler nc_monde_propre.bin !")
    else:
        print(f"[✅ TRIANGULATION] {nb} triangles valides -> Terre:{classes.get(1,0)} | Lagon/Récifs:{classes.get(2,0)} | Forêts:{classes.get(4,0)} | Rivières:{classes.get(5,0)}")

# 3. SUPERPOSITION DES CALQUES (Z-INDEX) & SYNTAXE
print("\n--- 3. SUPERPOSITION DES CALQUES (Z-INDEX) & SYNTAXE ---")
p_main = os.path.join(ROOT, "scripts/MainLink.gd")
lignes = open(p_main, encoding="utf-8").readlines()
txt_main = "".join(lignes)
net_gd = open(os.path.join(ROOT, "scripts/ReseauVoixLink.gd"), encoding="utf-8").read()

calques = [
    ("Fond Carte (Terre, Lagon, Récifs, Forêts, Rivières)", "z_index = 1", 1),
    ("Crêtes Récifales & Passes Maritimes", "z_index = 2", 2),
    ("Routes Principales & Pistes de Brousse", "z_index = 3", 3),
    ("Bâtiments Réels", "z_index = 4", 4),
    ("Enseignes, Sommets, Toponymes, GPS & Cap", "z_index = 20", 20),
]
z_prev = 0
for nom, motif, z_att in calques:
    num = next((i+1 for i, l in enumerate(lignes) if motif in l), None)
    if num is None:
        print(f"[❌ CACHÉ] {nom} -> '{motif}' introuvable dans MainLink.gd. Action : ajouter '{motif}' avant add_child().")
    elif z_att <= z_prev:
        print(f"[❌ MASQUÉ] {nom} (L.{num}) -> Z={z_att} écrasé par Z={z_prev} !")
    else:
        print(f"[✅ VISIBLE] Plan Z={z_att} (L.{num}) : {nom}")
        z_prev = z_att

# 4. GÉOLOCALISATION, MARÉES, CAP & RÉSEAU ADAPTATIF
print("\n--- 4. FONCTIONS TERRAIN, GPS & RÉSEAU ADAPTATIF ---")
tests = [
    ("Projection GPS Nouméa/NC (-22.3015, 166.4410)", "-22.3015" in txt_main and "166.4410" in txt_main, "Calibrer _gps_vers_jeu avec (-22.3015, 166.4410)"),
    ("Calculateur Marées Hors-Ligne NC", txt_main.count("func _calcul_maree_nc") == 1, "Vérifier qu'il n'y a qu'une seule définition de _calcul_maree_nc()"),
    ("Navigation Cap & Distance au Clic", txt_main.count("func _cap_et_distance") == 1, "Vérifier qu'il n'y a qu'une seule définition de _cap_et_distance()"),
    ("Détecteur Réseau Adaptatif (SIM / Sans-SIM / LoRa)", "_detecter_entonnoir" in net_gd, "Vérifier _detecter_entonnoir() dans ReseauVoixLink.gd"),
    ("Talkie-Walkie Voix Directe (Push-to-Talk UDP)", "PORT_VOIX" in net_gd and "AudioEffectCapture" in net_gd, "Vérifier PORT_VOIX dans ReseauVoixLink.gd"),
    ("Anti-Boucle & Déduplication Maillée (TTL + ID)", "vus.has(mid)" in net_gd, "Vérifier vus.has(mid) dans ReseauVoixLink.gd"),
]
for nom, ok, fix in tests:
    if ok:
        print(f"[✅ PASS] {nom}")
    else:
        print(f"[❌ FAIL] {nom} -> Correctif : {fix}")
