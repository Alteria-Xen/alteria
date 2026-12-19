## Zero-sum game solver used by the AI (regret matching+, averaged strategies).
## Given the payoff matrix M (rows: player A's moves, columns: player B's), returns
## [mix for A, mix for B]: how often each side should pick each move.
class_name Solver


static func _norm(r: Array) -> Array:
	var s := 0.0
	for v in r:
		s += v
	var out := []
	if s > 0:
		for v in r:
			out.append(v / s)
	else:
		for v in r:
			out.append(1.0 / r.size())
	return out


static func solve(M: Array) -> Array:
	var n := M.size()
	var m: int = M[0].size()
	if n == 1 or m == 1:
		var x := []; x.resize(n); x.fill(0)
		var y := []; y.resize(m); y.fill(0)
		if n == 1:
			x[0] = 1
			var j := 0
			for k in range(1, m):
				if M[0][k] < M[0][j]:
					j = k
			y[j] = 1
		else:
			y[0] = 1
			var i := 0
			for k in range(1, n):
				if M[k][0] > M[i][0]:
					i = k
			x[i] = 1
		return [x, y]
	var rx := []; rx.resize(n); rx.fill(0.0)
	var ry := []; ry.resize(m); ry.fill(0.0)
	var sx := []; sx.resize(n); sx.fill(0.0)
	var sy := []; sy.resize(m); sy.fill(0.0)
	var ux := []; ux.resize(n)
	var uy := []; uy.resize(m)
	for t in range(1, Rules.solver_iters + 1):
		var x := _norm(rx)
		var y := _norm(ry)
		for i in n:
			var row: Array = M[i]
			var a := 0.0
			for j in m:
				a += row[j] * y[j]
			ux[i] = a
		for j in m:
			var s := 0.0
			for i in n:
				s += M[i][j] * x[i]
			uy[j] = -s
		var vx := 0.0
		for i in n:
			vx += ux[i] * x[i]
		var vy := 0.0
		for j in m:
			vy += uy[j] * y[j]
		for i in n:
			rx[i] = maxf(0.0, rx[i] + ux[i] - vx)
		for j in m:
			ry[j] = maxf(0.0, ry[j] + uy[j] - vy)
		for i in n:
			sx[i] += t * x[i]
		for j in m:
			sy[j] += t * y[j]
	return [_clean(sx), _clean(sy)]


static func _clean(v: Array) -> Array:
	var q := []
	for z in _norm(v):
		q.append(0.0 if z < 0.02 else z)
	return _norm(q)
