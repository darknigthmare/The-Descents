# Mains et outils

![Hache devant une barricade, coup de hache, extincteur, corde de rappel](Nacre/mains/vue.webp)

L’outil est tenu à droite, la torche à gauche, le centre de l’image reste libre. Les gants et les avant-bras sont modelés par `tools/build_hands.py`, à partir du même corps anatomique que les personnages. `scripts/mains.gd` les anime, dans la tour comme dans les chapitres du 16 à la montagne.

| Situation | Réponse |
| --- | --- |
| Marche | Deux pas par balancement ; la caméra suit le même compte |
| Course | L’outil s’abaisse et dégage la vue |
| Regard | Les mains suivent avec un léger retard |
| Réception | Les mains et la caméra descendent, puis remontent |
| Changement d’outil | L’ancien descend avant que le nouveau monte |
| Travail | La torche s’abaisse, la seconde main vient sur le manche |
| Objet ramassé, commande | L’outil s’écarte, une main ouverte se tend |
| Rappel | Une main guide le brin tressé, l’autre freine sous le descendeur ; les deux se desserrent quand la corde file et la poignée bascule |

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

## Autres outils, finitions et gants

Menu principal ou Options, puis **Équipement et finitions**. Le choix est enregistré avec les réglages et s’applique aussitôt, même en pause.

| Travail | Dotation | Autres outils (travail / marche) |
| --- | --- | --- |
| Dégager | Hache | Masse (+30 % / −10 %), pioche (+15 % / −5 %) |
| Éteindre | Extincteur | CO₂ (+30 % / −10 %), brouillard d’eau (−15 % / +6 %) |
| Forcer | Halligan | Pied-de-biche (−15 % / +6 %), barre à mine (+30 % / −10 %) |
| Couper | Coupe-boulon | Cisaille hydraulique (+40 % / −12 %), disqueuse (+20 % / −6 %) |

Un autre outil garde la touche, le geste, le son et les charges de l’outil de dotation. Aucun passage n’en dépend, et les sauvegardes restent valables.

![Les douze finitions, sur la hache et le Halligan](Nacre/mains/finitions.webp)

Douze finitions pour chaque outil : Marée, Braise, Nacre, Damas, Signal, Givre, Kintsugi, Carbone, Aurore, Épave, Relevé de l’île, Abysses. Huit paires de gants en plus de la paire de secours. Tout est disponible dès le départ.

`scripts/loadout.gd` tient les listes, `shaders/finish.gdshader` dessine les motifs, `tools/build_creatures.py arms` sculpte les modèles, `tests/test_loadout.gd` vérifie le tout. À partir du 16, les chapitres ont leur propre rythme de travail et de marche : seul l’aspect y suit.

## Portage

La personne secourue repose en travers des deux bras, la tête à droite. Deux vrais gants tiennent les poignées jaunes de la sangle et suivent la marche. **Réduire les mouvements** les immobilise.

Tant que quelqu’un est porté, le panneau radio monte sous les messages : mains et visage restent visibles.

## Rappels à l’écran

Les rappels s’effacent quand ils ont servi. **H** les ramène pendant dix secondes.

| Rappel | Reste affiché |
| --- | --- |
| Touches, en bas | 30 s de jeu |
| Liste des étages | 7 s, puis à chaque changement |
| Outils | 6 s, puis à chaque changement ou devant un point de travail |
| Touches de la corde | 14 s passées sur la corde |
| Panneau d’escalier | 5 s passées dans un escalier |

## Parcours du toit à la sortie

Six tests jouent la campagne avec les commandes du jeu : marche, regard, accroupi, E, outils, corde, clavier. Rien n’est déplacé à la main. Chacun repart du point de sauvegarde laissé par le précédent.

| Test | Trajet | Temps de jeu |
| --- | --- | --- |
| `test_parcours.gd` | Toit → 25, trois sauvetages | 5 min 12 s |
| `test_parcours_galerie.gd` | 25 → 23, Léa et Idris remontés | 1 min 35 s |
| `test_parcours_commerces.gd` | 23 → 20, Mina, Théo et Sofia | 6 min 31 s |
| `test_parcours_residences.gd` | 20 → 17, relais vérifié | 3 min 33 s |
| `test_parcours_retour.gd` | 17 → 20 → 17, Jeanne, Marc et Inès | 4 min 37 s |
| `test_parcours_seize.gd` | 16 et 15, Rémi, refuge, choix de l’accès | Non mesuré |

Ils connaissent le chemin : une personne mettra plus longtemps.

Le trajet de 25 à 15 a révélé quatre défauts, corrigés :

- un rescapé arrêté par un éboulement fermé ne disait pas pourquoi : un message nomme la personne et demande la hache ;
- cette personne masquait l’éboulement, qui ne pouvait plus être visé ;
- un rescapé restait figé si le joueur se tenait sur son chemin ;
- dix-sept constats et gestes d’Alex étaient muets.

Au 16, l’objectif dit maintenant de rejoindre Rémi quand il attend au tableau.

### Sous le refuge du 15

Cinq autres tests, sur le même joueur automatique (`test_parcours_descente.gd`), couvrent les 40 lieux sous le 15 et Mountain Hole, menaces et dangers actifs. Chaque segment part d’un pointage reconstitué, pas de celui du précédent. Le joueur cherche lui-même ce qui reste à faire, contourne les menaces, recule devant un coup annoncé, éclaire le Noyé, s’accroupit sous les passages bas et attend le calme avant un danger au sol.

| Test | Trajet | Temps de jeu |
| --- | --- | --- |
| `test_parcours_descente.gd` | 14 → 6, puis toute l’Hespérie | 10 min 28 s |
| `test_parcours_rivage.gd` | 5 → 0 | 2 min 04 s |
| `test_parcours_souterrains.gd` | S01 → S07 | 3 min 06 s |
| `test_parcours_seuil.gd` | B01 → sortie, fin au jour | 6 min 43 s |
| `test_parcours_montagne.gd` | M01 → M06, fin en cordée | 4 min 40 s |

Ils ont révélé cinq défauts, corrigés :

- au 9, fermer le volet sur l’opérateur enfermait le joueur sans issue : la chambre de la patiente donne maintenant sur le sas ;
- en S03, le Porteur restait planté dans la seule porte menant au projecteur : il la passe pendant sa ronde ;
- au 9, un Veilleur neutralisé bouchait un couloir : une menace apaisée s’y range contre le mur ;
- au nœud I04, des pavillons d’écoute occupaient des cases dites libres : personne n’est plus conduit à travers ;
- au 13 et au salon d’Hespérie, un simple angle mort annulait une ronde observée : il faut maintenant la perdre de vue cinq secondes. La figure marche aussi plus vite.

Avec un écran et `-- dossier`, chaque test garde une image par moment.

## Limites

- Les sons ont été contrôlés par leur niveau et leur spectre, jamais à l’oreille.
- Les gestes sont calculés, pas capturés.
- Dans les chapitres sous le 16, aucun outil n’est tenu : seulement la torche, la main libre et la corde.
