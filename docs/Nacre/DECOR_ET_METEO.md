# Île de Nacre · Décor, mise en scène et interactions

## Géographie

Le même littoral sert au vol d’approche, aux vues depuis les étages et à la coursive sportive. L’origine du plan de campagne se trouve près des deux tours. Le centre d’Aube est décalé de 12 m vers l’ouest. La mer se trouve à la cote −132 m. Le plancher du 16 est à −48 m, soit 84 m au-dessus de cette surface. Son monde physique indépendant reprend ces coordonnées pour placer la même île et la même tour voisine.

| Secteur | Géométrie et lecture en jeu |
| --- | --- |
| Crête au nord-ouest | Relief volcanique, ressauts de basalte, végétation et phare. Le sommet et la lanterne forment deux repères différents aux jumelles. |
| Marina au sud-ouest | Bassin, capitainerie, passerelle, pontons, voiliers et brèche dans la digue. Une marque cylindrique et une marque conique indiquent le chenal. |
| Gare maritime au sud | Un quai sur pilotis prolonge la promenade. Son auvent abrite les bancs. À côté du catamaran échoué, la passerelle d’embarquement plonge vers un ponton submergé. Depuis la rambarde du belvédère d’Aube, sa balise ambrée se trouve à environ 176 m et au relèvement 182°. |
| Quartiers et promenade | Les rues et les trottoirs suivent les altitudes. Des tronçons disparaissent sous la mer. Les hôtels, terrasses et résidences occupent plusieurs hauteurs au-dessus du rivage. |
| Rive sud-est | La coupole et les ailes du palace émergent de la baie. |
| Aube | La façade reprend les dalles de 48 × 48 m, un socle partiellement noyé, un hall à colonnes et une porte-cochère. Les chambres et les fenêtres du parcours de secours restent visibles depuis le bâtiment. |
| Hespérie | La trame des chambres, les ailettes verticales et les terrasses suivent le mouvement de la tour entière. La galerie du 29, le repli de Bravo et le point de contact sont laissés dégagés dans la scène. |
| Cap ouest | Chapelle des marins au bout de la route, murets et rangs de vigne posés sur les courbes du terrain. Le cap reste au sec après la vague. |
| Hauteurs | Le sémaphore couronne la crête et répond au phare. Un kiosque marque la colline de l’est. Des sentiers les relient aux quartiers. |
| Rive sud | Parasols et cabines sur le sable, passerelle depuis le quai des ferries, chaussée vers le palais. La travée centrale de la chaussée s’affaisse avec la vague. |
| Esplanade des tours | Allée de palmiers et bassin entre les deux halls. Seules les cimes dépassent après la montée des eaux. |

Toutes ces rues forment un seul réseau, du cap à la crête : `test_nacre_island.gd` le parcourt de proche en proche. L’île reste un décor sans collision. On l’observe du toit, aux jumelles, en vol et dans les vues du menu.

| Avant | Après |
| --- | --- |
| ![L’île vue de l’ouest, caps nus](niveaux/avant-survol.webp) | ![Chapelle, terrasses, bois et falaises relient la côte à la crête](niveaux/apres-survol.webp) |

## Pièces des étages A29 à A17

Chaque grande pièce se lit en trois temps depuis la porte : un accueil, l’activité principale, puis une baie tournée vers la mer. Un premier écran cadre l’horizon dans l’axe de l’entrée. Une allée latérale reste libre et permet de revenir par un autre chemin. Des baies intérieures ouvrent la galerie sur les pièces, et les cours nord et sud ont leur propre aménagement.

`floor_interiors.gd` décrit le programme de chaque pièce dans la table `ROOMS` et celui des cours dans `COURTS`. Pour changer une pièce, modifier sa ligne. `test_floor_footprint.gd` vérifie que l’axe, les traversées et l’allée laissent passer un secouriste.

| Avant | Après |
| --- | --- |
| ![Pièce presque vide au A28](niveaux/avant-conseil.webp) | ![Salle du conseil, table dans l’axe et mer au fond](niveaux/apres-conseil.webp) |
| ![Galerie fermée au A24](niveaux/avant-galerie.webp) | ![La galerie donne sur la pièce voisine](niveaux/apres-galerie.webp) |

## Horloge, mer et ciel

Le cycle dure 230 s. La dépose de 28 s s’inscrit dans l’accalmie. Le front se renforce après l’approche et atteint son plein développement de 83 à 126 s. Le ciel combine un panorama nuageux original créé pour le jeu et une couche de nuages volumétriques, calculée par lancer de rayon entre 330 et 1 050 m. L’eau utilise le même état de vent pour ses crêtes, ses reflets et son écume. Des rideaux de pluie lointains font varier la lisibilité du littoral. Les volumes intérieurs d’Aube et l’espace balayé par Hespérie sont protégés de la pluie.

L’horloge météo est échantillonnée indépendamment de l’événement sismique. Regarder ou passer la cinématique mène à la même phase au début de l’intervention. Le jeu reconstitue la météo depuis le temps de mission enregistré. À l’ouverture du chapitre A16 depuis la campagne, il transmet l’heure de la rade au second monde 3D. Le son du vent dépend aussi de la distance entre Alex et la façade.

Les deux vues ci-dessous montrent le passage du front depuis le même point fixe.

[Vue pendant l’accalmie](meteo-accalmie.png) · [Vue au plus fort du grain](meteo-grain.png)

## La mer

| Avant | Après |
| --- | --- |
| ![Rivage nu et eau opaque](mer/avant-shore_sunny.webp) | ![Hauts-fonds turquoise, sable humide et liseré d’écume](mer/apres-shore_sunny.webp) |
| ![Mer uniforme sous le soleil](mer/avant-open_sunny.webp) | ![Houle et traînée de soleil](mer/apres-open_sunny.webp) |

![Le tsunami devant les tours, crête d’écume et face striée](mer/vague.webp)

`water.gdshader` fonctionne de la même façon sur ordinateur et dans le navigateur. Seule la réfraction, réservée à Forward+, lit une copie de l’écran et de la profondeur.

- **Fond et rivage** : `nacre_island.gd` dessine une carte de 119 × 85 points avec l’altitude du fond et la distance aux murs. L’eau en tire sa transparence, sa couleur, le ressac sur les plages et l’écume au pied des immeubles noyés.
- **Houle** : `houle_nacre.png` contient les pentes, les crêtes et la dentelle d’écume. `python3 tools/generate_water_field.py` la reconstruit à l’identique. Les couches glissent d’un nombre entier de motifs par cycle, donc la boucle se referme sans saut.
- **Tours** : leur reflet est calculé à partir du relevé de `tower_dimensions.gd`. Il ne disparaît pas au bord de l’écran, et la partie haute d’Hespérie s’y incline avec la tour.
- **Lumière** : la surface s’éclaircit au passage du soleil dans les crêtes, et les reflets lointains s’élargissent au lieu de scintiller.

Sur ordinateur (Forward+), les vagues déforment aussi ce que l’on voit sous l’eau. Le rendu Web garde une simple transparence.

![Pontons et bouée vus à travers les vagues](tours/refraction.webp)

## Tours, dalle et pièces

| Avant | Après |
| --- | --- |
| ![Façade aux carrés orange](tours/avant-tower_near_sunny.webp) | ![Pièces, rideaux, lampes et reflets du ciel](tours/apres-tower_near_sunny.webp) |
| ![Dalle mouillée au soleil](tours/avant-roofeye_sunny.webp) | ![Dalle sèche](tours/apres-roofeye_sunny.webp) |
| ![Chaises en cubes et moiré](tours/avant-r_24.1.webp) | ![Chaises et moquette nette](tours/apres-r_24.1.webp) |

- `hotel_glass.gdshader` calcule derrière chaque vitre une chambre en profondeur : murs, porte, lit, rideaux, lampe. Aucune géométrie n’est ajoutée.
- `contact_shadow.gdshader` assombrit le sol au pied des meubles, avec un seul lot par pièce.
- Les 12 matières du jeu sont importées avec leurs mipmaps. Sans elles, elles scintillaient au loin.

## Mobilier et matières unies

| Avant | Après |
| --- | --- |
| ![Canapés en blocs](mobilier/avant-r_29.2.webp) | ![Canapés aux coussins arrondis](mobilier/apres-r_29.2.webp) |
| ![Lit anguleux](mobilier/avant-r_29.2.b.webp) | ![Literie arrondie](mobilier/apres-r_29.2.b.webp) |

- `fixture_batches.gd` fournit `soft()`, un bloc aux arêtes arrondies pour les assises et la literie. Les collisions ne changent pas.
- `surface_materials.gd` ajoute un grain et une usure légers aux peintures, tissus et enduits unis, sans assombrir la teinte de plus de 10 %.

## Façades et bibliothèques

| Avant | Après |
| --- | --- |
| ![Palais aux fenêtres peintes](facades/avant-palace_sunny.webp) | ![Fenêtres en retrait, corniches, colonnade côté mer](facades/apres-palace_sunny.webp) |
| ![Chapelle lisse](facades/avant-trees_sunny.webp) | ![Chapelle en pierre et toit de tuiles](facades/apres-trees_sunny.webp) |
| ![Rayonnages en gros blocs](facades/avant-r_22.3.webp) | ![Rayonnages de livres reliés](facades/apres-r_22.3.webp) |

- `nacre_resort.gdshader` habille tous les immeubles : travées entières, fenêtres en retrait, appuis, corniches et rideaux. Le réglage `cladding` choisit fenêtres, pierre ou tuiles.
- `book_spines.gdshader` découpe chaque bloc des rayonnages en volumes d’épaisseur variable.
- Ces détails sont calculés dans les shaders. Ils s’effacent avec la distance.

## Un même ciel pour les nuages, les ombres et la pluie

![Avant : le port sous un ciel presque plat](ciel-volumetrique/avant-sunny.webp)
![Après : cumulus en volume, ombres sur la mer et horizon dans la brume](ciel-volumetrique/apres-sunny.webp)

`nacre_clouds.gdshaderinc` décrit la couverture nuageuse. Le ciel la parcourt en volume. La mer, le relief et les bâtiments de l’île la relisent pour recevoir leurs ombres. Le front avance depuis le large, assombrit la lumière du jour d’un tiers au plus et mouille les surfaces, qui sèchent pendant l’éclaircie. Sur le toit d’Aube, les flaques reçoivent des impacts de pluie. Les éclairs, s’ils sont activés, illuminent l’intérieur des nuages. Tout dépend de l’horloge de mission : la pause, la reprise et les mouvements réduits s’appliquent aussi au ciel.

Dans les options, **Nuages volumétriques** permet de revenir au ciel peint si l’image ralentit.

La carte de couverture est lue en version adoucie, car ses petits détails créaient des stries verticales dans les nuages. Un bruit 3D sculpte leurs volutes.

## Niveaux de détail

`detail_budget.gd` retire les objets devenus trop petits à l’écran, jamais à moins de 150 m. Sous Windows, les dalles et les murs pleins masquent aussi ce qui se trouve derrière eux. Les collisions et les interactions ne changent pas. Les fenêtres des façades se fondent en une teinte moyenne quand elles deviennent plus fines qu’un pixel.

| Vue, profil Compatibility | Appels de dessin avant | Après |
| --- | ---: | ---: |
| Approche des deux tours | 5 617 | 1 704 |
| Vague devant le port | 5 636 | 2 156 |
| Plongée le long d’Aube | 1 612 | 588 |
| Restaurant A30 | 819 | 599 |
| Galerie des suites A29 | 1 075 | 971 |

Mesures en 1 280 × 720 sur un rendu logiciel sous Linux, occlusion active. La version Web n’utilise pas l’occlusion. Ces relevés ne donnent pas la fréquence d’images d’une carte graphique. Avec ce rendu sans GPU, une vue remplie de ciel d’orage passe de 202 à 688 ms.

## Jumelles

Le grossissement optique est de 4×. L’azimut se mesure depuis le nord de la carte. La distance affichée est mesurée entre la caméra et le repère visé dans le monde 3D. Les murs, le relief et la coque mobile d’Hespérie peuvent interrompre l’identification. Ranger les jumelles rétablit le champ de vision choisi dans les réglages et la visibilité du matériel tenu.

## Fabrication

Les bâtiments secondaires et les détails de façade partagent leurs maillages et matériaux dans des groupes de rendu. L’île comporte un terrain maillé, un réseau de voirie et des volumes de bâti. Le décor distant est exclu du calcul d’éclairage indirect des pièces de la tour. Les deux tours restent intactes pendant l’approche, puis la campagne conserve sa séquence de réplique et de basculement. La chute accidentelle du joueur déclenche désormais la reprise après la fin du rappel physique qui l’a signalée.

Lors d’une première intervention avec la graine proposée, le logo, le menu et l’arrivée d’Alpha réutilisent le monde vierge. Le temps météo repart de zéro au début du vol. La reprise d’une sauvegarde et le lancement d’une autre graine construisent leur propre monde.
