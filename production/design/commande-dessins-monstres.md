# Commande : dessins des monstres

Pour : la dessinatrice des monstres de Catitans.
Ce que voit le joueur aujourd'hui : des dessins provisoires faits par le jeu (planche jointe). Chaque image livrée remplace le dessin provisoire du même monstre, sans autre travail.

## Ce qu'il faut dessiner

11 dessins : 7 monstres et 4 boss. Ce sont tous des chats.

| Fichier | Nom dans le jeu | Idée de départ (libre) |
|---|---|---|
| `monster_chat_rond.png` | Boule de Poils | chat tout rond, oreilles pointues |
| `monster_chat_trapu.png` | Gros Matou | chat large et bas, oreilles rondes |
| `monster_chat_boite.png` | Chat en Boîte | chat qui sort d'un carton |
| `monster_chat_efflanque.png` | Grand Maigre | chat haut et mince, oreilles à touffes |
| `monster_chat_herisse.png` | Poil Hérissé | chat aux poils dressés, l'air fâché |
| `monster_chat_aile.png` | Chauve-Chat | petit chat avec des ailes de chauve-souris |
| `monster_chat_cyclope.png` | Œil-de-Chat | chat en forme de poire, une corne, un seul œil |
| `monster_boss_roi_matou.png` | Roi Matou (boss) | |
| `monster_boss_grand_griffu.png` | Grand Griffu (boss) | |
| `monster_boss_mere_griffe.png` | Mère Griffe (boss) | |
| `monster_boss_ronron_titan.png` | Ronron Titan (boss) | |

Les noms des fichiers doivent être exactement ceux-ci : en minuscules, sans accent, sans espace.

Les boss sont dans un médaillon rond (un disque bordé d'un anneau doré), avec une couronne au-dessus et séparée de l'anneau. Leurs pupilles sont fendues et rouges. Le ton est familier pour les monstres et épique pour les boss.

## Format

- Image PNG, **fond transparent**.
- Carré de **512 × 512 pixels**.
- Le monstre est **centré** et tient **entier dans le carré**, avec une marge d'environ 30 px sur chaque bord. Rien ne doit être coupé par le bord.
- Une seule pose, de face.
- **150 Ko au plus** par image, et environ 100 Ko en moyenne.

## Taille réelle à l'écran

Le dessin est très réduit dans le jeu :

| Téléphone | Taille du monstre à l'écran |
|---|---|
| Portrait, petit téléphone (320 × 568) | 90 points, environ **1,5 cm** |
| Portrait, téléphone courant (390 × 844) | 132 points, environ **2,2 cm** |
| Paysage (844 × 390) | 165 points, environ **2,7 cm** |

Le dessin de 512 px est donc affiché entre **4 et 6 fois plus petit**. Un détail de 16 px dans le dessin ne fait plus que 3 points à l'écran.

## Ce qui doit rester lisible en petit

- **Test de la vignette** : réduis le dessin à la taille d'une empreinte de pouce (environ 90 px). Si on ne le reconnaît plus, il a trop de détails.
- **Test de l'ombre** : rempli tout en noir, chaque monstre doit se reconnaître à sa seule forme. Oreilles, ailes et cornes dépassent du corps. Deux monstres ne se distinguent jamais seulement par leur couleur.
- **Pas de petits détails** : rien de plus petit qu'environ 25 px sur l'image de 512 px. Moustaches fines, texture de poil et griffures fines disparaissent.
- **Contour** : un contour foncé et régulier, d'environ 12 à 16 px d'épaisseur.
- **Fond de jeu bleu nuit** : pas de partie foncée (bleu, violet, vert ou brun sombre) sans bord clair. Les bouts (ailes, cornes) sont aussi clairs que le corps.
- **Yeux** : gros et blancs, avec une pupille foncée. Chacun fait environ 1/6 de la largeur du monstre.
- **Or et rouge** : réservés aux boss (couronne, anneau, pupilles). Pas d'or ni de rouge sur les monstres ordinaires.
- **Les 4 boss** : même médaillon, donc chacun se reconnaît à ce qui dépasse en haut (oreilles pointues, déchirées, rondes, cornes…).
- Le monstre remplit 85 à 90 % du carré. Pas d'ombre au sol, pas de texte. D'un monstre à l'autre, change la teinte, pas la clarté.

## Où déposer les fichiers

Les fichiers vont dans `assets/art/monsters/` du projet. Amaury ouvre ensuite le projet une fois dans Godot (ou lance l'import), puis il commite chaque `.png` avec son fichier `.import`. Pour une image dont le centre du monstre n'est pas au centre du carré, il peut indiquer ce point dans les données (`anchor`).

Jointe : `production/qa/evidence/story-021-monster-variety/02-planche-11-dessins-taille-reelle.png`. On y voit les 11 dessins provisoires à la taille réelle de ces trois écrans.
