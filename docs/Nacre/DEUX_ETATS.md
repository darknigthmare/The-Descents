# Tour Aube · Avant et après le tsunami

Dans le menu de la version de développement, **V** lance la visite. **Espace** ou un clic sur l’image change l’état de la pièce. **←** et **→** changent de lieu. **Échap** rend la main au menu, y compris si un point de reprise existe déjà.

Pour comparer les vues en dehors du jeu, ouvrez [la galerie interactive](deux-etats/index.html) dans un navigateur depuis une copie du dépôt. Gardez les images WebP à côté du fichier `index.html`. Le curseur déplace la séparation entre les deux instants. Les boutons **Avant** et **Après** permettent de parcourir les lieux dans un seul état.

## Lire les dégâts

Le prologue montre la côte avant l’arrivée du typhon. La vague culmine à 96 m au-dessus du niveau initial. Après son passage, le niveau de la mer reste plus haut de 9 m. Les vitres des deux tours portent des traces dans la zone atteinte. Sur le toit et dans les étages supérieurs, les indices racontent le vent, les infiltrations, les ruptures de canalisations et les chutes de matériaux. La réplique sismique arrive plus tard.

Les 39 pièces de l’aile ouest entre A29 et A17 gardent leur emplacement. Dans le restaurant, l’éclairage résiduel indique le chemin des soins. Dans la galerie A29, les empreintes s’écartent du trajet de secours. La visite montre les lieux vides. Les manifestations liées au regard et les opérations de secours se déroulent en campagne.

Avant la vague, chaque étage se traverse en ligne droite. Après, des dalles effondrées coupent douze étages et imposent des détours : voir [Effondrements et détours](../EFFONDREMENTS_ET_DETOURS.md).

## Les 22 cadrages de la visite

Ces captures viennent de la vue 3D de Godot 4.7.2 en mode Compatibilité, en 1 440 × 900. Chaque paire utilise la même caméra. Les deux vues d’A16 emploient l’architecture autonome de ce chapitre.

| Vue | Lieu | Veille du typhon | Après la vague |
| --- | --- | --- | --- |
| 01 | A31 · La terrasse de la tour Aube | [Avant](deux-etats/avant-01.webp) | [Après](deux-etats/apres-01.webp) |
| 02 | A30 · Le Belvédère | [Avant](deux-etats/avant-02.webp) | [Après](deux-etats/apres-02.webp) |
| 03 | A30 · Le dernier service | [Avant](deux-etats/avant-03.webp) | [Après](deux-etats/apres-03.webp) |
| 04 | A30 · La baie est | [Avant](deux-etats/avant-04.webp) | [Après](deux-etats/apres-04.webp) |
| 05 | A29 · La galerie ouest | [Avant](deux-etats/avant-05.webp) | [Après](deux-etats/apres-05.webp) |
| 06 | A29 · Le seuil de la 12903 | [Avant](deux-etats/avant-06.webp) | [Après](deux-etats/apres-06.webp) |
| 07 | A29 · Les suites de Nacre | [Avant](deux-etats/avant-07.webp) | [Après](deux-etats/apres-07.webp) |
| 08 | A28 · Les bureaux Pélagos | [Avant](deux-etats/avant-08.webp) | [Après](deux-etats/apres-08.webp) |
| 09 | A27 · Le jardin des Marées | [Avant](deux-etats/avant-09.webp) | [Après](deux-etats/apres-09.webp) |
| 10 | A26 · Les bains suspendus | [Avant](deux-etats/avant-10.webp) | [Après](deux-etats/apres-10.webp) |
| 11 | A25 · La maintenance | [Avant](deux-etats/avant-11.webp) | [Après](deux-etats/apres-11.webp) |
| 12 | A24 · Le centre de congrès | [Avant](deux-etats/avant-12.webp) | [Après](deux-etats/apres-12.webp) |
| 13 | A23 · La sculpture de Nacre | [Avant](deux-etats/avant-13.webp) | [Après](deux-etats/apres-13.webp) |
| 14 | A22 · Les vitrines | [Avant](deux-etats/avant-14.webp) | [Après](deux-etats/apres-14.webp) |
| 15 | A21 · Les fourneaux | [Avant](deux-etats/avant-15.webp) | [Après](deux-etats/apres-15.webp) |
| 16 | A20 · La galerie de service | [Avant](deux-etats/avant-16.webp) | [Après](deux-etats/apres-16.webp) |
| 17 | A19 · La bibliothèque | [Avant](deux-etats/avant-17.webp) | [Après](deux-etats/apres-17.webp) |
| 18 | A18 · Le salon du duplex | [Avant](deux-etats/avant-18.webp) | [Après](deux-etats/apres-18.webp) |
| 19 | A17 · Le relais | [Avant](deux-etats/avant-19.webp) | [Après](deux-etats/apres-19.webp) |
| 20 | A16 · Le mur d’escalade | [Avant](deux-etats/avant-20.webp) | [Après](deux-etats/apres-20.webp) |
| 21 | A16 · La coursive | [Avant](deux-etats/avant-21.webp) | [Après](deux-etats/apres-21.webp) |
| 22 | NACRE · Les façades du port | [Avant](deux-etats/avant-22.webp) | [Après](deux-etats/apres-22.webp) |

## Réutiliser les deux états

Dans un nœud du projet Godot, créez un seul monde. Les trois options chargent les secteurs du congrès, des commerces et des résidences. Sans ces options, le début de la campagne reste plus léger.

```gdscript
const World = preload("res://scripts/world_builder.gd")
const Generator = preload("res://scripts/floor_generator.gd")

var tower := World.new()

func _ready() -> void:
    add_child(tower)
    tower.build(271104, Generator.generate(271104), true, true, true)
    tower.sample_prologue_coast(&"sunny")

func after_wave() -> void:
    tower.sample_prologue_coast(&"aftermath")
```

- Pour changer les dégâts en conservant la météo du plan, appelez `tower.set_tsunami_damage(false)` ou `tower.set_tsunami_damage(true)`. Les débris, les luminaires, les revêtements, l’enseigne et la sculpture restent dans la même scène. La cuisine tient compte de l’extinction du feu par les secours.
- Pour rejouer la transition, appelez `tower.sample_prologue_coast(&"wave", progress)` avec une progression comprise entre 0 et 1. Le basculement se produit quand le front franchit le pied d’Aube. Revenir en arrière rétablit l’état correspondant.
- Pour la réplique et l’effondrement ultérieur, la campagne utilise séparément `tower.apply_incident(...)`. Changer l’état de la vague ne rembobine ni cette séquence ni les objectifs. Utilisez un monde de visite isolé pour comparer les états pendant une intervention.
- Pour A16, instanciez `res://content/a16/architecture.gd` dans son propre monde 3D. Appelez `set_tsunami_damage(false)` pour rétablir la dalle, puis `set_tsunami_damage(true)` pour retrouver la brèche et ses protections. La mission charge la version endommagée. Laissez passer une étape de physique avant une requête de collision.

## Vérification

Depuis la racine du dépôt, après import du projet, ces tests couvrent les changements d’état, les caméras, le retour au menu, la physique de la coursive et les manifestations.

```sh
godot --headless --path prototype --fixed-fps 60 --script res://tests/test_tsunami_damage.gd
godot --headless --path prototype --fixed-fps 60 --script res://tests/test_tour_comparison.gd
godot --headless --path prototype --fixed-fps 60 --script res://tests/test_a16_geometry_routes.gd
godot --headless --path prototype --fixed-fps 60 --script res://tests/test_horror_integration.gd
```
