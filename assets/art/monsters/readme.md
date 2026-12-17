# assets/art/monsters

The slot of each monster picture (story 021). A file named here replaces the stand-in drawing of
that monster, with no change to the code or to the data. With no file, the game draws the monster
itself.

| File | Monster |
|---|---|
| `monster_chat_rond.png` | Boule de Poils |
| `monster_chat_trapu.png` | Gros Matou |
| `monster_chat_boite.png` | Chat en Boîte |
| `monster_chat_efflanque.png` | Grand Maigre |
| `monster_chat_herisse.png` | Poil Hérissé |
| `monster_chat_aile.png` | Chauve-Chat |
| `monster_chat_cyclope.png` | Œil-de-Chat |
| `monster_boss_roi_matou.png` | Roi Matou (boss) |
| `monster_boss_grand_griffu.png` | Grand Griffu (boss) |
| `monster_boss_mere_griffe.png` | Mère Griffe (boss) |
| `monster_boss_ronron_titan.png` | Ronron Titan (boss) |

The names follow `monster_<id>.png`, `<id>` being the `id` of `assets/data/monster_appearances.json`.

After dropping a file here, open the project once in the Godot editor, or run
`godot --headless --path . --import`: Godot creates the `.import` file next to it, and a picture
without it is not seen. Commit the `.png` and its `.import`.

Import settings (design/monster-variety.md, "Dessins"), in the Import dock of each picture:
Compress > Mode `Lossy`, Mipmaps > Generate `On`, Process > Fix Alpha Border `On`, then Reimport.
A picture is 512 px square, 150 KB at most; its anchor, when not the center, goes in the `anchor`
of its entry in `assets/data/monster_appearances.json`.

Format and sizes for the artist: `production/design/commande-dessins-monstres.md`.
