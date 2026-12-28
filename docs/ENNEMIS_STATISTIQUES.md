# Présences ennemis et statistiques de rencontre

**Base v0.8.0 — Une présence perceptive et seize archétypes de campagne ; annotations de périmètre v0.12.0 — 25 novembre 2026**

Le joueur affronte des situations qu’il peut lire, vérifier et modifier. Le bestiaire sert la mission de sauvetage : il ne transforme pas chaque étage en arène à nettoyer. Une routine ancienne, une voix imitée et un animal territorial n’utilisent pas les mêmes règles, même si tous peuvent créer de la tension.

La figure E00 du spa devient une présence perceptive dans la 0.8 : elle ne poursuit plus le joueur et ne lui inflige aucun dégât. Les seize archétypes E01 à E16 ci-dessous sont des spécifications de campagne, avec des valeurs initiales à tester. Aucun chiffre proposé n’est présenté comme une mesure issue d’une partie de campagne ou d’un équilibrage déjà validé.

La 0.8 conserve le périmètre jouable toit–25 et ralentit la révélation de l’horreur. Le dossier et l’épilogue du refuge n’ajoutent ni adversaire ni combat final. Le fragment de relais laisse l’origine du signal ouverte ; il ne confirme pas la présence d’un archétype de campagne dans le secteur jouable. La simulation de mission et la présentation restent suspendues pendant la lecture du journal et après la clôture de mission.

## Périmètre des présences dans la candidature v0.12

Le [supplément A22–A20](CONTINUATION_A22_A20_V0.12.md) étend le secours jusqu’au refuge 20. Les fiches E01–E16 ci-dessous conservent leurs valeurs et implantations **proposées pour la campagne**. Sous le 15, les valeurs jouées sont dans `content/descente/menace.gd`. Seuls les comportements explicitement intégrés sont décrits comme tels ; le nom d’un archétype ne livre pas l’ensemble de sa fiche.

| Présence intégrée | Comportement limité au prototype | Ce qui reste une spécification |
| --- | --- | --- |
| Routine E01 au 23, depuis v0.10 | Apparition facultative sans attaque ni poursuite | Développements de campagne et fonction d’enquête générale de la fiche E01 |
| Retranché au 22, v0.12 | Occupant fixe réagissant à la proximité et à la lampe ; dialogue d’apaisement facultatif, à distance et lampe abaissée | La confrontation complète se joue au **21**, voir la fiche E11 |
| Forme distante des cuisines au 21, v0.12 | Manifestation visuelle sans attaque, destinée à prolonger le doute | Identité démontrée, ennemi corporel et explication infernale |

Le Retranché du **22** adapte localement le thème d’E11 sans déplacer le canon de campagne de sa fiche au **21**. Il ne compte pas parmi les trois personnes à recevoir au refuge 20, et son apaisement ne conditionne pas leur bilan. Sa réaction peut augmenter la pression ressentie par Alex ; aucune statistique d’attaque de la fiche E11 n’est active dans cette scène. Les règles réellement utilisées viennent de [commerce_director.gd](../prototype/scripts/commerce_director.gd) et [commerce_presentation.gd](../prototype/scripts/commerce_presentation.gd).

Les deux documents des commerces et des cuisines rapprochent des faits antérieurs à la catastrophe sans attester l’Enfer. Le faux appel E02 proposé pour A22, les autres humains hostiles, les expériences et les rencontres infernales non intégrées restent à produire. Les nouvelles présences ne confirment ni le sort de Bravo ni une interprétation unique des perceptions. La progression conserve les signes discrets puis récurrents avant les développements humains et infernaux de campagne.

## Convention des statistiques

Les distances sont en mètres, les vitesses en mètres par seconde, les durées en secondes et les dommages en points sur une santé de référence de 100. Les valeurs correspondent au mode de campagne « Référence » proposé. La marche actuelle d’Alex est de 3,7 m/s, sa vitesse avec une victime de 2,4 m/s, et sa course de 6 m/s ; ces repères motivent les vitesses de poursuite et les fenêtres de repli.

Un temps d’annonce commence lorsque le joueur peut percevoir une intention hostile, pas lorsque le script décide intérieurement de l’attaque. Une détection requiert une visibilité ou un événement conforme à la fiche. Une porte opaque bloque une vision ; une simple distance ne doit pas faire traverser un mur. La présence perceptive du spa n’est pas une IA de combat : ses limites sont décrites séparément.

Les points de vie de combat ne sont pas un champ obligatoire pour une présence sans corps. La Rémanence et le Répondant ne deviennent pas « tuables » pour remplir une colonne. Lorsqu’une créature corporelle possède une vitalité interne proposée, sa résolution pacifique et la protection des personnes restent possibles ; l’interface ne demande pas de vider une jauge pour poursuivre.

| Code | Famille | Rôle principal | Statut |
| --- | --- | --- | --- |
| E00 | Rémanence du spa | Présence récurrente encore interprétable, sans contact hostile | Présentation jouable v0.8 |
| E01 | Rémanence | Observer une routine et lire une route | Jouable au 13 et dans Hespérie ; présence sans attaque au 23 |
| E02 | Répondant | Vérifier une voix et son contexte | Jouable aux S06 et 666 : une silhouette de dos appelle, la voix continue radio coupée |
| E03 | Noyé sec | Retirer un bruit qui masque l’approche | Jouable au 11 et dans les vestiaires S02 |
| E04 | Porteur | Protéger une personne et préparer un détour | Jouable au bassin S01 et aux galeries S03 |
| E05 | Veilleur | Gérer une émission et un cône d’observation | Jouable au 9, au sas S07 et à la station M05 |
| E06 | Creuseur | Traverser un territoire sans l’agresser | Jouable aux cavernes S05 et au réseau M04 |
| E07 | Délié | Reconnaître une personne dans une crise | Jouable au 9 |
| E08 | Contremaître | Comprendre puis modifier une ronde | Jouable au bunker B04 |
| E09 | Chambre qui écoute | Maintenir des repères dans un espace réactif | Jouable au 14, B02 et 666 : les combinés pendus se tournent vers ce qu’ils entendent |
| E10 | Chœur bas | Rompre les liaisons du seuil | Jouable au nœud I04 : une tour de visages reliée à trois stations, qui aspire avant chaque vague |
| E11 | Retranché | Désamorcer ou contourner une violence humaine territoriale | Jouable au 21, humain |
| E12 | Débusqueur | Lire les angles et rompre une poursuite humaine limitée | Jouable au 18, humain |
| E13 | Fidèle du protocole | Isoler une menace humaine liée aux essais | Jouable au 9 et au dispositif B06, humain |
| E14 | Pénitent des chaînes | Lire une attaque matérielle et exploiter ses attaches | Jouable aux galeries I02 |
| E15 | Souffleur de scories | Traverser une zone de projection annoncée | Jouable aux ouvrages I03 |
| E16 | Gardien de brèche | Ouvrir le retour par trois objectifs de liaison | Jouable au nœud I04 |

## E00 Présence perceptive du spa

**Silhouette et rôle actuels.** Une forme humaine sombre, à distance du trajet de Nora, revient dans le champ puis se retire. Elle participe à l’escalade entre l’aperçu fugace des suites et une rémanence plus insistante. Elle ne reçoit ni nom démoniaque, ni statut d’ennemi confirmé. La phrase de Nora exprime ce qu’elle croit avoir vu ; elle ne donne plus un tutoriel de combat contre une créature déjà identifiée.

| Paramètre actuel v0.8 | Valeur ou règle |
| --- | --- |
| Lieu | Spa du 26, point de présentation hors du trajet de secours |
| Nature | Manifestation visuelle échantillonnée, sans collider de menace |
| Poursuite | Aucune ; pas de déplacement dirigé vers Alex |
| Dommages | 0 ; aucun contact hostile ni minuteur d’attaque |
| Coût de perception | Aucun prélèvement de santé, d’air ou de consommable par la manifestation |
| Fusée | Masque les silhouettes pendant les 20 s actives ; lumière et baisse de stress ordinaires conservées |
| Priorités | Secours, rappel, incident actif, écrans de lecture et présentations prennent la priorité |
| Persistance | Horloge transitoire ; les indices déjà visités sont traités à la reprise selon le directeur, sans nouveau champ de sauvegarde |
| Fin de mission | Présentation suspendue ; aucune apparition derrière le bilan ou l’épilogue |

La mise en scène n’atteste pas un exorcisme lorsqu’une fusée masque la forme. Elle n’établit pas davantage qu’un humain réel aurait été blessé par la lumière. Les témoins et indices du secteur restent insuffisants pour nommer l’Enfer. Les durées et conditions exactes sont portées par `horror_director.gd` et ses tests.

**Historique utile.** Avant la 0.8, le prototype essayait ici une poursuite directe avec dommage de contact. Ce comportement est retiré de l’ouverture : il révélait trop tôt une menace physique et réduisait la progression demandée. Les chiffres de cet ancien essai ne sont plus les paramètres actifs d’E00.

## E01 La Rémanence

**Rôle et apparence.** Employé ou visiteur reproduisant une action banale dans un lieu endommagé : porter un plateau, fermer une porte inexistante, compter une rangée de chaises. La tenue et la trajectoire appartiennent à une époque reconnaissable. Introduire cette présence avant la première menace corporelle pour enseigner que toute silhouette n’est pas un adversaire à repousser.

**Valeurs proposées.** Taille 1,6 à 1,9 m ; vitesse de routine 0,6 à 1 m/s ; boucle de 12 à 18 s ; distance de première lecture 8 à 14 m ; fondu d’entrée et de sortie de 0,8 s. Dommages 0, portée d’attaque inexistante, poursuite 0. Pas de points de vie. Une seule routine active dans une pièce, deux occurrences principales maximum dans un même secteur narratif.

**États et règle.** Dormante, routine visible, répétition attendue, observation consignée, retirée. La séquence reste identique pour une même occurrence. Une variation après observation doit être écrite comme une autre étape et posséder un indice, pas résulter du hasard d’animation. La Rémanence ne tourne pas soudainement vers le joueur pour le frapper.

**Contrejeu et usage.** Attendre depuis un appui sûr, suivre à distance, comparer le trajet à un plan. La routine peut révéler une porte de service cachée par une cloison récente. La sortie principale ne dépend pas de toucher la figure. Une source lumineuse ne la détruit pas ; une mesure ou un témoin enrichit la preuve.

**Son, placement et reprise.** Pas, vaisselle ou fragment de phrase répétés à l’identique, sous-titrés comme reprise. Première scène proposée à A23, développement dans H-SALON. Reprendre la partie repart du début d’une boucle lisible si la preuve n’est pas acquise ; le journal empêche de la compter plusieurs fois. Recette : voir deux cycles, couper le son, quitter avant la fin, revenir avec preuve déjà consignée.

## E02 Le Répondant

**Rôle et apparence.** Présence vocale sans silhouette obligatoire. Elle imite le phrasé d’un secouriste ou d’un proche à partir de fragments disponibles. Elle connaît ce qui a été enregistré, mais échoue sur un détail récent vérifié. L’écho facultatif de Bravo est une préparation à cette règle ; il ne prouve pas à lui seul que le Répondant en est l’auteur.

**Valeurs proposées.** Fenêtre d’appel de 6 à 10 s ; délai minimal de 90 s après une communication importante ; au plus un appel trompeur dans une fenêtre de 4 min ; deux indices de vérification accessibles ; réponse contextuelle donnée en 2 à 4 s. Dommages directs 0, points de vie sans objet. Une erreur ajoute au plus 8 points de stress et un détour borné de 20 à 40 s, sans détruire un sauvetage.

**États et règle.** Fragment disponible, canal libre, imitation, question de contrôle, incohérence observable, retrait ou réponse différée. Un appel prioritaire réel interrompt sa présentation. L’entité ne peut annoncer comme système que le toit n’est plus sûr ou que le registre a été effacé. Les paroles fausses restent des paroles attribuées à une source, pas une modification de l’objectif certifié.

**Contrejeu.** Demander un détail du dernier transfert, comparer au journal, couper le canal, rejoindre un relais authentifié. Ignorer l’appel ne bloque pas la campagne. Les questions utilisent des données déjà connues et consultables ; aucun test de mémoire rapide n’est requis. Un témoignage indépendant permet de résoudre la contradiction sans reconnaître une voix d’acteur.

**Présence en jeu.** En S06 et P666, la voix a une silhouette facultative : l’enregistrement troué de la personne imitée, de dos, sans yeux. La lampe ou l’approche l’efface. [Modèle](PERSONNAGES.md).

**Son, placement et reprise.** Même traitement de base que les vrais secours ; l’erreur vient du contexte ou du timing. A22 introduit le faux appel, A17 permet sa vérification. Les événements sont persistés et ne redémarrent pas après chaque chargement. Recette : priorité de transport, journal plein, sous-titres longs, source inconnue sans stéréo et choix de ne pas répondre.

## E03 Le Noyé sec

**Rôle et silhouette.** Forme humaine couverte de dépôts secs dans une pièce où l’eau ne justifie pas sa présence. Elle avance lorsque le bruit d’une machine masque ses pas. Le joueur apprend à transformer le paysage sonore en moyen de surveillance.

**Valeurs proposées.** Taille 1,85 m, enveloppe 0,65 m ; marche masquée 1,25 m/s ; déplacement à découvert 0,35 m/s ; perception visuelle à 12 m dans un cône de 100° avec visibilité réelle ; télégraphe d’approche finale 1,4 s ; portée d’attaque 1,5 m ; dommage 15 ; récupération 4 s ; poursuite limitée à 12 m de sa zone d’origine. Pas de mort par points de vie : la rencontre se résout en retirant son couvert sonore ou en fermant sa route.

**États et règle.** En attente, bruit couvrant présent, approche, entendu, hésitation, attaque annoncée, repli. L’arrêt de la machine gèle l’approche rapide et expose les pas ; une lampe maintenue sur la forme pendant 1,5 s impose une hésitation de 3 s. Une fusée crée une fenêtre de passage de 10 s, avec retour annoncé après l’extinction. Ces valeurs doivent être évaluées face au portage à 2,4 m/s.

**Contrejeu et échec.** Couper la pompe, déplacer une source de bruit pour lire le passage, éclairer, refermer une porte. La première erreur coûte une atteinte et un recul vers un appui, sans enchaînement de coups. Le joueur peut toujours quitter le secteur par le chemin protégé ; aucune apparition derrière lui ne bouche la seule issue.

**Son, placement et reprise.** Les pas deviennent nets lorsque le moteur s’arrête ; sous-titre directionnel optionnel et poussière au sol donnent une information visuelle. Première scène complète proposée en H-CHAMBRES ou A09, pas au restaurant. Maximum un Noyé actif. Un checkpoint restaure la forme dans sa poche de départ, loin du joueur, et conserve les machines déjà arrêtées.

## E04 Le Porteur

**Rôle et silhouette.** Grande forme ramassée, épaules chargées, membres visibles avant le corps entier. Elle déplace des objets et, dans une scène de campagne, emporte Alma vers une galerie. Cette séparation est un événement écrit ; une prise en charge déjà certifiée au réseau supérieur n’est jamais annulée par un spawn aléatoire.

**Valeurs proposées.** Taille au repos 2,3 m, largeur 1,1 m ; marche 1,1 m/s ; engagement bref 2,5 m/s pendant 3 s maximum ; perception à 10 m dans 90° ; préparation visible 2,2 s ; portée 1,8 m ; dommage 24 ; récupération 6 s ; poursuite de 8 m avant réorientation. Pas de victoire par dégâts. Deux sources de lumière convergentes pendant 2 s le font reculer de 3 m et ouvrent une fenêtre de 7 s.

**États et règle.** Garde un seuil, détecte, protège une charge, avance, se couvre de la lumière, recule, retourne à son objectif. Il poursuit une fonction concrète ; il n’apparaît pas au hasard pour augmenter la difficulté. Ses trajets ne peuvent traverser une porte plus étroite que sa silhouette. Dans le jeu, il passe une porte simple pendant sa ronde, mais ne la franchit pas en poursuite.

**Contrejeu.** Préparer une deuxième lumière fixe, attirer l’attention vers un objet, fermer une porte lourde ou emprunter une ouverture latérale. Le joueur observe d’abord la réaction au faisceau avant de devoir l’exécuter avec une personne. Une hache ne suffit pas à arrêter l’élan ; un geste de défense éventuel donne seulement le temps d’atteindre un appui.

**Son, placement et reprise.** Frottement d’objet, souffle bas et appuis lourds, sans cri permanent. Séquence principale après la chute dans S01 ; une reprise ultérieure maximum avant le bunker. Au chargement, Alma est soit encore dans l’état d’avant la séparation, soit dans l’état narratif suivant, jamais attachée à un acteur suspendu au milieu d’une animation.

## E05 Les Veilleurs

**Rôle et silhouette.** Présences liées aux postes d’observation SILLAGE : corps minces, tête orientée vers une source d’émission, gestes économes. Elles réagissent à une radio ou à un équipement actif, ce qui donne une raison de connaître la source de chaque signal.

**Valeurs proposées.** Taille 2 m ; ronde 0,8 m/s ; investigation 1,8 m/s ; rayon d’audition d’une émission 14 m, réduit par les cloisons du niveau ; vision 11 m, cône 70° ; acquisition de 1 s ; annonce d’attaque 1,2 s ; portée 1,4 m ; dommage 18 ; récupération 4,5 s. Mémoire d’une dernière émission 6 s. Un leurre attire au moins 5 s ; une émission continue ne verrouille pas éternellement le joueur.

**États et règle.** Surveillance, émission détectée, investigation au dernier point, recherche, attaque annoncée, retour. Une radio coupée ne rend pas Alex invisible si celui-ci est déjà devant la figure ; elle supprime le nouvel indice sonore. La lampe ne l’efface pas automatiquement. Pas de points de vie affichés ; deux frappes défensives espacées peuvent interrompre une poursuite, sans nettoyer la zone.

**Contrejeu.** Couper un poste, poser un leurre sonore, traverser derrière un obstacle, attendre la fin d’une rotation de caméra. Un appel obligatoire de mission attend une position sûre ou suspend cette rencontre pour éviter un piège imposé par le scénario.

**Son, placement et reprise.** Servos du poste, parasites et pas espacés ; les émissions actives ont un signe visuel. A17 enseigne le réseau sans Veilleur agressif ; H-OBSERVATION ou S07 porte la première épreuve. Maximum deux Veilleurs avec cônes non superposés sur toute l’issue. Reprise aux postes, jamais en contact immédiat avec Alex.

## E06 Les Creuseurs

**Rôle et silhouette.** Faune cavernicole altérée, basse, aux membres adaptés au relief. Les nids, débris et traces précèdent la créature. Son comportement territorial permet d’éviter le combat et fait lire la hauteur du sol comme une ressource.

**Valeurs proposées.** Corps de 0,9 m de long sur 0,45 m de haut ; déplacement prudent 1 m/s ; approche 2,8 m/s ; bond court de 4,2 m/s pendant 0,5 s après une annonce de 1 s ; détection de vibrations à 8 m pour la marche et 13 m pour la course ; hors sol, détection divisée par deux selon les surfaces prévues. Portée de morsure 0,9 m ; dommage 10 ; récupération 3 s ; vitalité interne initiale 40, repli automatique à 20 pour éviter une mise à mort obligatoire.

**États et règle.** Nid, écoute, inspection d’une vibration, avertissement, défense, repli. Le joueur qui recule de 6 m hors du territoire et cesse de produire des chocs pendant 4 s rompt l’engagement. L’animal ne suit pas Alex sur une échelle ni dans un refuge.

**Contrejeu.** Marcher lentement, traverser une voie haute, lancer un objet de leurre à un point préparé, détourner une machine vibrante. La lampe montre les traces mais n’est pas une arme universelle. Une défense à l’outil repousse ; l’équilibrage doit favoriser le détour plutôt que l’acharnement.

**Son, placement et reprise.** Grattements, clics et déplacement de cailloux avec alternatives visuelles. S05 introduit un nid ; maximum trois individus, un seul attaquant à la fois, délai minimal de 2 s entre engagements de membres différents. Aucun nid ne couvre simultanément les deux trajets de sortie. La reprise remet les animaux dans leur territoire avec une grâce d’observation.

## E07 Les Déliés

**Rôle et silhouette.** Personnes transformées ou désorientées qui conservent des réactions à un nom, un objet ou une routine. Les signes humains doivent rester reconnaissables. Le joueur peut préserver une distance, établir un contact et ouvrir un passage sans devoir exécuter la personne.

**Valeurs proposées.** Taille humaine ; déambulation 0,5 m/s ; agitation 1,7 m/s ; approche de reconnaissance 0,6 m/s ; portée de voix 6 m ; fenêtre de réponse 4 s sans compte à rebours punitif ; annonce d’agitation 1,5 s ; portée de saisie 1,2 m ; dommage de bousculade 8 ; récupération 5 s. Vitalité de combat non utilisée dans la boucle de sauvetage. Une reconnaissance correcte stabilise pendant au moins 20 s.

**États et règle.** Repli, stimulus, agitation, repère reconnu, interaction courte, route protégée. Le nom n’est efficace que si le joueur a obtenu une preuve ; répéter au hasard une liste de noms n’est pas un puzzle. Après un échec, un autre indice permet de comprendre la réaction.

**Contrejeu et résultat.** Réduire le bruit, montrer l’objet personnel depuis une distance sûre, appeler la personne identifiée, ouvrir une séparation physique. Le journal distingue contact établi, aide en cours et prise en charge confirmée. Une personne confiée à un refuge ne redevient pas un ennemi pour remplir un quota de rencontre.

**Son, placement et reprise.** Respiration et mots fragmentaires, sous-titres respectueux qui ne diagnostiquent pas la personne. Présence proposée à A09 ou B02 ; une seule interaction de ce type active avec un rescapé en cours. La reprise conserve les indices et la relation acquise, puis replace les acteurs dans une configuration non collée.

## E08 Le Contremaître

**Rôle et silhouette.** Ancien responsable technique pris dans une répétition. Il vérifie des circuits, compte des gestes et corrige ce qui lui paraît hors séquence. Sa menace vient d’une ronde qui entre en conflit avec la route d’Alex, puis d’une règle que le joueur peut lui rendre inoffensive.

**Valeurs proposées.** Taille 1,95 m ; ronde 0,85 m/s ; déplacement de correction 2 m/s ; cycle de 42 s comprenant trois postes ; attente de 6 s à chaque poste ; vision 10 m dans 100° ; annonce d’intervention 2 s ; portée 1,6 m ; dommage 20 ; récupération 5 s. Recherche limitée à 9 s. Aucune jauge de vie : trois postes mis dans un ordre cohérent résolvent la scène.

**États et règle.** Inspection, constat, annonce, correction, recherche, reprise de ronde. Les arrêts et le sens de marche sont observables depuis une niche sûre. Une action du joueur peut rediriger l’étape suivante ; elle ne téléporte pas le personnage vers un poste hors champ.

**Contrejeu.** Observer un cycle, lire le schéma simplifié, intervenir sur un circuit lorsque le poste est libre, fermer une porte de service pour gagner du temps. Une erreur rétablit seulement la tâche locale incomplète ; elle ne réinitialise pas toute l’enquête du bunker.

**Son, placement et reprise.** Liste murmurée, outils et relais ; transcription des mots utiles. Une seule séquence majeure en B04. La sauvegarde se fait dans une alcôve et conserve les postes réglés ; la ronde reprend dans une phase d’observation d’au moins 8 s avant tout contact hostile. Recette : ordres alternatifs, pause entre deux postes et déplacement avec un témoin.

## E09 La Chambre qui écoute

**Rôle et apparence.** Menace spatiale sans corps unique. Elle reproduit une pièce connue et modifie une connexion lorsque personne ne l’observe. Les balises, les mesures et les témoins donnent une prise concrète sur l’espace ; le jeu ne dépend pas d’un couloir aléatoire infini.

**Valeurs proposées.** Salle d’épreuve de 12 à 20 m de côté, trois sorties apparentes et une route de secours fixe ; changement après 3 s hors observation ; transition d’au moins 1 s ; maximum trois reconfigurations avant qu’un indice de résolution soit renforcé. Dommages directs 0 dans l’apprentissage, 8 points au plus pour une collision narrative annoncée dans une reprise avancée. Pas de points de vie. Deux repères persistants suffisent à établir la contradiction.

**États et règle.** Forme stable, observation perdue, transition, nouvelle connexion, comparaison, route ancrée. Aucune géométrie solide ne se déplace dans la capsule ou une victime. Le changement se limite aux connexions préparées ; le noyau, le point sûr et les objets déjà acquis restent valides.

**Contrejeu.** Mesurer deux distances, marquer un mur, garder un témoin à une ouverture, poser une balise et revenir par une autre porte. Le joueur peut réussir sans mouvement rapide de caméra. Le mode confort remplace tout effet d’inclinaison par un fondu ou une modification hors champ, sans simplifier la preuve.

**Son, placement et reprise.** Réponse acoustique légèrement retardée, texte descriptif si elle porte un indice. A14 prépare la comparaison, A13 montre une contradiction courte, P666 emploie la forme complète. Sauvegarder la configuration logique, pas seulement la position d’Alex. Une reprise dans une version de salle supprimée doit être migrée vers un appui sûr.

## E10 Le Chœur bas

**Rôle et apparence.** Présence finale constituée de fragments de lieux et d’appels superposés. Les voix ne forment pas une foule visuelle coûteuse à combattre ; elles entretiennent trois liaisons identifiables. Le joueur résout un système qu’il a appris à lire, tout en protégeant Alma et le réseau de retour.

**Valeurs proposées.** Trois objectifs de liaison ; fenêtres d’action de 8 à 12 s après un contre-signal ; interruption annoncée 2,5 s ; dommage éventuel de pression 12, jamais plus d’une fois par fenêtre de 5 s ; zone d’appui sûre entre objectifs ; durée cible de la scène complète 6 à 9 min à tester. Aucun point de vie et aucune phase exigeant une précision de tir. Au plus trois couches vocales intelligibles, une parole opérationnelle prioritaire.

**États et règle.** Réponse globale, liaison ciblée, préparation, interruption, liaison isolée ou détournée, accalmie, prochaine étape. Les choix portent sur énergie, motif et réponse humaine. Le système conserve les résultats des objectifs accomplis et n’annule pas un sauvetage antérieur lorsque le joueur échoue à une autre liaison.

**Contrejeu et fins.** Couper ou détourner les réseaux selon les preuves, obtenir une confirmation d’un témoin, cesser une réponse qui alimente la présence. Les options de résolution sont annoncées par leurs conséquences locales. La fin dépend de plusieurs états persistants ; aucune option de confort ou de difficulté ne donne automatiquement la mauvaise fin.

**Présence en jeu.** En I04, un tronc de 7 m porte des visages aux yeux fermés. Leurs bouches s’ouvrent avant la vague et se taisent liaison par liaison. [Modèle](PERSONNAGES.md).

**Son, placement et reprise.** Les voix reprennent des motifs entendus plus haut, avec mots compréhensibles et silences de décision. Aucun volume extrême n’est nécessaire à l’intensité. Rencontre unique dans I04, au-delà de P666, avec routes et stations préparées. Le checkpoint reprend à une accalmie entre objectifs avec le même état d’Alma, du seuil et des preuves.

## E11 Le Retranché — humain

**Statut : jouable.** Un magasinier garde la réserve du **21**, sur le chemin de la descente. `scripts/retranche.gd` applique les valeurs ci-dessous. Quatre façons de passer : parler (à moins de 6,5 m, lampe baissée, E maintenu 3 s, ou 1,5 s avec le registre du 22), le repousser trois fois pendant son geste annoncé, longer l’allée latérale hors de sa vue, ou descendre par le rappel. Il ne s’approche qu’en deçà de 4,5 m, ou si la lampe l’éblouit 2,5 s. Il n’attaque jamais pendant un travail, un portage ou une escorte. L’issue est sauvegardée et figure au registre du 15. La photo de sa fille, tombée au 22, le fait parler plus vite. Si le joueur s’éloigne après l’avoir alerté, il barricade son allée en 4 s ; trois coups de hache la rouvrent, l’allée latérale reste libre.

**Rencontre du 22, v0.12.** Le dialogue facultatif du prototype au **22**, décrit en tête de ce document et dans le [supplément A22–A20](CONTINUATION_A22_A20_V0.12.md), n’active ni ses dommages, ni sa poursuite, ni sa santé de confrontation.

**Rôle et silhouette.** Un occupant réel s’est approprié une réserve et considère toute approche comme une intrusion. Il barricade, écoute et menace avant d’agir. Sa tenue reste celle d’un salarié ou d’un résident ; ses mouvements ont un poids et une fatigue. Il n’est ni une apparition, ni le représentant de toute personne en détresse.

**Valeurs appliquées.** Santé de confrontation 90 ; marche 0,8 m/s, engagement 2,4 m/s ; vision 9 m dans 100°, écoute locale 7 m ; avertissement initial 2 s, préparation d’un geste 1,4 s ; portée 1,3 m, dommage 10, récupération 3,5 s ; poursuite maximale 7 m hors de sa réserve. Un impact défensif crée 1,8 s de recul ; aucune combinaison n’exige une mise à mort.

**États et contrejeu.** Guet, sommation, approche, geste annoncé, recul, retour à la barricade, contact possible. Alex peut parler depuis une distance sûre, laisser un accès, montrer un objet associé à la personne ou contourner par le service. Une porte opaque bloque réellement la vue. La réussite peut être un passage sécurisé ou une aide acceptée ; désarmer ne vaut pas réception médicale.

**Placement et reprise.** Première rencontre à A21, après observation depuis une séparation. Un seul acteur, aucune victime portée dans le premier apprentissage, issue vers A20 conservée. Son territoire, sa relation et la barricade sont persistants ; la reprise donne au moins 5 s d’observation sans attaque immédiate.

## E12 Le Débusqueur — humain

**Statut : jouable.** Il attend au **18**, à l’angle du passage ouest que le détour emprunte. `scripts/debusqueur.gd` applique les valeurs ci-dessous, avec un geste annoncé de 0,8 s après sa sortie. Trois issues : éclairer son angle avant de passer, trois fois, l’amène à renoncer ; le repousser trois fois ; ou le distancer, car il s’arrête après 4 s de course. Deux recherches manquées suffisent aussi. Il n’attaque pas pendant un travail, un portage ou une conduite. L’issue est sauvegardée et figure au registre du 15.

Au 18, le joueur peut refermer une porte coupe-feu entre eux. Il met 6 s à la forcer.

**Rôle et silhouette.** Ancien intervenant de sécurité exposé aux événements du complexe, il se déplace entre des locaux connus et tente de prendre l’avantage sur une personne isolée. Il utilise les angles et le mobilier. Son comportement inquiétant tient à ses actes et à son objectif ; le récit n’emploie pas un diagnostic médical comme explication automatique de sa violence.

**Valeurs appliquées.** Santé de confrontation 80 ; marche 1,1 m/s, course 3,1 m/s limitée à 4 s ; vision 11 m dans 90°, investigation d’un bruit jusqu’à 10 m ; annonce de sortie du couvert 1,2 s, portée 1,4 m, dommage 14, récupération 4 s. Recherche après perte 8 s ; territoire de 16 m, une seule relance après désengagement.

**États et contrejeu.** Observation depuis une poche autorisée, changement de couvert, sortie annoncée, attaque, recherche, repli. Il ne se téléporte pas derrière la caméra. Une lampe révèle son déplacement mais ne l’évapore pas. Maintenir une distance, fermer une séparation, éclairer un angle avant de passer ou effectuer une poussée défensive ouvre une sortie. Son endurance limitée permet la fuite sans course infinie.

**Placement et reprise.** A18 ou A16, en dehors du premier appui de corde. Maximum un Débusqueur ; seconde menace au contact interdite. Deux routes préparées et une poche de retour non certifiée mais sûre à observer. Reprise à une position de guet connue, avec les portes déjà fermées et le même état de personne secourue.

## E13 Le Fidèle du protocole — humain

**Rôle et silhouette.** Un opérateur du programme, resté convaincu qu’il doit maintenir les essais, cherche à empêcher Alex de couper un poste. Il est humain, conscient d’une partie de ses actes et capable de parler. Son obsession transforme un outil de travail en menace. Sa responsabilité ne doit pas se dissoudre dans l’explication de la dimension infernale.

**Valeurs proposées.** Santé de confrontation 110 ; ronde 0,9 m/s, engagement 2,2 m/s ; vision 10 m dans 110°, réponse à un poste coupé à 14 m avec chemin valide ; sommation 2,5 s ; attaque préparée 1,8 s, portée 1,6 m, dommage 18, récupération 5 s. Deux gestes consécutifs au maximum, puis 4 s de reprise d’appui ; recherche 10 s.

**États et contrejeu.** Ronde, maintien de poste, sommation, interruption violente, perte de contact, négociation conditionnelle. Couper un relais secondaire le détourne vers une tâche observée ; isoler une porte crée un trajet de secours. Des preuves peuvent ouvrir une issue verbale prévue, sans bouton universel qui calme tous les humains. Une défense à l’outil interrompt ; la fermeture du passage résout la rencontre même sans vaincre sa santé.

**Placement et reprise.** Clinique A09 puis une variante en B04. Jamais simultané à la première explication essentielle d’un terminal. La reprise conserve la configuration des circuits et la décision de dialogue. Une personne remise aux secours ne réapparaît pas comme cet adversaire.

## E14 Le Pénitent des chaînes — entité infernale

**Rôle et silhouette.** Créature corporelle de 2,4 m, articulations nouées et pièces métalliques soudées à une matière minérale. Sa forme ne laisse plus croire à un employé aperçu brièvement. Ses chaînes raclent des rainures qui délimitent son territoire ; elles relient la menace à l’architecture d’I02.

**Valeurs proposées.** Résistance de confrontation 160 ; marche 1 m/s, traction de 2,7 m/s sur 3 m après annonce de 2 s ; perception 12 m, retour au territoire après 8 m de poursuite ; portée de balayage 2,1 m, dommage 20, récupération 5,5 s. Une chaîne bloquée dans un point d’ancrage préparé immobilise la créature 6 s ; grâce de 2 s après remise en mouvement.

**États et contrejeu.** Attente au sillon, tension de chaîne, balayage annoncé, chaîne engagée, libération, repli. Observer l’amplitude, utiliser les colonnes préparées, fermer une chicane ou immobiliser une attache donne un passage. Le champ d’attaque est testé contre les obstacles réels ; aucune chaîne visuelle ne frappe à travers un mur. L’éclairage révèle les attaches, sans devenir une solution universelle.

**Placement et reprise.** I02, un premier individu présenté sans autre attaque active ; maximum deux territoires non superposés dans une reprise avancée. Sauvegarder la route ouverte et les attaches utilisées, restaurer l’acteur au repos hors du point sûr. La scène n’exige pas de lui livrer une personne ou de dépenser un objet de secours unique.

## E15 Le Souffleur de scories — entité infernale

**Rôle et silhouette.** Organisme massif fixé à des ouvrages d’extraction, avec une cavité qui s’ouvre avant chaque souffle. Il appartient à l’écologie matérielle de l’Enfer et répond aux collecteurs installés par Pelagos. Il menace une traversée par projection plutôt que par poursuite.

**Valeurs proposées.** Résistance 130 ; déplacement local 0,4 m/s ; détection dans un secteur de 60° à 12 m ; annonce visuelle et sonore 2,6 s ; projection jusqu’à 8 m dans un cône de 30°, dommage 16 ; dépôt au sol visible 4 s, sans dommage différé invisible ; récupération 7 s. Une dérivation du collecteur provoque 10 s d’arrêt. Maximum une projection dangereuse active dans l’espace d’apprentissage.

**États et contrejeu.** Alimentation, cavité ouverte, souffle, refroidissement, nouvelle orientation. Lire les signes, attendre derrière un volume complet, détourner l’alimentation ou emprunter la passerelle haute. Un objet transporté ne masque pas l’intégralité de l’annonce. Les attaques visent une zone annoncée, sans correction parfaite de la trajectoire après le départ.

**Placement et reprise.** I03 uniquement, hors du sas d’arrivée et des stations de lecture. Leur horloge se fige pendant toute pause ou lecture ; les dépôts ne s’éteignent qu’en temps de jeu actif. Reprise avant un cycle, état du collecteur conservé et aucun projectile déjà au contact d’Alex.

## E16 Le Gardien de brèche — entité infernale

**Rôle et silhouette.** Une masse de 3,6 m articulée autour de trois points d’appui protège le nœud de retour d’I04. Son corps est relié aux ouvrages du Chœur bas ; il ne remplace pas les décisions sur les trois liaisons par un combat à tirs obligatoire.

**Valeurs proposées.** Marche 0,7 m/s ; changement de secteur 2 m/s sur 4 s maximum ; portée d’impact 2,4 m, annonce 2,8 s, dommage 26, récupération 8 s. Trois appuis structurels à neutraliser par les fonctions du niveau ; chaque appui retiré ouvre un passage durable. Au moins 12 s d’accalmie sont garanties après un objectif validé. Aucune santé globale affichée ni phase de précision au pixel.

**États et contrejeu.** Garde, liaison sollicitée, déplacement annoncé, impact local, appui découvert, retour. Les actions sur P59 mettent un appui en défaut, puis Alex rejoint un point protégé ou aide une personne à passer. Un coup défensif ne traverse pas une armature ; le jeu le communique avant de demander un consommable. Les mouvements du Gardien laissent au moins une issue préparée.

**Placement et reprise.** Rencontre unique I04. Le checkpoint conserve les appuis neutralisés, les personnes regroupées et la décision concernant chaque liaison. La reprise se place dans une accalmie ; elle ne réactive pas un appui pour prolonger artificiellement la scène. La fuite réussie et la fermeture du passage restent des issues mécaniques complètes.

## Contraintes communes de rencontre

Une rencontre physique ne commence pas pendant un transfert obligatoire de tutoriel, une cinématique d’approche, la consultation d’un refuge ou un effondrement déjà chargé. Le directeur de campagne doit réserver au moins 30 s de respiration après une rencontre longue et un appui sûr avant d’introduire une nouvelle règle. Ce délai est une cible d’équilibrage ; le prototype ne possède pas encore ce directeur général.

Les ennemis corporels ont un volume de navigation, une visibilité et une distance de désengagement cohérents avec leur silhouette. Une erreur technique de pathfinding suspend le danger ou replace l’acteur hors champ dans une poche valide ; elle ne tue pas un survivant coincé. Aucun spawn ne se fait à moins de 6 m du joueur ou à l’intérieur de son champ immédiat, sauf apparition visuelle sans attaque expressément écrite. Les refuges certifiés sont exclus par données et par validation.

Les attaques ne s’empilent pas. Un seul attaquant au contact est autorisé dans les premiers secteurs ; les autres investiguent ou avertissent. Après un coup, la fenêtre de récupération est perceptible. La remise à distance ne s’accompagne pas d’une nouvelle apparition derrière Alex. Les dégâts d’environnement et ceux d’ennemis doivent être testés ensemble, notamment le portage ralenti dans l’eau.

## Profils de difficulté proposés

| Paramètre de campagne | Accompagné | Référence | Pression |
| --- | --- | --- | --- |
| Dommages des attaques | 0,65 fois la fiche | Valeur de fiche | 1,2 fois la fiche |
| Temps d’annonce | 1,4 fois la fiche | Valeur de fiche | 0,9 fois la fiche, minimum 1 s |
| Recherche après perte du joueur | 0,7 fois la durée | Valeur de fiche | 1,2 fois la durée |
| Ressources du chemin critique | Même minimum garanti | Même minimum garanti | Même minimum garanti |
| Vérification des indices | Aide explicite après échec | Aide contextuelle | Mêmes preuves, aide plus tardive |
| Refuge, pause et confirmations | Garanties identiques | Garanties identiques | Garanties identiques |

Ces profils ne sont pas des réglages déjà disponibles. Les changements de difficulté ne modifient ni la chronologie, ni les noms, ni la vérité du registre, ni l’accès aux fins. Les options de mouvements réduits, de sous-titres et de flashes sont séparées de la difficulté.

## Données de production et recette

Une fiche livrée au moteur comprendra l’identifiant d’archétype, la version des valeurs, les états autorisés, les perceptions, les conditions de dégâts, les destinations de repli, les exclusions de spawn et les signaux de chaque transition. Les rencontres scénarisées ajoutent un identifiant d’événement et leurs prérequis. Les statistiques ne doivent pas rester cachées dans plusieurs animations contradictoires.

Pour chaque rencontre, mesurer le temps de première compréhension, les dégâts avant compréhension, les dépenses indispensables, le temps de repli et les échecs de navigation. Enregistrer aussi si le joueur a compris le résultat humain de l’action. Réussir un test de distance ne prouve pas que le signal d’attaque a été vu. La recette comprend son coupé, mouvements réduits, lecture prolongée, pause à chaque transition, reprise avant et après résolution, retour avec charge et absence totale de consommable optionnel.

Références locales : [coordination actuelle et ressources](../prototype/scripts/main.gd), [construction de la figure](../prototype/scripts/world_builder.gd), [mouvement du joueur](../prototype/scripts/player_controller.gd), [règles de la campagne](BIBLE_DU_JEU.md) et [objets de contrejeu](PROPS_INTERACTIONS.md).
