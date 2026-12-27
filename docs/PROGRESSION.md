# Progression du jeu

Référence des bilans. Chaque ligne compte ce qui est jouable face à ce que la bible et le catalogue prévoient. Mettre à jour les chiffres dans la même livraison que le contenu, et noter la date.

Relevé du 27 décembre 2026. L’écart se mesure depuis la première livraison du même jour (corps réalistes et voix sur les lèvres).

| Indicateur | Fait | Prévu | Part | Écart | Source du total |
| --- | ---: | ---: | ---: | ---: | --- |
| Lieux de campagne jouables | 57 | 57 | 100 % | 0 | Fiches de lieux du [catalogue](CATALOGUE_ETAGES.md), sections 3 à 10. Les 40 lieux sous le 15 sont en [première version](DESCENTE_A14_SORTIE.md) |
| Refuges en service (A25, A20, A15, A10, A05, S04, B05) | 7 | 7 | 100 % | 0 | Refuges du même catalogue |
| Étages jouables revus pour la tour effondrée | 16 | 16 | 100 % | 0 | A30 à A15. A25, A20 et A15 sont gardés dégagés |
| Menaces E01 à E16 avec un acteur et son comportement | 16 | 16 | 100 % | 0 | [Fiches des ennemis](ENNEMIS_STATISTIQUES.md). E02, E09 et E10 ont maintenant une présence visible |
| Fins de campagne | 4 | 4 | 100 % | 0 | [Bible](BIBLE_DU_JEU.md), section 7 |
| Zones de l’extension Mountain Hole | 6 | 6 | 100 % | 0 | Catalogue, section 11. [Première version](MOUNTAIN_HOLE.md) |
| Outils tenus en main avec leur geste | 4 | 4 | 100 % | 0 | Hache, extincteur, Halligan, coupe-boulon. [Mains et outils](MAINS_ET_OUTILS.md) |
| Répliques radio et dialogues avec leur voix | 260 | 260 | 100 % | 0 | `tests/test_voix.gd`. Répliques des personnes escortées ajoutées. Les notes écrites restent muettes |
| Outils et corde avec leur propre son | 5 | 5 | 100 % | 0 | [Mains et outils](MAINS_ET_OUTILS.md) |
| Étages A30 à A15 traversés par script avec les vraies commandes | 16 | 16 | 100 % | 0 | [Six parcours](MAINS_ET_OUTILS.md) enchaînés par points de sauvegarde |
| Lieux sous le 15 traversés par script avec les vraies commandes | 40 | 40 | 100 % | +40 | Quatre segments, menaces actives. Même document. Les points de départ sont reconstitués |
| Zones de Mountain Hole traversées de la même façon | 6 | 6 | 100 % | +6 | `test_parcours_montagne.gd` |
| Créatures refaites au niveau des humains | 7 | 7 | 100 % | +7 | E03 à E06 et E14 à E16. [Personnages](PERSONNAGES.md) |
| Expressions de visage reliées aux scènes | 3 | 3 | 100 % | +3 | Peur, douleur, soulagement. Même document |
| Personnes escortées de A24 à A17 qui réagissent en chemin | 8 | 8 | 100 % | 0 | [Effondrements et détours](EFFONDREMENTS_ET_DETOURS.md). Léa parle pour Idris |
| Outils alternatifs, deux par emplacement | 8 | 8 | 100 % | 0 | [Mains et outils](MAINS_ET_OUTILS.md). Total fixé dans cette livraison |
| Finitions spéciales d’outils et paires de gants spéciales | 20 | 20 | 100 % | 0 | 12 finitions et 8 paires. Même document |
| Surfaces avec normales, occlusion et rugosité | 12 | 12 | 100 % | 0 | [Rendu](RENDU.md). Cartes déduites des couleurs |
| Personnages humains réalistes, sur squelette | 26 | 26 | 100 % | 0 | [Personnages](PERSONNAGES.md) : 18 personnes nommées, 4 secouristes, 4 anonymes |
| Répliques dites face à Alex avec des lèvres qui bougent | 117 | 117 | 100 % | 0 | [Personnages](PERSONNAGES.md). La radio et Alex sont exclus |
| Campagne jouée à la main du toit à une fin | 0 | 1 | 0 % | 0 | Aucune partie humaine complète n’a encore été rapportée |

Sans total prévu, campagne de Nacre : 20 personnes ou groupes à secourir, 28 preuves dans la descente, 14 barricades, 5 puits encombrés et 4 boyaux qui s’effondrent dans les étages hauts (inchangés). Mountain Hole ajoute 7 personnes, 6 preuves et 3 fins, comptées à part. 98 suites de tests (+5) et 20 984 contrôles (+299), plus 528 contrôles sur le pack exporté (+11). Pack Web : 96,5 Mo (+10,7, surtout les expressions et les créatures), pour une limite de 100 Mo par fichier.

Ces parts mesurent la présence du contenu, pas sa finition : décors, personnages et réglages restent ceux d’un prototype. Aucun pourcentage global n’est calculé, car ces lignes n’ont pas le même poids.
