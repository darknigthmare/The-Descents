# Essais de l’édition Aube A16.2

Le projet a été exécuté sous Godot 4.7.2. Les 49 suites de la campagne comptent 9 350 assertions, dont 294 sur l’agrandissement des étages, les seuils et le toit. Cinq suites complémentaires portent sur le chapitre A16 dans le projet intégré.

| Suite complémentaire | Contrôles réussis |
| --- | ---: |
| Géométrie du terrain, de la coursive et des vestiaires | 861 |
| Marche, attente et accompagnement de Rémi | 24 |
| Validation, écriture et restauration du pointage | 50 |
| Navigation dans les menus au clavier et à la manette | 13 |
| Accès depuis le relais 17, seconde visite et retour à la campagne | 43 |

L’escorte testée parcourt 52,75 m en 1 807 pas de simulation avec un appui à chaque pas. Les contrôles de la campagne chargent un état réel du relais 17 via le système de sauvegarde. Le chapitre conserve la consultation de la caméra 04 entre deux visites. Le bilan, le monde initial et les octets de la sauvegarde principale sont vérifiés au retour.

Le script de contrôle des ressources exportées a aussi réussi 394 assertions sur le fichier Windows et 394 sur le paquet Web. Les deux paquets ont été montés dans Godot sous Linux. Le navigateur Chromium a démarré la campagne avec WebGL 2 et affiché le menu. Pour le chapitre autonome, la navigation du briefing au jeu, le plan, la pause et le pointage après rechargement ont été contrôlés dans le navigateur.

Les statistiques des suites et les empreintes SHA-256 des paquets se trouvent dans **resume-final.json**. Les vues du **restaurant du 30** et de la **galerie du 29** ont été prises avec des positions de caméra préparées dans le jeu. Le relevé **rendu-a16.json** compare la charge géométrique du chapitre avant et après la mise à jour pour quatre cadrages identiques. Le rendu logiciel des essais Web ne constitue pas une mesure de fréquence d’image sur ordinateur de jeu.
