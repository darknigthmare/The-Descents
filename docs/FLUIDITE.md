# Fluidité

## Mesurer sur sa machine

Menu, **Options**, **Mesurer la fluidité**. Onze vues défilent en une minute environ : l’île, trois étages de la tour, six lieux de la descente, un de la montagne. Le résultat donne les images par seconde, la durée des images lentes et un conseil. **Copier le rapport** place le détail dans le presse-papiers ; il est aussi écrit dans `user://fluidite.txt`. Il ne contient que le nom de la carte graphique, la taille d’image et les mesures. Rien n’est envoyé.

Dans un navigateur, la mesure ne dépasse pas la fréquence de l’écran : « 60 images/s » y veut dire « au moins 60 ».

Deux réglages agissent : les nuages volumétriques et la **finesse de l’image**, qui réduit la 3D sans toucher aux textes.

## Ce qui a été allégé

Pire des quatre directions depuis le même point de chaque étage, avant et après. Mesuré sans carte graphique : ces nombres comptent le travail demandé, pas une vitesse.

| Étage | Appels avant | Appels après | Triangles d’ombre avant | Après |
| --- | ---: | ---: | ---: | ---: |
| 30 | 2 739 | 1 864 | 1 637 050 | 865 646 |
| 29 | 2 933 | 2 102 | 1 356 024 | 1 128 520 |
| 28 | 3 937 | 2 316 | 1 757 598 | 1 039 480 |
| 27 | 3 780 | 2 480 | 1 918 386 | 1 058 470 |
| 26 | 3 433 | 2 177 | 1 148 494 | 739 534 |
| 25 | 3 357 | 2 036 | 1 147 946 | 652 216 |

- Le mobilier des étages hors de vue n’est plus dessiné ni projeté en ombre (`world_builder.gd`, `show_floors_near`).
- Rambardes, marches et plinthes sont dessinées par lots (`detail_budget.gd`, `batch`).
- La tour n’est plus dessinée derrière les chapitres du 16 et des étages inférieurs.

Vingt-quatre vues comparées avant et après : au plus 0,54 % de pixels nettement différents.

Sous le 15 et en montagne, le lieu le plus chargé est le versant M02, avec 349 appels.
