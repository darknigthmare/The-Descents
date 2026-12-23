# Mains et outils

![Hache en main, levier au Halligan, main tendue, mains sur la corde](Nacre/mains/vue.webp)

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
| Rappel | Une main guide le brin, l’autre freine sous le descendeur |

| Outil | Geste | Choc |
| --- | --- | --- |
| Hache | Armer, abattre, dégager : un coup toutes les 0,62 s environ | À chaque coup |
| Halligan | Enfoncer la fourche, puis peser | À chaque effort |
| Coupe-boulon | Avancer, serrer en tremblant | Quand la chaîne cède |
| Extincteur | Balayer, avec le recul du jet | Aucun |

Le choc joue le son d’impact et incline la caméra de 1,3°. **Réduire les mouvements** supprime le balancement, le retard et la secousse, et limite l’ampleur des gestes.

Les outils gardent leur taille quel que soit le champ de vision, et ne s’enfoncent plus dans les murs. Le faisceau part de la torche.

`tests/test_mains.gd` vérifie les tenues, les chocs, le retour au repos et les mouvements réduits.

## Limites

- Les doigts ne bougent pas : deux poses, fermée et ouverte.
- Les gestes sont calculés, pas capturés.
- Dans les chapitres sous le 16, aucun outil n’est tenu : seulement la torche, la main libre et la corde.
