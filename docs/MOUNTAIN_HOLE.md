# Mountain Hole

![La passerelle de corde au-dessus du ravin](Nacre/montagne/passerelle.webp)

Un autre massif, la même nuit. Camille Roche, secours en montagne, cherche six personnes sous un glacier. L’intervention s’ouvre depuis le menu principal, à tout moment. Elle a ses personnages, sa sauvegarde, ses pièces et ses fins : rien n’y raconte comment Nacre se termine.

## Lieux

| Code | Lieu | Ce qu’on y fait |
| --- | --- | --- |
| M01 | Le camp du col | Refuge : écouter Maud, ramener le gardien, préparer les cordes |
| M02 | Le versant effondré | Franchir le ravin par la passerelle, ou descendre et remonter la paroi |
| M03 | La bouche | Répondre à une voix, passer sous les paquets d’eau, quitter le jour |
| M04 | Le réseau | Retrouver deux personnes sans réveiller la colonie ni les Creuseurs |
| M05 | La station oubliée | Rétablir le courant, conduire le témoin, éviter le Veilleur |
| M06 | Le puits profond | Serrer trois freins de haut en bas, décider de la roue, remonter |

Sept personnes, six pièces, trois fins : la cordée au complet, la montagne se tait, sous scellés.

## Gestes nouveaux

| Geste | Règle |
| --- | --- |
| Passerelle de corde | Au pas, elle porte. En courant, elle se balance puis vous jette contre les cordes après 1,3 s |
| Rafale | Annoncée 3 s avant. Se baisser, ou attendre au bord |
| Paroi à prises | Chaque prise arrête la main. L’éprouver (maintenir, 1 s) ou forcer. Une prise pâle et fendue lâche : 9 points et deux mètres |
| Relais | Sous la roche, la radio est coupée tant que le relais du lieu n’est pas dressé. Sans lui, le camp ne peut hisser personne |
| Colonie | Lampe braquée ou course : elle bruisse, puis part et éteint la lampe |

## Code

`content/descente/lieux/montagne.gd` contient les lieux, `montagne.gd` le chapitre. Le moteur est celui de [la descente](DESCENTE_A14_SORTIE.md). La sauvegarde est un fichier distinct ; un pointage qui mélangerait les deux campagnes est refusé.

`tests/test_montagne.gd` joue les six lieux jusqu’à la fin et éprouve la passerelle, la rafale, la paroi, la colonie et le recommencement.

## Limites

- Personne n’a encore joué l’extension à la main. Durée et difficulté restent à régler.
- Vent, rafales, roue et colonie ont leurs sons, tous fabriqués et jamais jugés à l’oreille. Les répliques sont en voix de synthèse.
- La météo du col est fixe : neige légère et soleil bas, sans cycle.
