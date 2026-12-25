extends "res://tests/test_parcours_galerie.gd"
## What the people being led say, when they say it, and when they keep quiet;
## and the radio panel leaving the lower view to whoever is carried.

func _begin() -> void:
	spoken = 0
	var fixture := Fixture.new()
	var saved: Dictionary = fixture._checkpoint()
	fixture.free()
	_restore(saved)

func _mission() -> void:
	await _next()
	game.radio.reset()
	game.set_process(false)
	game.set_physics_process(false)
	var mina: CharacterBody3D = game.commerce_visuals.people.mina
	var words: Dictionary = game.EscortWords.WORDS.mina
	for id: String in game.EscortWords.WORDS:
		_check(id == "lea" or game.commerce_visuals.people.has(id) or id in ["jeanne", "marc", "ines"], "%s n’existe pas." % id)
	player.global_position = mina.global_position + Vector3(1.5, 0, 0)
	player.lamp_enabled = true
	_listen("", "Une personne qui ne suit pas a parlé.", 3.0)
	game.commerce_visuals.statuses["mina"] = "following"
	_listen("", "Une personne qui suit de près a parlé sans raison.", 3.0)
	player.global_position.x += 6.0
	_listen(words.left, "Laissée derrière, Mina n’appelle pas.", 1.5)
	_listen("", "Mina répète son appel.", 5.0)
	player.global_position = mina.global_position + Vector3(1.5, 0, 0)
	game._nearest_companion_says("fear")
	_listen(words.fear, "La réplique n’effraie personne.", 0.1)
	player.lamp_enabled = false
	_listen(words.dark, "Le noir ne gêne personne.", 5.2)
	player.lamp_enabled = true
	_listen("", "La lampe rallumée, Mina parle encore.", 1.0)
	game.elapsed += 61.0
	game._say("VARGA", "La liaison est occupée.", 20.0)
	player.global_position.x += 6.0
	for i in 20: game._process_companions(0.1)
	_check(game.radio.pending.is_empty() and "occupée" in game.radio.current.message, "Mina a parlé par-dessus la liaison.")
	game.radio.reset()
	player.global_position = mina.global_position + Vector3(1.5, 0, 0)
	var held := false
	for gate: String in game.world.ruins.gates:
		if gate not in game.supplies_used:
			mina.global_position = game.world.ruins.gates[gate].node.global_position + Vector3(0.8, 0, 0)
			player.global_position = mina.global_position + Vector3(1.0, 0, 0)
			_listen(words.gate, "Arrêtée par l’éboulement, Mina ne le dit pas.", 0.3)
			_check("hache" in game.hud.notify_label.text and "Mina Bensaïd" in game.hud.notify_label.text, "L’éboulement n’est pas expliqué : %s" % game.hud.notify_label.text)
			held = true
			break
	_check(held, "Aucun éboulement fermé dans la tour.")
	game._say("VARGA", "Portage.", 5.0)
	game.hud.clear_hands(true)
	var panel: Rect2 = game.hud.radio_panel.get_rect()
	_check(panel.end.y < 450.0 and panel.position.y > game.hud.notify_label.position.y + 40.0, "Le panneau radio couvre encore les mains ou les messages : %s" % panel)
	game.hud.clear_hands(false)
	_check(is_equal_approx(game.hud.radio_panel.position.y, game.hud.RADIO_HEIGHT), "Le panneau radio n’est pas revenu.")

## Runs the rule for a while, then empties the channel. "" expects silence.
func _listen(expected: String, complaint: String, seconds: float) -> void:
	for i in roundi(seconds * 10.0): game._process_companions(0.1)
	var said: String = game.radio.current.get("message", "")
	_check(said == expected, "%s (« %s »)" % [complaint, said])
	if not said.is_empty(): _check(game.Voix.of(said) != null, "Réplique sans voix : " + said)
	game.radio.reset()
