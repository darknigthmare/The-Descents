# Personnages

Depuis le 26 décembre 2026, chaque humain du jeu est un corps sculpté dans Blender, avec peau, cheveux et vêtements photographiés, posé sur un squelette. Les anciennes silhouettes géométriques ont été retirées.

## Qui

`tools/people_catalogue.py` décrit les 26 modèles : âge, origine, taille, corpulence, peau, yeux, coiffure, tenue.

- 18 personnes nommées, de Varga à Salomé. Chacune garde son visage partout où elle apparaît, y compris quand Alex la porte.
- 4 secouristes : combinaison, casque à lampe et protège-oreilles, harnais, longe, radio, sac, genouillères et bandes réfléchissantes. Ces équipements sont modelés sur la combinaison elle-même.
- 4 anonymes, tirés selon la position pour les personnes sans nom. Les deux présences des suites et du spa utilisent aussi ces corps.

Ana, Samuel et Nora ont en plus des sangles de sauvetage, visibles seulement quand elles servent.

## Comment ils bougent

`scripts/person.gd` garde les pivots que les scènes tournent déjà : `Body`, `Body/Head`, `LeftArm`, `RightArm`, `LeftLeg`, `RightLeg`. Les os suivent, et ajoutent ce que les pivots ne disent pas :

- le genou plie quand la jambe part en arrière, et selon `knees` pour une personne assise ;
- le coude cède quand le bras monte, l’épaule se lève avec lui ;
- le buste s’incline sur trois vertèbres, la tête tourne avec le cou ;
- la poitrine respire, les paupières se ferment (`figure_gaze.gd`) ;
- le poids passe d’un pied à l’autre, chacun à son rythme ;
- pendant une réplique dite en face d’Alex, les lèvres suivent la voix, la tête appuie et la main droite accompagne si elle est libre.

Au-delà de 24 m, le squelette n’est recalculé que si une articulation bouge.

## Parler

`tools/build_mouths.py` mesure chaque enregistrement douze fois par seconde : le volume ouvre la bouche, un timbre sourd l’arrondit. Le résultat est `scripts/bouches.gd`, relu par `scripts/voix.gd`. Rien n’est analysé pendant le jeu, donc le Web se comporte comme le PC. 117 répliques ont un visage possible ; la radio et Alex n’en ont pas. Une personne nommée ne parle que par sa propre bouche ; les autres répliques vont à la personne visible la plus proche, à moins de 9 m.

Relancer cet outil après `tools/build_voices.py`.

## Expressions

Trois expressions s’ajoutent à la parole : `Peur`, `Douleur` et `Soulagement`. Une scène les demande par `feel("Peur")`, ou un point du catalogue par `"mood"`. Le visage change en une demi-seconde et s’adoucit pendant une réplique.

| Situation | Expression |
| --- | --- |
| Rescapé blessé, personne portée | Douleur |
| Personne qui attend, puis suit | Peur, plus légère en chemin |
| Menace en chasse à moins de 14 m | Peur |
| Relais ou refuge atteint | Soulagement |

## Créatures sur un corps humain

Le Noyé sec, le Porteur, le Veilleur et le Pénitent sont fabriqués par le même outil, avec `CREATURES` dans `tools/people_catalogue.py` : corps déformé, vêtements usés, croûte de sel, de rouille ou de braise, et leur charge, caméra ou chaînes. Le Creuseur, le Souffleur et le Gardien n’ont pas de corps humain : `tools/build_creatures.py` les sculpte.

## Attaques

`BLOWS`, dans `content/descente/menace.gd`, donne à chaque menace trois poses : ramassée, portée, épuisée. L’annonce tient la première en tremblant ; le bras part 0,16 s avant la fin, donc le coup touche au moment prévu par la [fiche](ENNEMIS_STATISTIQUES.md). La récupération garde la troisième, essoufflée, puis rend la marche. Délais, portées et parades n’ont pas changé. `tests/test_descente_gestes.gd` le vérifie pour les dix menaces qui frappent.

| Menace | Coup |
| --- | --- |
| Noyé sec | Deux mains levées qui retombent, le corps suit |
| Porteur | Se ramasse derrière sa charge, puis coup d’épaule |
| Veilleur | Bras en retrait, objectif immobile, frappe droite |
| Creuseur | S’aplatit, bondit des quatre pattes |
| Personne déliée | Mains qui protègent, puis repoussent |
| Contremaître | Clé à tube par-dessus l’épaule, abattue en travers |
| Fidèle du protocole | Avant-bras armé, poussée unique |
| Pénitent | Chaînes ramenées en arrière, puis fouettées |
| Souffleur | Se gonfle et recule, se vide vers l’avant |
| Gardien | Lève un appui et ses deux marteaux, tout retombe |

## Le Répondant et le Chœur

Le Répondant porte le corps de la personne qu’il imite, vu comme un enregistrement : bandes manquantes, tranches décalées quand il appelle, vide à l’intérieur, ni yeux ni traits. Pendant l’appel, sa tête tourne plus loin qu’un cou ne le permet. Shader `answerer.gdshader`.

Le Chœur est un tronc sculpté d’où sortent les visages de dix personnes du jeu, yeux fermés. Trois groupes chantent en décalé ; la vague leur ouvre la bouche, et couper les liaisons les fait taire. Refaire le Chœur (`build_creatures.py choir`) après les personnes : il reprend leurs modèles.

## Matières

| Shader | Rôle |
| --- | --- |
| `person_skin.gdshader` | Photo de peau, pores tirés de la photo, diffusion sous la peau dans les deux moteurs |
| `person_cloth.gdshader` | Photo du vêtement : plis, coutures et usure. Le rouge de sommet désigne la pièce qui prend la couleur donnée par la scène |
| `person_hair.gdshader` | Mèches découpées par leur transparence, teintes par personne |
| `person_kit.gdshader` | Casque, sangles, bottes et sac en une seule surface : couleur au sommet, métal et rugosité dans les coordonnées d’image |

Les formes du visage (paroles, paupières, expressions) sont limitées à la tête : le reste du corps est un maillage à part, avec les mêmes normales au raccord. Une créature emploie la photo de peau d’une personne.

Les images sont partagées entre les modèles et importées en Basis Universal, pour diviser par quatre leur place en mémoire vidéo.

## Refaire ou ajouter une personne

1. `pip install bpy numpy pillow scipy` dans un environnement Python à part.
2. Installer l’extension [MPFB](https://extensions.blender.org/add-ons/mpfb/) dans un dossier utilisateur Blender.
3. Télécharger les [paquets d’éléments MakeHuman](https://static.makehumancommunity.org/assets/assetpacks.html) en version CC0 et les décompresser dans un même dossier.
4. Modifier le catalogue, puis lancer `python tools/build_people.py <dossier utilisateur> <dossier des éléments> [identifiant…]`.
5. Rouvrir le projet Godot pour l’import, puis lancer `tests/test_figure_heads.gd`.

Le script fabrique l’ensemble en une minute environ. Il écrit les modèles et les images dans `prototype/assets/models/personnes`, et `scripts/people_tones.gd` quand tout le catalogue est refait.

## Licences

Le corps de base, les peaux, les cheveux et les vêtements employés viennent de MakeHuman et de sa communauté, sous CC0. L’en-tête de chaque élément retenu a été contrôlé ; ceux sous une autre licence ont été écartés. MPFB est un outil sous GPL : il n’est ni inclus dans le dépôt ni dans le jeu, et sa licence ne couvre pas ce qu’il produit.

## Limites

- Les lèvres suivent le volume et le timbre, pas chaque consonne.
- Pas de simulation de tissu ni de cheveux.
- Les gestes d’attaque sont trois poses reliées à la main, sans capture de mouvement ; les pieds glissent un peu pendant l’élan.
- Les décors vivants gardent leurs modèles précédents.
