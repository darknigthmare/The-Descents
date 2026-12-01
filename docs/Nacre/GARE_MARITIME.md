# Gare maritime de Nacre

Depuis le toit d’Aube, passez à l’ouest du poste de commandement, puis au sud des caisses de secours. Longez le toit jusqu’au panneau **Veille côtière · Gare maritime**. La rampe à mains courantes jaunes débouche sur un belvédère en surplomb de la corniche.

![Identification de la gare maritime aux jumelles, 182 degrés sud, 176 mètres](gare-maritime-jumelles.webp)

Au bout de la rambarde, orientez les jumelles vers la balise ambrée. À cette position, la lunette mesure **176 m au relèvement 182°**. La capitainerie et les pontons de la marina se trouvent plus à l’ouest et possèdent leur propre repère.

![Quai couvert, passerelle d’embarquement et catamaran échoué devant les tours](gare-et-catamaran.webp)

Les deux captures proviennent du décor Godot en rendu WebGL 2, durant l’accalmie. La première reprend la position de l’œil du sauveteur sur le belvédère. La seconde utilise une caméra placée dans la baie pour montrer le quai de côté.

## Essais de l’édition 4

La campagne a réussi **10 545 contrôles dans 61 suites** sous Godot 4.7.2. Le scénario du belvédère comprend 14 contrôles. Il part du point de dépose d’Alpha, contourne le poste de commandement avec le contrôleur de marche, franchit la rampe, vérifie l’appui et l’arrêt contre la rambarde, identifie la balise puis redescend sur le toit. [Résultats par suite](essais-gare-maritime.json) · [Scénario du belvédère](../../prototype/tests/test_ferry_lookout.gd)

La construction de livraison a vérifié **407 contrôles sur le paquet Web et 407 sur le paquet Windows**. Godot sous Linux a chargé les ressources intégrées à chacun des deux formats. L’exécution native de l’EXE sur un PC Windows reste à vérifier. Les trois fichiers ZIP publiés ont été retéléchargés et comparés à leurs empreintes. [Exécution de livraison](https://github.com/darknigthmare/The-Descents/actions/runs/46648318465) · [Archives et SHA-256](https://github.com/darknigthmare/The-Descents/releases/tag/nacre-4)

## Partie sur le site public

Chromium a ouvert l’adresse GitHub Pages du jeu à 720 × 450, en WebGL 2 avec rendu logiciel. Le contrôle a comparé les neuf fichiers Web et la page d’entrée aux octets du ZIP publié. Il a ensuite reconnu le menu, le briefing « Nouvelle intervention », le poste de commandement sur le toit, les jumelles après la touche **B** et le retour au toit après **Échap**. Cinq captures et le relevé de navigation sont joints à l’exécution. Les essais locaux en rendu logiciel ont aussi rencontré des interruptions de Chromium lorsque la mémoire du poste était sous pression. La fréquence d’image sur un PC équipé d’un GPU reste à mesurer. [Essai du site public et captures](https://github.com/darknigthmare/The-Descents/actions/runs/46649644350)
