## Plays the same seeded matches as tests/parity_web.js and prints the same lines, so the two can
## be compared line by line. Run it with tests/parity.sh.
## Usage: godot --headless --path . -s tests/parity.gd -- <games.json> <out.txt> [solver iterations]
extends SceneTree

var out := PackedStringArray()


class Asker:
	var hr: Mulberry32
	func ask(_p, q: Dictionary):
		match q.kind:
			"dodge", "negate":
				return hr.randf() < 0.5
			"freehit":
				return Parity.pick(hr, Rules.BASIC)
			"choose":
				return Parity.pick(hr, q.options).id
		return false


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	Rules.solver_iters = int(args[2]) if args.size() > 2 else 3000
	var games: Array = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	for gm in games:
		out.append("G %s %s %s %s" % [gm[0], gm[1], gm[2], int(gm[3])])
		await play(gm[0], gm[1], gm[2], int(gm[3]))
	var f := FileAccess.open(args[1], FileAccess.WRITE)
	f.store_string("\n".join(out) + "\n")
	f.close()
	quit()


static func state(g: Game) -> String:
	var s := func(p: Fighter) -> String:
		return ",".join(PackedStringArray([p.hp, p.armor, p.blk_cd, p.base.R, p.base.P, p.base.S, p.bonus.R, p.bonus.P, p.bonus.S,
			p.burn, p.poison, p.para, p.holy, p.blacken, p.negated, p.soak, p.frost_stacks, p.card_id].map(func(v): return str(v))))
	return "S %s | %s" % [s.call(g.a), s.call(g.b)]


static func num(r) -> String:
	return str(int(r)) if r == floorf(r) else str(r)


func play(id_a: String, id_b: String, mode: String, seed: int) -> void:
	var hr := Mulberry32.new(seed + 777)
	var human := [mode != "ai", mode == "hum"]
	var g := Game.new(id_a, id_b, not human[0], not human[1], [0, 0], seed)
	# Logs from setup (before the signal is connected) are in g.logs.
	for l in g.logs:
		out.append("%s|%s" % [l.kind, l.s])
	g.logged.connect(func(s, k): out.append("%s|%s" % [k, s]))
	var asker := Asker.new()
	asker.hr = hr
	g.asker = asker
	var P := [g.a, g.b]
	var required := func(i: int) -> Array:
		return P[i].choices().filter(func(c): return c.get("required", false)) if human[i] else []
	var optional := func(i: int) -> Array:
		return P[i].choices().filter(func(c): return not c.get("required", false)) if human[i] else []
	var r = null
	while true:
		r = g.begin_turn()
		if r != null:
			break
		g.sync_all()
		for n in 10:
			var i := 0 if not required.call(0).is_empty() else (1 if not required.call(1).is_empty() else -1)
			if i < 0:
				break
			P[i].choose(Parity.pick(hr, required.call(i)).id)
		g.sync_all()
		r = g.result()
		if r != null:
			break
		var free := g.needs_free_hit()
		if not free:
			for i in [0, 1]:
				if free or r != null:
					break
				if not human[i] or hr.randf() >= 0.4:
					continue
				var opts: Array = optional.call(i)
				if opts.is_empty():
					continue
				P[i].choose(Parity.pick(hr, opts).id)
				g.sync_all()
				r = g.result()
				free = g.needs_free_hit()
			if r != null:
				break
		if not free:
			var locked := [null, null]
			var preds := {}
			for i in [0, 1]:
				if not human[i]:
					continue
				locked[i] = Parity.pick(hr, P[i].moves())
				if P[i].needs_prediction():
					preds[P[i]] = Parity.pick(hr, P[1 - i].moves())
			g.after_choices()
			if g.needs_free_hit():
				free = true
			else:
				if not human[0] or not human[1]:
					g.solve()
				for i in [0, 1]:
					if not human[i]:
						locked[i] = g.ai_pick(P[i], "normal")
				r = await g.resolve(locked[0], locked[1], preds)
		if free:
			g.after_choices()
			r = await g.resolve_free_hit()
		out.append(state(g))
		if r != null:
			break
	out.append("R %s" % num(r))
