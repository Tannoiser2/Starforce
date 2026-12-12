extends SceneTree
## Prova dei gesti con le dita sulla mappa:
## la rotazione segue le dita, due dita inclinano la vista 3D, la mappa non salta quando si staccano le dita.

var errori := 0
var invia: Callable

func controlla(ok: bool, cosa: String) -> void:
	print(("OK    " if ok else "ERRORE ") + cosa)
	if not ok:
		errori += 1

func tocca(i: int, p: Vector2, giu: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = giu
	invia.call(e)

func trascina(i: int, da: Vector2, a: Vector2) -> void:
	# a piccoli passi, come le dita vere
	var passi := 10
	for k in passi:
		var e := InputEventScreenDrag.new()
		e.index = i
		var p0 := da.lerp(a, float(k) / passi)
		var p1 := da.lerp(a, float(k + 1) / passi)
		e.position = p1
		e.relative = p1 - p0
		invia.call(e)

## due dita che girano insieme attorno al loro centro (il punto medio resta fermo: niente spostamento)
func gira_due(c: Vector2, a: Vector2, b: Vector2, gradi: float) -> void:
	var passi := 10
	for k in passi:
		for coppia in [[0, a], [1, b]]:
			var e := InputEventScreenDrag.new()
			e.index = coppia[0]
			var p0 := ruota_intorno(c, coppia[1], gradi * k / passi)
			var p1 := ruota_intorno(c, coppia[1], gradi * (k + 1) / passi)
			e.position = p1
			e.relative = p1 - p0
			invia.call(e)

## due dita che salgono insieme di 100 px
func sali_due(c: Vector2) -> void:
	tocca(0, c + Vector2(-120, 100), true)
	tocca(1, c + Vector2(120, 100), true)
	trascina(0, c + Vector2(-120, 100), c + Vector2(-120, 0))
	trascina(1, c + Vector2(120, 100), c + Vector2(120, 0))
	tocca(0, c + Vector2(-120, 0), false)
	tocca(1, c + Vector2(120, 0), false)

## pizzico: le dita si allontanano
func pizzico(c: Vector2) -> void:
	tocca(0, c + Vector2(-100, 0), true)
	tocca(1, c + Vector2(100, 0), true)
	trascina(0, c + Vector2(-100, 0), c + Vector2(-160, 0))
	tocca(0, c + Vector2(-160, 0), false)
	tocca(1, c + Vector2(100, 0), false)

func ruota_intorno(c: Vector2, p: Vector2, gradi: float) -> Vector2:
	return c + (p - c).rotated(deg_to_rad(gradi))

func fine() -> void:
	print("PROVA TOCCO: ", "tutto a posto" if errori == 0 else "%d errori" % errori)
	quit(1 if errori > 0 else 0)

## godot --headless --path . -s tests/prova_tocco.gd
func _initialize() -> void:
	var seats := []
	for i in SFEngine.D.scenario(3)["lati"].size():
		seats.append({"name": "", "ai": true, "level": 1})
	var eng := SFEngine.new()
	eng.headless = true
	eng.setup({"scenario": 3, "mode": "avanzato", "seed": 99, "max_turns": 25, "seats": seats, "opzioni": {}})
	var bd := Board3D.new()
	root.add_child(bd)
	bd.setup(eng, -2, "reborn")
	await process_frame
	await process_frame
	bd.set_process(false)
	bd.target = bd.target_goal
	bd._update_cam()
	invia = func(e): bd._input(e)
	var c := Vector2(root.get_visible_rect().size) / 2.0
	var terra: Vector3 = bd.target + Vector3(8.0, 0, 4.0)
	var s0 := bd.cam.unproject_position(terra)
	var a := c + Vector2(-150, 0)
	var b := c + Vector2(150, 0)
	tocca(0, a, true)
	tocca(1, b, true)
	gira_due(c, a, b, 20)
	bd._update_cam()
	var s1 := bd.cam.unproject_position(terra)
	var giro := (s0 - c).angle_to(s1 - c)
	controlla(giro > 0.05, "la mappa gira nello stesso verso delle dita (%.1f gradi)" % rad_to_deg(giro))
	tocca(0, ruota_intorno(c, a, 20), false)
	var prima := [bd.target_goal, bd.dist, bd.yaw, bd.pitch]
	b = ruota_intorno(c, b, 20)
	trascina(1, b, b + Vector2(-90, 120))
	controlla(bd.target_goal.distance_to(prima[0]) < 0.0001 and bd.dist == prima[1] and bd.yaw == prima[2] and bd.pitch == prima[3], "staccando un dito la mappa non salta")
	tocca(1, b + Vector2(-90, 120), false)
	var t0 := bd.target_goal
	tocca(0, c, true)
	trascina(0, c, c + Vector2(120, -80))
	tocca(0, c + Vector2(120, -80), false)
	controlla(bd.target_goal.distance_to(t0) > 0.5, "un dito sposta la mappa")
	var d0 := bd.dist
	pizzico(c)
	controlla(bd.dist < d0 * 0.85, "il pizzico ingrandisce (distanza %.1f -> %.1f)" % [d0, bd.dist])
	var pi0 := bd.pitch
	sali_due(c)
	# pitch negativo: piu' vicino a zero = camera piu' bassa e radente
	controlla(absf(bd.pitch - pi0) > 0.1 and absf(bd.pitch) < absf(pi0), "due dita che salgono insieme inclinano la vista (pitch %.2f -> %.2f)" % [pi0, bd.pitch])
	fine()
