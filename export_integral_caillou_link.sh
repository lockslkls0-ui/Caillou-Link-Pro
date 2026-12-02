#!/usr/bin/env bash
BUREAU=$(xdg-user-dir DESKTOP 2>/dev/null || echo "$HOME/Desktop")
[ ! -d "$BUREAU" ] && BUREAU="$HOME/Bureau"
DIR_OUT="$BUREAU/Feuilles_de_Route_Projets"
mkdir -p "$DIR_OUT"
OUT="$DIR_OUT/DOSSIER_INTEGRAL_CAILLOU_LINK_PRO.md"

{
  echo "# 📡 DOSSIER DE SUIVI INTÉGRAL — CAILLOU LINK PRO"
  echo "**Généré le :** $(date '+%d/%m/%Y à %H:%M') | **Créateur :** lockslkls | **Cibles :** Linux Mint & Android APK"
  echo ""
  echo "## 1. RÉSULTAT DU SUPER MÉGA-AUDIT DIAGNOSTIQUE"
  echo '```text'
  python3 "$HOME/Caillou_Link_Pro/audit_mega_caillou_link.py"
  echo '```'
  echo ""
  echo "## 2. FEUILLE DE ROUTE & AMÉLIORATIONS FUTURES"
  cat "$DIR_OUT/3_FEUILLE_DE_ROUTE_CAILLOU_LINK_RADIO.md" 2>/dev/null || true
  echo ""
  echo "### 🚀 Prochaines évolutions prévues :"
  echo "- [ ] **Passerelle SMS automatique** : Relais automatique des messages hors-ligne vers de vrais numéros +687 via un téléphone équipé d'une carte SIM."
  echo "- [ ] **GPS Matériel Android Natif** : Lecture directe des coordonnées satellites réelles du téléphone (OS / Plugin Android) avec suivi automatique sur la carte."
  echo "- [ ] **Alerte Proximité Récifs & Hauts-Fonds** : Bip d'alarme automatique si le bateau s'approche à moins de 150 m d'une crête récifale (`recifs_lignes_nc.json`)."
  echo "- [ ] **Pont Radio LoRa 915 MHz** : Connexion Bluetooth/USB-C avec module LoRa longue portée (15–50 km sans opérateur)."
  echo ""
  echo "## 3. CODE SOURCE INTÉGRAL DE L'APPLICATION"
  for f in "$HOME/Caillou_Link_Pro/project.godot" "$HOME/Caillou_Link_Pro/MainLink.tscn" "$HOME/Caillou_Link_Pro/scripts/"*.gd "$HOME/Caillou_Link_Pro/monde/"*.gd "$HOME/Caillou_Link_Pro/audit_mega_caillou_link.py"; do
    [ -f "$f" ] || continue
    echo "### 📄 Fichier : $(basename "$f")"
    echo '```gdscript'
    cat "$f"
    echo '```'
    echo ""
  done
} > "$OUT"

notify-send "📡 Export Intégral Caillou Link Pro" "Dossier complet généré dans Feuilles_de_Route_Projets !" 2>/dev/null || true
xdg-open "$OUT" >/dev/null 2>&1 &
