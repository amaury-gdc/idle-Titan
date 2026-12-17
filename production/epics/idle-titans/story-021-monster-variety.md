# Story 021: Variété des monstres

> **Epic**: Idle Titans (MVP)
> **Status**: In Progress
> **Layer**: Feature
> **Type**: Visual/Feel
> **Estimate**: M
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-17

## Context

**GDD**: `design/monster-variety.md`
**Requirement**: hors brief MVP, demande directe d'Amaury

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7.2 | **Risk**: HIGH
**Engine Notes**: Cette story fait entrer la toute première texture du jeu dans l'export. Consulter `docs/engine-reference/godot/` avant tout appel d'API.

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*Indépendante de l'économie : elle peut démarrer dès la fin de la story 017.*

**Tirage et données**

- [ ] `monster_appearances.json` est validé : repli et avertissement sur défaut, test bloquant sur le fichier réel.
- [ ] Le tirage ne répète jamais l'ennemi affiché, liste correcte par étage et par zone, boss fixé par zone, testé sans aléa.
- [ ] Cadence : apparence et nom changent au plus toutes les 0,6 s, avec ou sans Effets visuels, horloge injectée.

**Cosmétique**

- [ ] PV, or, dégâts, butin, zone de clic et sauvegarde sont inchangés, prouvés par un scénario jumeau vu en échec avant d'être cru.
- [ ] Le générateur est séparé, le simulateur donne la même sortie avec `--loot=1` sur 2 graines.

**Rendu**

- [ ] Au moins 6 variantes dessinées par le code, reconnaissables sans la couleur, boss en médaillon.
- [ ] Le fantôme garde son apparence ; l'ancre reste immobile, déplacement 0,00, y compris image vers dessin.
- [ ] Le nom s'affiche sous la barre de vie, entier à 844x390, 2 lignes de compagnons conservées à 320x568, calculées et non en dur.

**Dessins**

- [ ] Une image test fournie par le code est prouvée dans l'export par une capture à l'écran et un témoin négatif, dans un clone jetable.
- [ ] Poids du téléchargement mesuré avant et après, brut et gzip.

**Contrôle**

- [ ] Textes coupés, 44 px, 14 px, débordements contrôlés dans l'export sur 18 tailles, avec le nom le plus long.
- [ ] Fluidité dans l'export : au moins 59 images/s, pire image 33,4 ms ; processeur ×4 au moins 40 au premier passage, puis 55, référence remesurée le même jour.
- [ ] Captures dans `production/qa/evidence/story-021-monster-variety/`, tests verts, sensation validée par Amaury dans `production/qa/evidence/story-021-monster-variety-evidence.md`.

---

## Out of Scope

- Dessins définitifs, bestiaire, message « nouveau monstre », marque de cycle.
- Toute règle de jeu.

---

## Écarts acceptés

- **Rotation portrait ↔ paysage plus lente** (Amaury, 2026-12-17). L'image d'une rotation coûte environ 35 à 50 ms de plus que la référence, car les 11 dessins y sont repeints à la nouvelle taille du monstre :

  | Pire image après une rotation | Référence `179d356` | Après |
  |---|---|---|
  | Processeur ×1 | 33,4 ms | 66,7 à 83,4 ms (275,5 ms à la première rotation du premier passage) |
  | Processeur ×4 | 83 à 100 ms | 133 à 134 ms |

  Piste si un essai téléphone montre une saccade visible : repeindre un dessin par image, le monstre affiché d'abord. Essais téléphone à faire : la première rotation après le lancement, et quelques rotations en jeu (détail dans la fiche de preuves).
- **Nom dans la bande du minuteur**, au-dessus de la barre de vie, et non dessous (Amaury, 2026-12-15) : aucune taille ne change. Pendant un boss, la bande affiche « BOSS · <nom> ».
- **Aucune bascule « dessin / image »** dans le fichier de données : c'est la présence du PNG qui décide.
- **59 images/s tenu seulement contre la référence** (Amaury, 2026-12-17). Certains passages descendent à 56–57 images/s pour les deux versions en même temps : la baisse vient de la machine, pas du jeu (détail dans la fiche de preuves, section Fluidité). Les seuils du ×4 (40, puis 55) sont tenus.

---

## Files

**Nouveaux**

- `assets/data/monster_appearances.json` : monstres, boss, zones, fenêtre, cadence, teintes
- `src/core/monster_catalog.gd` : lecture et validation des données, listes par étage et zone, tirage sans répétition
- `src/core/monster_sequence.gd` : cadence de 0,6 s, horloge et dé injectés
- `src/ui/monster_shapes.gd` : les 11 dessins provisoires
- `src/ui/monster_art.gd` : emplacement PNG `assets/art/monsters/monster_<id>.png`, sinon dessin peint en texture
- `assets/art/monsters/readme.md` : noms de fichiers attendus et réglages d'import
- `production/design/commande-dessins-monstres.md` : fiche de commande pour la dessinatrice
- `tests/unit/monsters/monster_catalog_test.gd`, `monster_art_test.gd`, `enemy_view_look_test.gd`, `monster_name_fit_test.gd`
- `tests/integration/monsters/monster_look_twin_test.gd`
- Les fichiers `.uid` créés par le moteur à côté des 4 scripts de `src/` et des 5 scripts de test
- `tests/fixtures/monsters/monster_chat_rond.png` (+ `.import`) : image de test du cas « avec fichier »
- `production/qa/evidence/story-021-monster-variety-evidence.md` et `production/qa/evidence/story-021-monster-variety/`

**Modifiés**

- `src/ui/enemy_view.gd` : dessine l'apparence (image ou dessin), le fantôme garde la sienne ; taille de peinture sans le tassement du coup
- `src/ui/main_screen.gd`, `src/ui/main_screen.tscn` : catalogue, générateur dédié, nom dans la bande du minuteur, teinte de zone
- `src/ui/game_zone.gd` : place le nom dans la bande du minuteur
- `src/ui/boss_timer.gd` : « BOSS · <nom> »
- `assets/data/data_schema.md` : section `monster_appearances.json`
- `design/monster-variety.md` : mise à jour (nom dans la bande du minuteur, pas de bascule dessin/image, peinture au lancement)
- `.godot/global_script_class_cache.cfg` : mis à jour par le moteur

## QA Test Cases

*Liste à 1 ou 2 éléments, liste vide, changement de zone, reprise de sauvegarde, abandon de boss, farm, plusieurs kills dans une image, dé à 0,0 et 1,0.*

---

## Test Evidence

**Story Type**: Visual/Feel
**Required evidence**: `tests/unit/monsters/monster_catalog_test.gd`, captures et fiche dans `production/qa/evidence/`.

**Status**: [x] Created: tests in `tests/unit/monsters/` and `tests/integration/monsters/` (1170/1170), captures and evidence file; Amaury's feel sign-off pending

---

## Dependencies

- Depends on: `production/archive/idle-titans/story-017-awakening-ui.md`, `production/epics/idle-titans/story-022-wake-lock-eco-mode.md`
- Unlocks: None

---
