# Rendu

![Avant à gauche, après à droite](Nacre/rendu/avant_apres.webp)

Le jeu a deux moteurs : Forward+ sur PC, Compatibilité sur le Web. Le second ne sait pas tout faire ; ce qui manque y est remplacé quand c’est possible.

| Effet | PC (Forward+) | Web (Compatibilité) |
| --- | --- | --- |
| Normales, occlusion, rugosité des 12 surfaces | Oui, 24 cartes tirées des couleurs | Oui, les mêmes |
| Albédo (couleur propre des surfaces) | 12 surfaces, plus les photos de peau, cheveux et tissus | Oui |
| Instanciation par la carte graphique | Façades, sièges, végétation, gravats, îles : un appel par modèle et par matière | Oui |
| Ombres portées par cartes d’ombre | Quatre distances emboîtées | Deux distances |
| Diffusion atmosphérique | Ciel du beau temps calculé : Rayleigh, Mie, lumière rediffusée. Le soleil éclaire aussi la brume | Oui |
| Rayons du soleil | Marche dans l’image vers le soleil, 28 pas | 14 pas |
| Embruns | 700 particules au rivage, 1 100 sur la crête du tsunami | 320 et 480 |
| Bruit procédural | Peau, cheveux, plis des vêtements, finitions, gravats | Oui |
| Rendu filmique des tons : courbe ACES, et bloom des sources | Oui | Oui |
| Occlusion d’écran | Oui | Oui (nouveau) |
| Ombres directionnelles douces | Bord élargi avec la distance | Filtre plus large, bord constant |
| Diffusion sous la peau | Réelle, en espace écran | Approchée : la lumière déborde en rouge à la limite de l’ombre |
| Réflexion planaire | Bassins, 512 pixels de large | Bassins, 256 pixels de large |
| Caustiques | Fond, parois et plafond des bassins, sable de la plage | Oui |
| Brouillard volumétrique | Air, et fumée des étages enfumés | Non pris en charge : faisceaux de poussière sous les lampes et voiles de fumée |
| Fresnel | Mer, bassins, finitions, bord des tissus et de la peau | Oui |
| Réflexions d’écran, SDFGI, SSIL | Oui, déjà en place | Non pris en charge |

Le miroir d’un bassin n’est calculé que si le joueur est au bord (12 m sur PC, 7 m sur le Web) et que l’eau est à l’écran. Sa caméra regarde vers le haut depuis l’eau : `scripts/pool.gd`. La profondeur est tracée dans `shaders/pool_water.gdshader` ; le sol et les collisions n’ont pas changé.

La finition commune est `finish()` dans `scripts/cinematic_lighting.gd` ; la tour, le 16, le 15 et la descente l’appellent. L’intro et le menu, en plein jour sur la mer, ont leur propre exposition.

## Limites

- Sur PC avec l’anticrénelage MSAA, réglage par défaut, le moteur logiciel de contrôle rend vide la profondeur de l’image. Les rayons du soleil restent alors derrière la géométrie : ils éclairent le ciel sans passer devant la tour. Sans MSAA et sur le Web, ils passent devant. À revoir sur une vraie carte graphique.
- Images contrôlées avec un moteur logiciel, sans carte graphique. Le coût mesuré sur les gravats ne bouge pas au-delà de l’écart entre deux mesures, mais cela ne dit rien d’une vraie carte graphique.
- Les cartes de relief sont déduites des couleurs : une tache sombre peut se lire comme un creux.

## Air, rayons et embruns

- `shaders/nacre_sunlit_sky.gdshader` additionne la lumière diffusée le long du regard, dix points par pixel. Il ne sert qu’au beau temps : sous le typhon, la couche de nuages cache ce ciel.
- `scripts/sun_shafts.gd` suit la caméra et s’éteint dos au soleil. Il sert à l’île, à l’étage 16 et aux lieux à ciel ouvert. Le menu, les bassins et les miroirs ne le voient pas.
- `scripts/sea_spray.gd` cherche les points où la mer touche une pente raide ou un pied de tour. Les embruns se taisent par beau temps et avec les mouvements réduits.
