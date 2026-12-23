extends RefCounted
## Hespérie, the condemned tower: a loop that starts and ends on the broken
## link of the 6. None of it is needed to go on.
const PLACES := {
"H_JONCTION": {
	"title": "La façade couchée", "group": "Hespérie • jonction", "theme": "hesperie", "floor": 6,
	"intro": ["Vous marchez sur une façade. Les cadres de fenêtres sont au sol, un balcon fait un mur, et l’air sent le renfermé de cinq ans.", "La balise verte derrière vous indique Aube. Elle ne s’éteindra pas."],
	"map": [
		"########################",
		"#..x....#....%%%...#...#",
		"S....*..#..*..%%...#.*.#",
		"#.......#...........M..#",
		"#..n.n..#...##.....#...#",
		"#......D1...##..x..#...#",
		"###.#####....#.....#####",
		"  #.#   #.x..#..*..#    ",
		"  #.#####....###.###    ",
		"  #...*..._......#      ",
		"  #......#..x....#####  ",
		"  ####.###..*........N  ",
		"     #.......%%......#  ",
		"     #################  "],
	"goals": [["marque", "Trouver la marque de secours, derrière les gravats."]],
	"onward": "Le salon fermé est au sud-est.",
	"gates": {"1": {"fact": "deblai", "look": "gravats"}},
	"points": {
		"S": {"kind": "exit", "to": "A06", "sign": "AUBE", "title": "Revenir vers Aube"},
		"N": {"kind": "exit", "to": "H_SALON", "sign": "SALON", "title": "Entrer dans le salon"},
		"D": {"kind": "act", "fact": "deblai", "title": "Dégager les gravats à la hache", "time": 3.2, "text": "Trois coups, un cadre de fenêtre cède. Le passage est là."},
		"M": {"kind": "read", "fact": "marque", "proof": true, "title": "Marque de secours vieille de cinq ans", "text": ["« 4 entrés, 3 sortis. Karl reste avec eux. » Le revêtement neuf a été collé par-dessus sans qu’on efface.", "Quelqu’un savait donc qu’il restait des gens."]}
	}
},
"H_SALON": {
	"title": "Le salon fermé depuis cinq ans", "group": "Hespérie • salon", "theme": "hesperie", "lustres": true,
	"intro": ["Des verres rangés, une horloge arrêtée, un carré de plafond resté propre. Des gens traversent la pièce, posément, sans vous voir.", "C’est le début d’une évacuation. Ils la recommencent. Regardez par où ils sortent."],
	"map": [
		"##########################",
		"S....#...................#",
		"#..*.#..t..t...t..t......#",
		"#....#........*......f.f.#",
		"#.......A.............t..#",
		"#....#..t..t...t..t......#",
		"###.##...............B...#",
		"  #.#...*.........*....&&#",
		"  #.#..k.k.k...s.s.....&&#",
		"  #.#......D.........C...#",
		"  #.####.######.#######1##",
		"  #....*.#....#.#....#...#",
		"  ########....#.#....#.*.#",
		"         #.e..._..e..#...#",
		"         #..L.#.#....#...N",
		"         #################"],
	"goals": [["evacuation", "Suivre la scène des yeux, deux fois."], ["compte_rendu", "Lire le compte rendu de l’office."]],
	"onward": "La porte de service qu’ils empruntaient est ouverte.",
	"gates": {"1": {"fact": "evacuation", "look": "porte"}},
	"foes": [{"id": "E01", "path": "ABCD", "person": "jeanne", "cloth": "8a6f5a", "fact": "evacuation", "answer": "Ils poussent toujours le même panneau, au fond à droite. Une porte de service, sous la tapisserie."}],
	"points": {
		"S": {"kind": "exit", "to": "H_JONCTION", "sign": "AUBE", "title": "Revenir à la jonction"},
		"N": {"kind": "exit", "to": "H_CHAMBRES", "sign": "SERVICE", "title": "Passer aux résidences"},
		"A": {"kind": "path"}, "B": {"kind": "path"}, "C": {"kind": "path"}, "D": {"kind": "path"},
		"L": {"kind": "read", "fact": "compte_rendu", "proof": true, "title": "Compte rendu du premier incident", "text": ["Daté d’il y a cinq ans, 02 h 17. « Réponse spontanée au salon, onze témoins. Évacuation en ordre. Consigne : parler d’une fuite de gaz. »", "Il n’y a jamais eu de gaz à cet étage."]}
	}
},
"H_CHAMBRES": {
	"title": "Les résidences murées", "group": "Hespérie • chambres", "theme": "hesperie",
	"intro": ["Des chambres d’employés, murées sans être vidées. Des prénoms sur les portes, des chaussons sous les lits.", "Quelqu’un respire, quelque part. Une vieille image ne sait pas répondre à une question. Posez-la."],
	"map": [
		"############################",
		"#b....#b....#b....#b..Q.#..#",
		"#..*..#..I..#..*..#..*..#..#",
		"#.l...#.l...#.l...#.l.V.#..#",
		"###.#####.#####.#####.###..#",
		"S......*.......*.......*...#",
		"#..........................#",
		"###.####.#####%#####.####..#",
		"#...l.#...l.#...l.#...l.#..#",
		"#..*..#..*..#..*..#..*..#..#",
		"#.b.._..b...#..b..#..b..#..#",
		"#..R..#.....#.....#.....#..#",
		"#########################.N#",
		"                        ####"],
	"goals": [["vrai", "Vérifier qui respire dans la dernière chambre du nord."], ["survivant", "Conduire cette personne au relais de la première chambre sud."]],
	"onward": "La cage d’escalier est au bout du couloir est.",
	"points": {
		"S": {"kind": "exit", "to": "H_SALON", "sign": "SALON", "title": "Revenir au salon"},
		"N": {"kind": "exit", "to": "H_ESCALIER", "sign": "CAGE", "title": "Passer dans la cage inclinée"},
		"I": {"kind": "read", "fact": "noms", "proof": true, "title": "Effets personnels étiquetés", "text": ["Six valises étiquetées par la direction : « départ volontaire ». Dans chacune, les papiers, l’argent et les clés de leur propriétaire.", "On ne part pas volontairement sans ses clés."]},
		"V": {"kind": "escort", "who": "Élise Moreau", "look": "ana", "cloth": "7d4f56", "to": "R", "fact": "survivant", "after": "vrai", "text": ["« Vous m’avez demandé mon nom. Les autres, là, ils ne demandent jamais rien. Je viens. »"], "thanks": "« J’étais entrée pour me protéger de la vague. J’ai mis deux heures à comprendre que mes voisins n’étaient pas là. »"},
		"R": {"kind": "talk", "who": "le relais d’Aube", "prop": "wall_intercom", "high": 1.0, "fact": "relais", "text": ["« Ici le 10. Votre balise est visible, la travée est calée. On vient la chercher. »"]},
		"Q": {"kind": "choice", "title": "Une femme assise de dos", "look": "ana", "cloth": "7d4f56", "still": true, "unless": "vrai", "text": ["Elle est au bord du lit, tournée vers le mur. Vous en avez vu d’autres, ce soir, qui ne se retournaient pas."], "options": [
			{"label": "« Je m’appelle Alex. Et vous ? »", "fact": "vrai", "text": "ÉLISE MOREAU\n« Élise. Élise Moreau, du 22. Dites-moi que vous êtes entré par la porte. »"},
			{"label": "Lui demander ce qu’il y a dans votre main", "text": "Elle se retourne et regarde. « Une lampe. Et vous tremblez. » Une image ne remarque pas cela. Demandez-lui son nom."}]}
	}
},
"H_ESCALIER": {
	"title": "La cage inclinée", "group": "Hespérie • escalier", "theme": "liaison",
	"intro": ["La cage a glissé d’un demi-étage sur elle-même. Les paliers ne se répondent plus ; de l’un à l’autre, il y a la corde.", "Des traits au mur mesurent la dérive, année après année. Le dernier trait est d’hier."],
	"maps": [
		[0.0, [
		"####################",
		"S.....#%%%.........#",
		"#..*..#.....*......#",
		"#..............R...#",
		"#..n..#.....,,,,,..#",
		"#.....#.....,,|,,..#",
		"#######.....,,,,,..#",
		"      #............#",
		"      ##############"]],
		[-6.0, [
		"                    ",
		"      ############  ",
		"      #..,,,,....#  ",
		"      #..,|,,.*..#  ",
		"      #..,,,,....#  ",
		"      #.....===F.#  ",
		"      #.T...===..#  ",
		"      #..*..===..#  ",
		"      ############  "]],
		[-12.0, [
		"   #############    ",
		"   #.....x.....#    ",
		"   #..*........#    ",
		"   #......B..*.#    ",
		"   #...........#    ",
		"   #.M.........N    ",
		"   #######.x...#    ",
		"         ##.%%%#    ",
		"          ######    "]]],
	"goals": [["palier", "Descendre sur le palier bas en deux longueurs."]],
	"onward": "La sortie est visible à l’est.",
	"hazards": [{"cells": "=", "look": "secousse", "calm": 9.0, "announce": 3.0, "live": 2.0, "damage": 8.0, "text": "Le palier grince. Quittez la grille.", "hit": "Le palier glisse d’une main. Vous tombez à genoux."}],
	"points": {
		"S": {"kind": "exit", "to": "H_CHAMBRES", "sign": "CHAMBRES", "title": "Revenir aux résidences"},
		"N": {"kind": "exit", "to": "H_OBSERVATION", "sign": "SERVICE", "title": "Passer derrière le miroir"},
		"R": {"kind": "rope", "to": "F", "fact": "voie_1"},
		"F": {"kind": "rope", "to": "R", "fact": "voie_1"},
		"T": {"kind": "rope", "to": "B", "fact": "voie_2", "block": {"at": 0.5, "title": "Couper la rampe tordue", "time": 2.4, "text": "La rampe tombe en sonnant, longtemps."}},
		"B": {"kind": "rope", "to": "T", "fact": "voie_2"},
		"M": {"kind": "read", "fact": "palier", "proof": true, "title": "Traits de dérive", "text": ["Un trait par mois, signé de trois mains différentes, sur quatre ans. Quelqu’un mesurait la tour après sa fermeture officielle.", "Sous le dernier : « Ne plus transmettre. E. S. »"]}
	}
},
"H_OBSERVATION": {
	"title": "La pièce derrière le miroir", "group": "Hespérie • observation", "theme": "labo",
	"intro": ["De ce côté du miroir : des fauteuils, des écrans, un cendrier. On regardait des gens dormir.", "Un des écrans montre cette pièce. Pas maintenant : dans quelques secondes. Coupez l’émission sans traîner devant."],
	"map": [
		"########################",
		"S....#..h.h.h.h.h.#....#",
		"#..*.#............#..e.#",
		"#....#.....*......#..e.#",
		"#..................*.P.#",
		"#....#..f.f..f.f..#....#",
		"###.###WWWWWWWWWW###.###",
		"  #.#..b.....b..b.#..#  ",
		"  #.#.............#..#  ",
		"  #.#..*..zzzzz.*....#  ",
		"  #.......zzzzz...#..#  ",
		"  #.#..b..zzzzz.b.#..#  ",
		"  #.#######.#######C.#  ",
		"  #......*......*....N  ",
		"  ####################  "],
	"goals": [["archive", "Prendre la bande maîtresse, au local est."], [["coupe", "conserve"], "Décider du sort de l’émission."]],
	"onward": "Le relais des absents est à deux pas.",
	"hazards": [{"cells": "z", "look": "pression", "calm": 7.0, "announce": 3.0, "live": 2.5, "damage": 8.0, "stop": "coupe", "text": "Les écrans sautent ensemble. Sortez du champ du miroir.", "hit": "Vous vous voyez entrer. Votre tête sonne."}],
	"points": {
		"S": {"kind": "exit", "to": "H_ESCALIER", "sign": "CAGE", "title": "Revenir à la cage"},
		"N": {"kind": "exit", "to": "H_RETOUR", "sign": "RELAIS", "title": "Rejoindre le relais"},
		"P": {"kind": "read", "fact": "archive", "proof": true, "prop": "voice_recorder", "high": 0.9, "title": "Bande maîtresse des observations", "text": ["Onze nuits. À la huitième, un dormeur se redresse, marche jusqu’au miroir et compte les observateurs à voix haute. Il ne se trompe pas.", "La décision notée ensuite : « poursuivre ». Puis : « transférer à Aube »."]},
		"C": {"kind": "choice", "title": "Émetteur du salon miroir", "text": ["L’émetteur tourne depuis cinq ans. Le couper éteint aussi les images. Vous gardez la bande dans les deux cas."], "options": [
			{"label": "Couper l’émission", "fact": "coupe", "text": "Les écrans meurent un à un. Le dernier montre une pièce vide."},
			{"label": "La laisser à l’enquête", "fact": "conserve", "text": "Vous plombez l’armoire et notez l’heure. D’autres verront ce que vous avez vu."}]}
	}
},
"H_RETOUR": {
	"title": "Le relais des absents", "group": "Hespérie • retour", "theme": "technique",
	"intro": ["Un local technique, une radio de secours, une passerelle de service qui ramène droit sur Aube.", "Malik est passé. Son écriture penche quand il est fatigué."],
	"map": [
		"##################",
		"S....#..r.r...h..#",
		"#..*.#...........#",
		"#........*...R...#",
		"#....#...........#",
		"###.##..t.s.t.s..#",
		"  #......*......M#",
		"  #.c.c..........N",
		"  ################"],
	"goals": [["contact", "Rétablir le contact avec Aube."]],
	"onward": "La passerelle de service ramène à la liaison.",
	"points": {
		"S": {"kind": "exit", "to": "H_OBSERVATION", "sign": "MIROIR", "title": "Revenir à l’observation"},
		"N": {"kind": "exit", "to": "A06", "sign": "AUBE / 06", "title": "Rentrer dans Aube", "one_way": true},
		"R": {"kind": "act", "fact": "contact", "title": "Rétablir la liaison", "time": 2.2, "prop": "relay_console", "text": "INÈS, À LA RADIO\n« Je vous croyais perdu depuis l’escalier. Votre balise n’a jamais cessé d’émettre. Je note tout. »"},
		"M": {"kind": "read", "fact": "malik", "title": "Mot de Malik", "text": ["« Alex. Deux dehors, un têtu qui voulait ses chaussures. Je suis passé par H, le dormeur de l’écran m’a dit bonjour par mon prénom. »", "« Je témoignerai. M. »"]}
	}
}
}
