# Vérification de l’édition Nacre 3

Le projet Godot 4.7.2 porte la version `0.13.0+nacre.3`. Les 60 suites exécutées sur les sources de cette édition ont réussi leurs 10 528 assertions. Chaque exécution a utilisé un profil de sauvegarde temporaire. Le rapport donne le nombre de contrôles et le résultat de chaque scénario. [Rapport des 60 suites](tests-sources.json)

| Situation vérifiée | Résultat |
| --- | --- |
| Premier déploiement | 27 contrôles sur les entrées du menu, le nombre de mondes 3D construits, la graine, la caméra, les conditions météo et la préservation des sauvegardes. |
| Littoral et voirie | 56 contrôles sur le relief, les bâtiments, la marina, les repères et le nombre de groupes de rendu. |
| Extérieurs des tours | 34 contrôles sur les enveloppes des hôtels, les dégagements des baies et l’inclinaison d’Hespérie. |
| Jumelles et parcours depuis le toit | 28 contrôles sur l’optique et le repérage et 14 sur le parcours, dont l’entrée en mission et la reprise après une chute. |
| Relais 17 et palier 16 | 49 contrôles sur la transition de campagne, la conservation du point de reprise et la cohérence météo entre les deux mondes. |
| État de la mer, météo et confort | 66 contrôles entre la suite maritime historique et celle de Nacre. Les deux captures de la baie utilisent la même position et la même focale. |

Les paquets Windows x64 et Web distribués ont chacun réussi 405 contrôles supplémentaires. Godot a monté sous Linux l’exécutable Windows avec ses ressources incorporées, puis le paquet Web. L’exécution de l’application native sur un ordinateur Windows demeure à vérifier. [Résultats et empreintes des paquets](tests-paquets.json)

Le premier déploiement avec la graine proposée passe du logo au toit en conservant le même monde. Les essais font notamment patienter le joueur 96 secondes au menu et vérifient sa position, son équipement et la phase météo après la dépose. Ils vérifient aussi les reconstructions nécessaires quand la graine change ou qu’une sauvegarde contient déjà une intervention. [Sept suites ciblées sur le déploiement](tests-deploiement.json)

## Parcours dans le navigateur

Avant l’ajustement du démarrage, l’essai Web a traversé le menu, le déploiement Alpha et l’arrivée sur le toit. La touche **B** a grossi l’hélicoptère et affiché le relèvement et l’état de la mer. **Échap** a rendu le champ de vision et les outils. Les trois captures ont été prises à ces étapes sur cette première révision. Le lanceur a aussi servi le fichier HTML exact sur son adresse locale et reconnu son propre serveur au second lancement. [Rapport de cette première révision](essai-web.json) · [Toit](06-toit.png) · [Jumelles](07-jumelles.png) · [Retour au jeu](08-apres-jumelles.png)

Chromium utilisait WebGL 2 avec rendu logiciel. Le premier parcours abouti utilisait une fenêtre de 480 × 300. À plus grande taille, des processus ont été interrompus sur le poste de test. Les journaux système des essais suivants ont signalé des processus tués par manque de mémoire.

Le dernier essai a servi neuf fichiers vérifiés contre l’archive définitive. Le moteur et l’ouverture se sont affichés à 480 × 300. Le poste a arrêté le processus autour du clic de déploiement pendant une pénurie de mémoire enregistrée par le noyau. Sur cette révision, le parcours depuis le menu et le retour des jumelles sont couverts par les suites Godot. Une partie Web complète sur un ordinateur équipé d’un GPU reste à vérifier. [Relevé du dernier export Web](essai-web-final.json)

## Rejouer un essai

Pour rejouer une suite après importation du projet, lancer depuis le dossier contenant `prototype` la commande suivante. Chaque scénario correspond à un fichier dans `prototype/tests`.

```sh
godot --headless --path prototype --script res://tests/test_coastal_journey.gd
```
