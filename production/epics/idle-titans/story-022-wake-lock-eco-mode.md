# Story 022: Écran allumé et mode économie

> **Epic**: Idle Titans (MVP)
> **Status**: Complete
> **Layer**: Feature
> **Type**: UI
> **Estimate**: M
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-15

## Context

**GDD**: N/A — analyse UX validée par Amaury le 2026-11-02, décisions reprises ci-dessous
**Requirement**: hors brief MVP, demandé par Amaury

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7.2 | **Risk**: MEDIUM
**Engine Notes**: Consulter `docs/engine-reference/godot/` avant tout appel d'API. Verrou d'écran par `JavaScriptBridge` (`navigator.wakeLock`), uniquement sur l'export web ; ailleurs, « indisponible ». Le calcul du jeu avance déjà sur le temps écoulé (pas de 5 s au plus), la cadence réduite n'y change rien.

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Decisions

1. Le bouton s'appelle « Économie ».
2. Le mode économie demande lui-même le verrou d'écran pendant sa durée, sans changer le réglage enregistré, et le relâche en sortant si « Écran allumé » est sur NON.
3. L'or par seconde est la moyenne de l'or réellement gagné sur 30 s, mesure d'affichage seule ; « calcul… » pendant les 5 premières secondes.
4. Fond noir pur `#000000`.
5. Cacher l'onglet fait sortir du mode ; au retour, écran normal et message de retour habituel.
6. Pas de chrono de boss : un mot « Boss » discret sous l'étage pendant un combat de boss, absent sinon.
7. « v0.2.1 » quitte l'écran principal ; la version reste dans Réglages, et le bouton prend sa place.
8. Pas d'entrée automatique après inactivité.
9. (2026-11-15) Sur un navigateur sans verrou d'écran, et dans ce seul cas, l'écran économie affiche la ligne « Sur ce navigateur, l'écran peut s'éteindre. », pour que le joueur ne croie pas à une panne.
10. (2026-11-15) La décision 7 est caduque : depuis la story 019b, la version n'est plus sur l'écran principal. La place du bouton « Économie » est proposée par l'agent UX entre deux emplacements (écran principal près de la roue des réglages, ou en haut de l'écran Réglages), sur les 18 tailles, sans rétrécir l'or ni les zones tactiles existantes, puis validée par Amaury sur captures avant l'écriture.
12. (2026-11-15, après la proposition de l'agent UX et les captures) Le bouton va en haut de Réglages, sous la ligne de version. Il s'appelle « Économie d'énergie » (remplace la décision 1), avec l'aide « Écran noir, le jeu continue. » L'en-tête de l'écran principal n'est pas touché. L'appui ferme Réglages puis entre dans le mode ; à la sortie, retour à l'écran principal.
13. (2026-11-15) Aide de l'état NON : « Sur OUI, l'écran ne se met pas en veille pendant le jeu. »
14. (2026-11-15) Verrou refusé pendant le mode économie : la même ligne de l'écran économie affiche « L'écran peut s'éteindre : le téléphone a refusé de le garder allumé. »
15. (2026-11-15) Un seul texte de consigne, « Touche l'écran pour revenir » ; une touche du clavier ou un clic réveille aussi.
16. (2026-11-15) Réglages s'ouvre toujours défilé en haut (corrigé dans cette story), vérifié avec la ligne « Plein écran » du web.
17. (2026-11-15) Mesuré : sur le web, `Engine.max_fps` à 10 tient 10 images/s mais occupe le fil principal à 97 % (12 % en jeu normal, processeur ×1). Il n'est pas retenu. Quatre autres moyens sont mesurés hors dépôt ; Amaury choisit le plus simple qui baisse vraiment le processeur en gardant la simulation à 1 % près.
11. (2026-11-15) `Engine.max_fps` sur le web n'est pas couvert par `docs/engine-reference/godot/` : la cadence est mesurée en premier ; si elle n'est pas respectée, retour vers Amaury avec les chiffres et les autres moyens avant d'aller plus loin.

## Textes

| Élément | Texte |
|---|---|
| Interrupteur | `Écran allumé : NON` / `Écran allumé : OUI` / `Écran allumé : indisponible` |
| Aide, NON | `Sur OUI, l'écran ne se met pas en veille pendant le jeu.` (décision 13) |
| Aide, OUI | `L'écran reste allumé tant que le jeu est affiché.` |
| Aide, refusé | `Le téléphone a refusé. Vérifie l'économiseur de batterie, puis réessaie.` |
| Aide, non pris en charge | `Ce navigateur ne permet pas de garder l'écran allumé.` |
| Bouton | `Économie d'énergie`, aide `Écran noir, le jeu continue.` (décision 12) |
| Écran économie | `Étage`, valeur ; `Boss` pendant un combat de boss ; `Or par seconde`, `+1,2 M` ; `Touche l'écran pour revenir` |
| Écran économie, sans verrou | `Sur ce navigateur, l'écran peut s'éteindre.` (décision 9) |
| Écran économie, verrou refusé | `L'écran peut s'éteindre : le téléphone a refusé de le garder allumé.` (décision 14) |

Couleurs de l'écran économie : valeurs `#8C8C8C`, or `#A08A3C`, libellés, « Boss » et consigne `#808080` (au moins 5:1 sur noir). Tailles : valeurs 40 u, libellés 20 u, consigne 18 u, aide de Réglages 16 u.

---

## Acceptance Criteria

- [x] Réglages : « Écran allumé » sous « Effets visuels », 50 u, aide selon l'état ; refus sur appui : retour à NON avec l'aide « refusé » ; `navigator.wakeLock` absent ou hors web : « indisponible », désactivé, sans erreur console. Pont JavaScript remplaçable par un faux dans les tests. *(52 u comme ses voisins ; console sans erreur observée sur l'export web avec verrou, le cas sans verrou n'appelle rien)*
- [x] Le choix est retenu dans `settings.cfg`, absent de « Copier ma sauvegarde », non effacé par la réinitialisation ; avec OUI, le verrou est redemandé au lancement (au premier appui si un geste est exigé) et au retour de l'onglet, en silence en cas d'échec. *(écrit et testé avec le faux pont ; le retour d'onglet n'a pas été observé dans un navigateur : à voir sur téléphone)*
- [x] Le bouton « Économie d'énergie » est en haut de Réglages, sous la ligne de version, 52 u comme ses voisins, avec l'aide « Écran noir, le jeu continue. » ; l'en-tête de l'écran principal ne change pas ; Réglages s'ouvre toujours défilé en haut, sur les 18 tailles et avec la ligne « Plein écran » du web. *(remplace « remplace v0.2.1 », décisions 10, 12 et 16 ; écrit et testé en fenêtre courte, observé à 4 tailles et non aux 18)*
- [x] Un appui ferme Réglages et ouvre l'écran noir : « Étage », « Or par seconde », « Touche l'écran pour revenir » ; effets visuels coupés sans changer le réglage enregistré ; mode basse consommation du moteur (`OS.low_processor_usage_mode`) activé à l'entrée et remis à sa valeur d'avant à la sortie ; le repli vers l'écran noir seul est un changement d'une ligne ; le jeu ne s'arrête pas. *(remplace « `Engine.max_fps` à 10 », décision 17)*
- [x] Sans verrou d'écran dans le navigateur, l'écran économie affiche « Sur ce navigateur, l'écran peut s'éteindre. » ; verrou refusé pendant le mode : « L'écran peut s'éteindre : le téléphone a refusé de le garder allumé. » ; rien sinon.
- [x] « Boss » s'affiche sous l'étage pendant un combat de boss et disparaît ensuite ; perdre un boss en mode économie ramène simplement au farm, sans fenêtre, le mode restant actif (test).
- [x] Même calcul : sur une même partie, or et étage identiques avec et sans mode économie (test) ; le calcul du jeu n'est pas modifié. *(le mode retenu ne change pas le pas de calcul ; l'ancien critère comparait 10 i/s et 60 i/s)*
- [x] Sortie par n'importe quel toucher, clic, touche ou bouton de manette ; le toucher de réveil ne frappe pas et n'achète rien ; 300 ms de garde après la sortie. *(le toucher réel d'un téléphone reste à essayer)*
- [x] Butin et points restent en pastilles ; la phrase du premier éveil attend la sortie et n'est marquée « vue » qu'une fois affichée.
- [x] Valeurs rafraîchies une fois par seconde, sans animation ; le bloc saute toutes les 60 s vers une des 9 positions de ±24 u, jamais deux fois la même ; aucun clignotement.
- [x] Onglet caché : sortie du mode ; mode jamais retenu entre deux sessions. *(« jamais retenu » est testé ; la sortie sur onglet caché est écrite mais n'existe que sur le web : à voir sur téléphone)*
- [x] Validé avec Amaury sur son téléphone : écran qui ne s'éteint pas (OUI et mode économie), retour d'application, refus par l'économiseur de batterie, réveil sans frappe, rotation, lisibilité ; mode économie laissé 10 minutes, or gagné comparé à 10 minutes de jeu normal sans toucher, et note si le téléphone chauffe. *(2026-12-15 : validé par Amaury, sauf deux essais encore à faire, voir « Essais téléphone restants »)*

---

## Mesures du 2026-11-15 (moyen d'économie)

`tools/web/perf.mjs`, Edge sans fenêtre, rendu matériel, partie neuve à chaque passage, 10 s par passage. Occupation du fil principal, médiane ; 60 images/s dans tous les cas sauf la première ligne.

| Version | Portrait ×1 | Portrait ×4 | Paysage ×1 | Paysage ×4 | Écart d'or et d'étage |
|---|---|---|---|---|---|
| `Engine.max_fps` à 10 (3 passages, autre série) | 96,6 %, 10 i/s | 24,2 % | 97,0 %, 10 i/s | 24,2 % | non mesuré |
| Jeu normal | 12,6 % | 9,0 % | 11,3 % | 7,4 % | — |
| Écran noir seul, effets coupés (repli) | 7,7 % | 4,7 % | 8,3 % | 4,9 % | 0 par construction |
| Calcul une image sur six | 6,9 % | 4,1 % | 7,0 % | 4,3 % | or égal à l'unité près sur 30 min, étage égal |
| **Mode basse consommation (retenu)** | 6,0 % | 3,5 % | 6,2 % | 3,4 % | 0 par construction |
| Rendu coupé, rallumé une fois par seconde | 5,9 % | 3,4 % | 5,8 % | 3,3 % | 0 par construction |
| Calcul une image sur six et basse consommation | 5,1 % | 3,0 % | 4,9 % | 2,9 % | comme la ligne « une image sur six » |

Limites : 4 passages (prototype hors dépôt, variantes choisies par l'adresse de la page) ; la colonne ×4 sort plus basse que ×1 dans cette série, sans explication, seul l'ordre entre versions compte ; en jeu normal l'outil frappe le monstre, pas en mode économie ; processeur d'un PC et non batterie d'un téléphone ; le mode basse consommation sur le web n'est pas décrit dans `docs/engine-reference/godot/`.

---

## Out of Scope

- Entrée automatique après inactivité.
- Chrono de boss, barre de progression, statistiques de session dans le mode économie.
- Toute modification du calcul du jeu.

---

## Files

Code :
- `src/ui/screen_wake_lock.gd` (nouveau) : états du verrou d'écran, derrière un pont remplaçable.
- `src/ui/web_wake_lock_bridge.gd` (nouveau) : le vrai pont, `navigator.wakeLock` par `JavaScriptBridge`.
- `src/ui/eco_mode.gd` (nouveau) : règles de « Écran allumé » et du mode économie ; `LOW_PROCESSOR` est le repli d'une ligne.
- `src/ui/eco_screen.gd` (nouveau) : l'écran noir, construit en code.
- `src/core/gold_rate_meter.gd` (nouveau) : or par seconde sur 30 s.
- `src/core/display_settings.gd` : choix « Écran allumé » dans `settings.cfg`.
- `src/ui/save_screen.gd`, `src/ui/save_screen.tscn` : bouton « Économie d'énergie », interrupteur « Écran allumé », ouverture toujours en haut.
- `src/ui/main_screen.gd` : branchement du mode ; chemins des sauvegardes et des réglages remplaçables pour les tests.

Outils :
- `tools/web/perf.mjs`, `tools/web/README.md` : plusieurs `tap:` par version, `still:<version>` (mesure sans toucher).

Tests :
- `tests/unit/ui/screen_wake_lock_test.gd`
- `tests/unit/ui/eco_mode_test.gd`
- `tests/unit/ui/eco_screen_test.gd`
- `tests/unit/ui/settings_eco_test.gd`
- `tests/unit/core-loop/gold_rate_meter_test.gd`
- `tests/integration/eco/eco_mode_same_simulation_test.gd`
- `tests/integration/eco/eco_main_screen_test.gd`

Preuves :
- `production/qa/evidence/story-022-wake-lock-eco-mode/` (captures 01 à 15, `stamp.txt`)

## QA Test Cases

*Refus, non pris en charge, retour d'onglet avec OUI, boss gagné et perdu en mode économie, premier éveil pendant le mode, double appui rapide sur un bouton « Acheter » au réveil, rotation, rechargement de la page en mode économie, clavier seul.*

---

## Test Evidence

**Story Type**: UI
**Required evidence**: captures dans `production/qa/evidence/story-022-wake-lock-eco-mode/` (Réglages dans les 4 états, bouton en portrait et paysage, écran économie avec et sans « Boss ») ; tests unitaires dans `tests/unit/ui/`.

**Status**: [x] Créées le 2026-11-16, sauf la validation sur téléphone.

- Suite 1118/1118.
- Jeu de bureau lancé et observé : captures 01 à 04 (Réglages, les 4 états d'« Écran allumé »), 05 (ouverture en haut à 320×568 et 844×390), 06 à 11 (écran économie : « calcul… », valeurs, « Boss », les deux lignes d'avertissement, portrait et paysage, 320×568), 12 (retour au jeu), 13 à 15 (rotation derrière l'écran noir, première image après le réveil).
- Export web observé dans Edge sans fenêtre, en local (`tools/web/capture.mjs`) : Réglages en haut avec « Plein écran », « Écran allumé » OUI puis NON puis appuis rapides puis OUI (verrou réellement accordé en local), écran économie, réveil sur le monstre sans frappe (PV intacts), console sans erreur.
- Mesure du mode livré (`tools/web/perf.mjs`, 4 passages, 60 images/s partout), occupation du fil principal :

| Version | Portrait ×1 | Portrait ×4 | Paysage ×1 | Paysage ×4 |
|---|---|---|---|---|
| Jeu normal, 13 touchers/s | 19,4 % | 18,7 % | 15,9 % | 15,5 % |
| Jeu normal, sans toucher | 11,4 % | 11,2 % | 13,0 % | 12,4 % |
| Mode économie | 5,6 % | 6,8 % | 5,7 % | 6,2 % |

Non vérifié : retour d'onglet dans un vrai navigateur (reprise du verrou testée avec le faux pont seulement) ; ouverture de Réglages sur les 18 tailles (testée en fenêtre courte et observée à 2 tailles de bureau et 2 du web) ; lecteur d'écran ; tout ce qui tient au téléphone. `JavaScriptBridge`, `OS.low_processor_usage_mode`, `accessibility_name` et `focus_behavior_recursive` ne sont pas décrits dans `docs/engine-reference/godot/` : leur usage suit celui déjà présent dans `main_screen.gd` et ce qui a été observé.

Vérification par un agent indépendant (2026-11-16) : aucun défaut bloquant. Corrigé à sa suite : tests sur le vrai écran principal (même simulation, boss raté, butin, premier éveil, garde au réveil), fuite possible du verrou dans le navigateur sur des appuis OUI/NON plus rapides que sa réponse, avertissement quand le téléphone reprend un verrou accordé, nouvelle demande au premier appui même s'il précède la réponse du lancement, phrase du premier éveil jamais montrée derrière un onglet caché, anneau de focus après un réveil au clavier, or des ventes de sac plein compté dans l'or par seconde. Trouvé par ces tests : Réglages plantait si l'écran quittait l'arbre pendant sa remontée en haut (corrigé). Laissé tel quel : un refus arrivant après la fermeture de Réglages s'affiche à l'ouverture suivante ; dans une page intégrée sans permission de verrou, l'aide parle à tort de l'économiseur de batterie.

---

## Dependencies

- Depends on: `production/archive/idle-titans/story-017-awakening-ui.md`
- Unlocks: `production/epics/idle-titans/story-021-monster-variety.md`

---

## Completion Notes
**Completed**: 2026-12-15
**Criteria**: 12/12 passing (aucun reporté). Quatre critères reposent sur la confirmation d'Amaury, sans capture ni mesure conservée : retour d'onglet, onglet caché, Réglages sur les 18 tailles (observé à 4 tailles, accepté), essai sur téléphone (sauf les deux essais ci-dessous).
**Essais téléphone restants** (story close à la demande d'Amaury, chiffres à ajouter ici plus tard) :
- Or gagné en 10 minutes de mode économie contre 10 minutes de jeu normal sans toucher, et si le téléphone chauffe : pas encore mesuré.
- Message d'équilibrage (vu une fois, revenu ou pas vu) : pas encore vérifié.
**Deviations**: ADVISORY — textes et constantes d'interface (tailles, couleurs, durées) écrits dans le code (`eco_mode.gd`, `eco_screen.gd`, `gold_rate_meter.gd`), comme le reste de `src/ui/` ; le projet n'a pas de système de localisation. Portée : non vérifiée, arbre propre (tout est dans 4cd917b).
**Test Evidence**: `production/qa/evidence/story-022-wake-lock-eco-mode/` (captures 01 à 15, `stamp.txt` : neuf fichiers de code inchangés depuis la capture) ; tests dans `tests/unit/ui/`, `tests/unit/core-loop/gold_rate_meter_test.gd`, `tests/integration/eco/` ; suite 1118/1118 et CI « Automated Tests » verte sur 4cd917b.
**Reviewed by**: self, no independent review (la vérification par un agent indépendant du 2026-11-16 faisait partie de `/dev-story`, ce n'est pas la porte LP-CODE-REVIEW)
