# Mains et outils

![Hache devant une barricade, coup de hache, extincteur, corde de rappel](Nacre/mains/vue.webp)

L’outil est tenu à droite, la torche à gauche, le centre de l’image reste libre. Les gants et les avant-bras sont modelés par `tools/build_creatures.py hands`. `scripts/mains.gd` les anime, dans la tour comme dans les chapitres du 16 à la montagne.

| Situation | Réponse |
| --- | --- |
| Marche | Deux pas par balancement ; la caméra suit le même compte |
| Course | L’outil s’abaisse et dégage la vue |
| Regard | Les mains suivent avec un léger retard |
| Réception | Les mains et la caméra descendent, puis remontent |
| Changement d’outil | L’ancien descend avant que le nouveau monte |
| Travail | La torche s’abaisse, la seconde main vient sur le manche |
| Objet ramassé, commande | L’outil s’écarte, une main ouverte se tend |
| Rappel | Une main guide le brin, l’autre freine sous le descendeur ; les deux se desserrent quand la corde file |

| Outil | Geste | Choc |
| --- | --- | --- |
| Hache | Armer, abattre, dégager : un coup toutes les 0,62 s environ | À chaque coup |
| Halligan | Enfoncer la fourche, puis peser | À chaque effort |
| Coupe-boulon | Avancer, serrer en tremblant | Quand la chaîne cède |
| Extincteur | Balayer, avec le recul du jet | Aucun |

Le choc joue le son d’impact et incline la caméra de 1,3°. **Réduire les mouvements** supprime le balancement, le retard et la secousse, et limite l’ampleur des gestes.

Les outils gardent leur taille quel que soit le champ de vision, et ne s’enfoncent plus dans les murs. Le faisceau part de la torche.

`tests/test_mains.gd` vérifie les tenues, les chocs, le retour au repos et les mouvements réduits.

## Doigts

Chaque gant a vingt os. Les doigts s’enroulent autour du manche, serrent au choc et bougent un peu au repos. La main tendue arrive ouverte et se ferme au contact. Le pouce presse la torche à l’allumage.

## Sons

Fabriqués par `tools/build_sounds.py`, sans enregistrement extérieur, dans `prototype/assets/audio/gestes/`.

| Source | Son |
| --- | --- |
| Hache, Halligan, coupe-boulon | Un choc propre à chaque outil, à l’instant de l’impact |
| Extincteur | Jet continu tant que l’on arrose |
| Outil sorti, torche | Frottement, déclic |
| Rappel | Corde qui file, plus fort avec la vitesse |

## Parcours du toit au refuge 25

`tests/test_parcours.gd` joue la mission avec les commandes du jeu : marche, regard, accroupi, E, outils, corde. Rien n’est déplacé à la main. Il fait les trois sauvetages, dégage les barricades, passe les puits encombrés et ouvre le bilan du 25 en 5 min 02 s. Il connaît le chemin : une personne mettra plus longtemps.

Les captures de ce parcours ont donné deux corrections : l’outil au repos ne cache plus le réticule, et les messages passent sous les panneaux du haut.

Avec un écran et `-- dossier`, le test garde une image par geste.

## Limites

- Les sons ont été contrôlés par leur niveau et leur spectre, jamais à l’oreille.
- Les gestes sont calculés, pas capturés.
- Dans les chapitres sous le 16, aucun outil n’est tenu : seulement la torche, la main libre et la corde.
