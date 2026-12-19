extends RefCounted

static func prepare(game):
	var side=game.attacker()
	var attacks=game.group(side,true)
	if !game.defending:
		var blockers=game.group(1)
		for i in mini(attacks.size(),blockers.size()): blockers[i].lane=i
	attacks.sort_custom(func(a,b): return a.lane<b.lane)
	var targets={}
	for blocker in game.group(1-side,true): targets[blocker.lane]=blocker
	var pairs=[]
	for u in attacks:
		pairs.append([u,targets.get(u.lane)])
	return pairs

static func hit(hp,striker,victim):
	var target_side=1-striker.side
	if victim==null:
		hp[target_side]=maxi(0,hp[target_side]-striker.power)
	else:
		striker.life=maxi(0,striker.life-victim.power)
		victim.life=maxi(0,victim.life-striker.power)
