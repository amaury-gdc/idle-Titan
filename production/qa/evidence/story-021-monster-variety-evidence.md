# Preuves : story 021, variété des monstres

Export web debug du 2026-12-17 (`build/web`), comparé à l'export de `179d356` (clone jetable). Sonde dans un second clone jetable, jamais livrée.

## Ce qui est livré

- 7 monstres et 4 boss provisoires, dessinés par le code dans le style des souris (`MonsterShapes`), peints en texture (`MonsterArt`, un `SubViewport` par apparence) : tous au lancement, puis seulement quand la taille du monstre à l'écran change (rotation, fenêtre redimensionnée), jamais pendant le jeu.
- Un emplacement par monstre : `assets/art/monsters/monster_<id>.png`. Un fichier importé à cet endroit remplace le dessin, sans toucher au code ni aux données.
- Zones de 10 étages, fenêtre de 3 monstres, boss fixé par zone, 5 teintes de halo (`assets/data/monster_appearances.json`).
- Cadence : un plancher de 0,6 s entre deux changements d'apparence et de nom. Un boss qui entre ou qui sort, et un monstre absent de la nouvelle zone, changent sans attendre.
- Nom du monstre dans la bande du minuteur, au-dessus de la barre de vie, hors combat de boss. Pendant un boss, cette bande affiche « BOSS · <nom> » (choix d'Amaury, aucune taille ne change).
- Sauvegarde inchangée : aucune apparence n'est enregistrée.

## Captures (`story-021-monster-variety/`)

| Fichier | Ce qu'on voit |
|---|---|
| `01-depart-w390x844-portrait.png`, `01-depart-w320x568-portrait.png`, `01-depart-w844x390-paysage.png` | Export livré, partie neuve : dessin provisoire et nom entier sous le monstre |
| `02-planche-11-dessins-taille-reelle.png` | Les 11 dessins à la taille réelle du monstre : 132 px CSS (390×844), 90 px (320×568), 165 px (844×390) |
| `03-sonde-image-test-nom-long-*.png` | Sonde : image de test fournie par le code (carré magenta) à la place du dessin, nom le plus long « Boule de Poils » |
| `04-sonde-boss-nom-long-390x844.png` | Sonde : boss « Ronron Titan », bande « BOSS · Ronron Titan » + secondes |
| `05-en-jeu-apres-kills-390x844.png` | Export livré après des kills : un autre monstre, « Gros Matou » |

## Image dans l'export

- **Positif** (sonde, clone jetable) : une image de 64 px créée par un script (`Image.save_png`) dans `assets/art/monsters/monster_chat_rond.png`, importée puis exportée. L'export montre le carré magenta à la place du dessin (captures 03). Le chemin est dans le `.pck`.
- **Témoin négatif** : l'export livré, sans fichier, montre les dessins (captures 01 et 05). Aucun `tests/fixtures` dans le `.pck`.

## Textes sur 18 tailles

Sonde avec le nom le plus long (« Boule de Poils », 109 u à 16 u) et le marquage de boss le plus long (« BOSS · Ronron Titan », 154 u). Captures à 320×568, 320×700, 360×640, 390×844, 500×900, 640×900, 768×1024, 844×390, 900×900, 1000×1100, 1024×768, 1050×1250, 1100×1400, 1280×720, 1600×900, 1920×1080, 2560×1080 et 2560×1440. Le nom est entier sur les tailles regardées (320×568, 844×390, 2560×1080). Les autres ont été capturées sans être regardées une à une. La largeur est prouvée par `monster_name_fit_test.gd` : tous les noms tiennent dans la bande à 844×390 et à 320×568, et sous 191 u. Le texte fait 16 u (au moins 14 px CSS au plancher de 0,88). Rien de cliquable n'a été ajouté, donc la règle des 44 px n'est pas concernée. Les captures non conservées sont dans le dossier temporaire de la session.

## Poids du téléchargement

| | `.pck` brut | `.pck` gzip | Total brut (pck + wasm + js + html) | Total gzip |
|---|---|---|---|---|
| Avant (`179d356`) | 407 008 o | 338 707 o | 38 630 437 o | 10 462 499 o |
| Après | 428 912 o | 358 432 o | 38 652 341 o | 10 482 224 o |

Soit +21,9 Ko brut et +19,7 Ko gzip, pour 4 scripts et un fichier de données. Aucune image n'est livrée.

## Fluidité

`tools/web/perf.mjs`, Edge sans fenêtre, RTX 4060, 5 passages de 10 s, environ 13 touchers par seconde sur le monstre, versions en alternance. Colonne : occupation médiane du fil principal. Seuil : +1,5 point au ×4.

**Version finale, série B** (référence `179d356` remesurée le même jour, 2026-12-17) :

| | Référence | Après | Écart |
|---|---|---|---|
| Portrait ×1 | 6,6 % | 5,9 % | −0,7 |
| Portrait ×4 | 7,2 % | 6,5 % | −0,7 |
| Paysage ×1 | 14,9 % | 14,0 % | −0,9 |
| Paysage ×4 | 7,2 % | 7,2 % | 0,0 |

Images de plus de 33 ms dans la série B : aucune en portrait pour la nouvelle version (la référence a une image de 550 ms dans un passage au ×4). En paysage ×4, les passages 1 et 2 sont perturbés pour les deux versions : occupation de 10 à 11 % au lieu d'environ 7 %, 33,4 ms pour la référence et 50 ms pour la nouvelle version.

**Série C, contrôle ×4** (5 passages par version) :

| ×4 | Référence | Après | Pire image (réf. / après) | Images > 33 ms |
|---|---|---|---|---|
| Portrait | 7,9 % | 7,0 % | 17,3 / 17,3 ms | 0 / 0 |
| Paysage | 6,6 % | 6,3 % | 18,6 / 18,6 ms | 0 / 0 |

Les 50 ms de la série B venaient donc de la machine.

**Images par seconde de la nouvelle version, passage par passage** (critère : au moins 59 ; au ×4, au moins 40 au premier passage, puis 55) :

| | Série B | Série C |
|---|---|---|
| Portrait ×1 | 57,1 / 56,6 / 57,1 / 57,0 / 57,1 | — |
| Portrait ×4 | 56,5 / 56,5 / 56,4 / 60,4 / 60,0 | 60,0 / 60,3 / 60,0 / 60,1 / 60,3 |
| Paysage ×1 | 60,2 / 60,1 / 60,1 / 60,3 / 60,2 | — |
| Paysage ×4 | 59,8 / 59,8 / 60,3 / 60,3 / 60,3 | 60,1 / 60,4 / 60,3 / 57,2 / 56,3 |

Les seuils du ×4 sont tenus : 56,3 au plus bas, donc au-dessus de 40 au premier passage et de 55 ensuite. **59 images/s : écart accepté par Amaury le 2026-12-17.** Des passages descendent à 56–57, mais la référence fait de même aux mêmes moments (portrait ×1 de la série B : 56,6 à 57,1 ; paysage ×4 de la série C : 56,4 au dernier passage). C'est un régime de la machine, qui passe de 60 à 56–57 pour les deux versions ensemble, et pas un coût du jeu. Le critère n'est donc tenu que comparé à la référence, pas en valeur absolue.

**Correction faite en cours de mesure.** La première version finale avait, en portrait ×4, une image de 35 à 70 ms dans 4 passages sur 5, même en partie neuve, et la référence aucune. Cause : au coup, le monstre se tasse à 92 %. La taille servant à peindre les dessins comptait ce tassement : une mise en page pendant un coup voyait un monstre plus petit et repeignait tous les dessins. Correction : cette taille ignore le tassement (test `test_box_pixels_ignore_the_hit_squash`, vu en échec avant la correction). Les dessins sont aussi tous peints au lancement, et le nom est caché par sa transparence plutôt que par sa visibilité, ce qui n'oblige plus à refaire la mise en page.

**Chargement** (de l'ouverture de la page à la première image du jeu, partie neuve, cache désactivé, 5 passages en alternance, script jetable de la session) :

| | Référence | Après |
|---|---|---|
| ×1, médiane | 1 095 ms | 912 ms |
| ×4, médiane | 3 852 ms | 3 298 ms |
| Pire image des 3 s suivantes (×1 et ×4) | 16,8 à 18,1 ms | 16,8 à 18,5 ms |

La peinture des 11 dessins au lancement ne coûte aucune image longue. La nouvelle version paraît même plus rapide à charger, ce qui n'est pas expliqué et n'est pas présenté comme un gain.

**Rotation portrait ↔ paysage : écart accepté par Amaury le 2026-12-17.** Pire image après une bascule entre 390×742 et 742×390 (4 bascules par passage, 5 passages) :

| | Référence | Après |
|---|---|---|
| ×1 | 33,4 ms (une fois 18,5) | 66,7 à 83,4 ms, et 275,5 ms au tout premier passage |
| ×4 | 83 à 100 ms | 133 à 134 ms |

Cause : la taille du monstre à l'écran change avec l'orientation, et les 11 dessins sont repeints dans la même image, soit environ 35 à 50 ms de plus sur cette image. Une rotation est rare et ne coûte qu'une image. Piste si un essai téléphone montre une saccade visible à la rotation : repeindre un dessin par image, le monstre affiché d'abord. Pendant ce temps, il est tracé directement, avec le même dessin. Seule exception : une transition en cours perd son fondu pendant ces images.

## Tests et simulateur

- 1170 tests sur 1170, 0 orphelin (1118 avant, 52 nouveaux), dont `tests/unit/monsters/` et `tests/integration/monsters/`. Le vérificateur indépendant a relancé la suite de son côté (1169 sur 1169, avant le dernier test ajouté).
- Vus en échec avant d'être crus :
  - Le jumeau échoue quand le tirage d'apparence est branché sur le dé du butin : la sauvegarde permanente diverge.
  - Le test « avec fichier » échoue quand l'emplacement n'est plus lu.
  - `test_box_pixels_ignore_the_hit_squash` échoue sans la correction du tassement.
  - `test_the_name_never_takes_a_tap_meant_for_the_monster` (écran principal réel, nom posé sur le centre du monstre et passé au premier plan, nom affiché puis transparent) échoue quand le nom capte les appuis. Un premier essai de ce test ne l'avait pas fait échouer : il est donc durci. Le monstre est aussi placé après le nom dans la scène, au-dessus de lui.
  - `test_built_in_boss_comes_back_even_when_a_monster_took_its_id`, trouvé par le vérificateur : un fichier où un monstre porte l'id du boss intégré, sans boss valide, laissait le jeu sans boss (modulo par zéro au premier boss). Le test a échoué, puis le repli a été corrigé. Le fichier réel n'est pas concerné.
- Simulateur `--loot=1 --talents=1 --skills=2`, graines 1 et 2 : sortie identique à `179d356`, hors durée d'exécution.

## Avis UX (agent, lecture seule)

Les 4 boss étaient trop proches à 90 px, et les ailes et la corne trop sombres. Corrigé : oreilles et cornes des boss hors de l'anneau, de forme différente pour chaque boss ; ailes et corne claires ; poire plus large ; 10 grandes pointes. Ses consignes pour la dessinatrice sont dans `production/design/commande-dessins-monstres.md`.

## Limites

- Tant qu'un dessin n'est pas encore peint (première image d'une partie, image d'une rotation), il est tracé directement, opaque, sans fondu. Une transition en cours pendant cette image perd son fondu le temps de l'image.
- Le chemin « fichier présent → image dessinée à l'écran » n'est prouvé que par les captures 03 de la sonde. Les tests prouvent que `MonsterArt` rend l'image, pas que `EnemyView` la dessine.
- Intégration continue : l'image de test doit être importée avant les tests sur un dépôt neuf. L'action gdUnit4 n'a pas d'étape d'import explicite dans `tests.yml`. À vérifier sur la première exécution après la poussée.
- Les captures ont été prises avant la correction du tassement. Celle-ci ne change pas l'image : elle change seulement le moment où les dessins sont peints.
- Les dessins peints ont des couleurs prémultipliées dessinées en mélange normal : seuls les pixels du bord, déjà sombres, sont un peu plus foncés.
- Une exception « Uncaught (in promise) » est apparue une fois dans la console, pendant les 18 captures de la sonde. Elle ne s'est pas reproduite, ni sur la sonde ni sur la référence, aux trois plus grandes tailles.
- Le fantôme et la cadence ne sont pas photographiés : ils sont prouvés par les tests (`enemy_view_look_test.gd`, `monster_catalog_test.gd`).
- Pas d'essai sur téléphone.

## Essais téléphone à faire

- Première rotation après le lancement : c'est le cas mesuré à 275 ms sur ordinateur. Saccade visible ou non ?
- Quelques rotations en cours de jeu, entre des coups : saccade visible ou non ? Si oui, piste « un dessin par image » (voir Fluidité).

## Validation

- [ ] Sensation validée par Amaury : variété, cadence, lisibilité des dessins provisoires, nom dans la bande.
