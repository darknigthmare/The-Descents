# Effondrements et détours

Tour intacte, chaque étage se traverse en ligne droite. Après la vague, des dalles tombées coupent cette ligne. Il faut passer par les chambres et la galerie, ramper, se balancer au rappel ou ouvrir un passage à la hache.

## Les obstacles

| Obstacle | Règle |
| --- | --- |
| Éboulement | Infranchissable. Tracé en rouille sur le plan (M). |
| Boyau, lueur verte | 1,50 m de large, 1,22 m de haut. Se traverse accroupi (Ctrl), jamais en portant quelqu’un. |
| Barricade, ruban jaune | Se dégage à la hache en 3,2 s, puis reste ouverte, y compris après une reprise. Certaines ne s’attaquent que d’un côté : ce sont les raccourcis du retour. |
| Brèche | Cloison percée entre deux pièces, praticable debout. |
| Dalle dans le puits | Bloque la corde d’un côté. Se balancer avec Q ou D pour la contourner. |

Une personne portée ou accompagnée dispose toujours d’une route debout, une fois les barricades voulues ouvertes.

Les dalles sont des plaques brisées ou des blocs. Les faces coulées gardent bulles, fissures et parfois un reste de carrelage ; les cassures montrent le gravier. La poussière se dépose dessus, l’humidité dessous. Sur les murs touchés par la vague, l’enduit s’arrache par plaques. Tout est calculé par `rubble.gdshader` et `storm_residue.gdshader`, sans texture ajoutée. Coût mesuré face aux gravats, en rendu logiciel : 6 à 9 % de temps d’image en plus.

## Ce que disent les personnes escortées

Mina, Théo, Sofia, Jeanne, Marc et Inès ont chacun quatre répliques. Léa en a trois et parle aussi pour Idris, qui entend mal.

| Moment | Règle |
| --- | --- |
| Arrêt devant un éboulement fermé | En plus du message qui demande la hache |
| Laissée derrière | À plus de 5 m pendant 1,2 s, une fois par éloignement |
| Peur | À la secousse, la personne la plus proche, à moins de 8 m |
| Noir | Lampe éteinte pendant 5 s, sauf près du résident du 22 |

Personne ne parle pendant une liaison radio, ni ne répète la même phrase en moins d’une minute. Textes dans `escort_words.gd`, règles dans `main.gd`, contrôle dans `test_companions.gd`. Rémi garde ses propres répliques au 16. Sous le 15, les personnes escortées restent muettes en chemin.

## Les répliques

La tour bouge encore. Une secousse survient toutes les 50 à 85 secondes sur les étages coupés : grondement, poussière au plafond, tension en légère hausse. Les refuges A25 et A20 et le jardin A27 restent calmes.

Quatre boyaux sont fissurés : A28, A26, A19 et A18. Une fois Alex ressorti de l’autre côté, le boyau craque pendant au moins 2,4 s puis tombe. Il attend toujours qu’Alex soit à plus de 2,2 m. À moins de 3,4 m, un éclat coûte 8 points de santé sans jamais tuer. Faire demi-tour dans le boyau ne déclenche rien.

La même secousse libère la barricade à sens unique de l’étage : elle s’ouvre alors des deux côtés. Il reste donc toujours une issue, et la sauvegarde retient le boyau fermé.

## A16 coupé en deux

Le plafond est tombé au milieu du terrain et dans le couloir des vestiaires. Le seul passage au sol est un trou dans la cloison entre les deux vestiaires, bouché par des casiers qu’Alex écarte en 3,5 s. Rémi ne part qu’une fois ce trou ouvert. L’escorte marche 72 m. Alex, seul, peut toujours traverser par le câble de la coursive.

## Longueur de la traversée

Plus court chemin mesuré entre l’arrivée et le départ suivant, barricades à sens unique fermées tant que leur bon côté n’est pas atteint.

| Étage | Intact | Après la vague |
| --- | ---: | ---: |
| A30 | 6 m | 69 m |
| A29 | 6 m | 95 m |
| A28 | 6 m | 139 m |
| A27 | 6 m | 19 m |
| A26 | 6 m | 158 m |
| A25, refuge | 13 m | 13 m |
| A24 | 6 m | 51 m |
| A23 | 6 m | 40 m |
| A22 | 13 m | 154 m |
| A21 | 13 m | 139 m |
| A20, refuge | 13 m | 13 m |
| A19 | 13 m | 137 m |
| A18 | 13 m | 147 m |

A27 et les deux refuges sont des respirations volontaires. A17 est coupé lui aussi, mais n’a pas de départ suivant à mesurer. Cinq puits sont encombrés : R31_30, R29_28, R27_26, R24_23 et R22_21.

## Modifier le tracé

Les tables `CUTS`, `BREACHES`, `CHOKES` et `FALLS` de `prototype/scripts/ruins.gd` alimentent à la fois le décor, les collisions, le plan et les tests. Après une modification :

```sh
godot --headless --path prototype --fixed-fps 60 --script res://tests/test_ruin_routes.gd
godot --headless --path prototype --fixed-fps 60 --script res://tests/test_ruin_progress.gd
```

Le premier inonde chaque étage avec les capsules debout et accroupie et vérifie que tout objectif reste accessible, boyaux ouverts puis tombés. Le second joue les puits, le boyau, la hache, l’effondrement annoncé et la reprise avec le vrai contrôleur. Pour A16, les tables `COLLAPSES` et `PASSAGE` sont dans `content/a16/architecture.gd`, vérifiées par `test_a16_geometry_routes.gd`.
