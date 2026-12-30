extends RefCounted

# Два союзника меняются местами: первый выступает вперёд и проходит перед вторым, тот отступает.
# Модель уже поменяла позиции, здесь карты только доезжают до новых мест, в бою или на скамейке.
# Если к бойцам летят Щиты, обмен сначала ждёт их.
const DELAY=.55
const DURATION=.46
const STEP=30.0
const BACK=10.0
const LIFT=.07
var field
var steps=[]

func add(source,ally):
	steps=steps.filter(func(s): return ![source,ally].any(func(u): return is_same(s.source,u) or is_same(s.ally,u)))
	steps.append({"source":source,"ally":ally,"age":-DELAY if field.flights.active else 0.0,
		"from":[source.pos,ally.pos],"wide":[source.wide,ally.wide]})

# Боец в одиночку переходит на другую сторону поля поверх остальных карт.
func cross(unit):
	steps=steps.filter(func(s): return !is_same(s.source,unit))
	steps.append({"source":unit,"ally":null,"age":0.0,"from":[unit.pos],"wide":[unit.wide]})

func clear():
	steps.clear()

func advance(delta):
	if !steps: return
	for step in steps: step.age+=delta
	steps=steps.filter(func(s): return s.age<DURATION)
	field.dirty=true

func blocking():
	return !steps.is_empty()

func find(unit):
	for step in steps:
		if is_same(step.source,unit) or is_same(step.ally,unit): return step
	return null

func progress(step):
	return clampf(step.age/DURATION,0,1)

# Ставит карту на её место в пути. false, если она не участвует в обмене.
func move(unit):
	var step=find(unit)
	if step==null: return false
	var i=0 if is_same(step.source,unit) else 1
	var t=smoothstep(.12,.88,progress(step))
	unit.pos=step.from[i].lerp(field.destination(unit),t)
	unit.wide=lerpf(step.wide[i],1.0 if unit.lane>=0 else 0.0,t)
	return true

func rise(unit):
	var step=find(unit)
	return 0.0 if step==null else sin(PI*progress(step))

func offset(unit):
	var step=find(unit)
	if step==null or step.ally==null: return Vector2.ZERO
	# Карты расходятся поперёк пути. В ряду первый выходит в сторону соперника.
	var forward=(step.from[1]-step.from[0]).normalized().orthogonal()
	if forward.y*(1.0 if unit.side else -1.0)<0: forward=-forward
	return forward*rise(unit)*(STEP if is_same(step.source,unit) else -BACK)

func scale_of(unit):
	var step=find(unit)
	if step==null: return 1.0
	return 1.0+rise(unit)*(LIFT if is_same(step.source,unit) else -LIFT*.6)

func leading(unit):
	return steps.any(func(s): return is_same(s.source,unit))
