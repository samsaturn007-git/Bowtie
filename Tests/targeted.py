"""Run with the default margins, gap and initial width. Only apply to fixture IDs."""
import json, subprocess
from live import wait_for_frames, fixture, state, query, root

ids = [row[1] for row in fixture()]
screen, columns, _ = state(ids)
area = screen - 20
gap = 10
ids = [t['id'] for c in columns for t in c['windows']]
one, two = ids[-2:]

def groups():
    return [(c['kind'], [t['id'] for t in c['windows']]) for c in state(ids)[1]]

def apply(*ops):
    state(ids)
    for op in ops:
        action, value = next(iter(op.items()))
        if action in ('set_width','set_floating'): targets = [value['window']]
        elif action == 'stack': targets = [value['window'],value['onto']]
        elif action == 'swap': targets = value
        elif action in ('unstack','align_left'): targets = [value]
        else: raise ValueError(action)
        if not set(targets).issubset(ids): raise RuntimeError('Target is outside fixture')
    query('apply', json.dumps(ops))
    wait_for_frames()

errors = []
def check(label, ok, *, geometry=False):
    print(label, 'PASS' if ok else 'FAIL', flush=True)
    if not ok:
        if geometry: errors.append(label)
        else: raise AssertionError(label)

def width(r):
    return {'set_width':{'window':two,'ratio':r}}

def stack(tab):
    return {'stack':{'window':two,'onto':one,'tabs':tab}}

def frame(n):
    return next(row[3:] for row in fixture() if row[1]==n)

def sized(n, r):
    return abs(frame(n)[2]+gap-area*r)<2

singles = [('single',[n]) for n in ids]
height = columns[-1]["windows"][0]["frame"]["height"] - gap
print('Initial frames',fixture(),flush=True)
check('initial sizing',groups()==singles and all(sized(n,.5) for n in ids))
check('initial heights',all(abs(frame(n)[3]-height)<=1 for n in ids),geometry=True)
for r in [1/4,1/3,1/2,2/3,3/4,1.0,1/2]:
    apply(width(r))
    check('width '+str(r),sized(two,r))
apply({'swap':[one,two]})
check('swap',groups()[-1][1]==[one])
apply({'swap':[one,two]})
check('swap back',groups()==singles)
apply(stack(False))
check('stack',groups()[-1]==('stack',[one,two]) and abs(frame(one)[3]+frame(two)[3]+gap-height)<2)
apply(stack(True))
check('tabs',groups()[-1]==('tabs',[one,two]))
apply(stack(False))
check('split',groups()[-1]==('stack',[one,two]))
apply({'unstack':two})
check('unstack',groups()==singles)
apply({'set_floating':{'window':two,'floating':True}})
check('float',two in state(ids)[2])
apply({'set_floating':{'window':two,'floating':False}})
check('retile',groups()==singles)
check('retile frame',sized(two,.5) and abs(frame(two)[3]-height)<=1,geometry=True)

for name,shape in [('2',[1,1]),('3',[1,1,1]),('2+1',[2,1]),('1+2',[1,2]),('4',[2,2]),
                   ('5',[2,1,2]),('6',[2,2,2]),('strip',[1]*6)]:
    doc = dict(active=True, columns=state(ids)[1], floating=[])
    raw = subprocess.check_output([root/'.build/test-transport','--layout',name],input=json.dumps(doc).encode())
    apply(*(op for op in json.loads(raw) if 'focus' not in op))
    current = groups()
    print(name,current,fixture(),flush=True)
    check('layout '+name,[len(g) for _,g in current[-len(shape):]]==shape and
          [n for _,g in current for n in g]==ids)
    ratio = .5 if name=='strip' else 1/len(shape)
    check('frames '+name,all(sized(n,ratio) and abs((frame(n)[3]+gap)*len(g)-height-gap)<=2
          for _,g in current[-len(shape):] for n in g),geometry=True)

if errors: raise AssertionError(', '.join(errors))
