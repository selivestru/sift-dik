extends RefCounted

static func prepare(game):
	var side=game.attacker()
	var attacks=game.group(side,true)
	attacks.sort_custom(func(a,b): return a.lane<b.lane)
	var pairs=[]
	for u in attacks:
		var blocker=game.unit_at_lane(1-side,u.lane)
		# Погибшие остаются на своих местах до finish_combat.
		if u.life<=0 or (blocker!=null and blocker.life<=0): continue
		pairs.append([u,blocker])
	return pairs

static func hit(hp,striker,victim):
	var target_side=1-striker.side
	if victim==null:
		hp[target_side]=maxi(0,hp[target_side]-striker.power)
	else:
		striker.life=maxi(0,striker.life-victim.power)
		victim.life=maxi(0,victim.life-striker.power)
