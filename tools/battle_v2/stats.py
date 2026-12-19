import sys,json,collections,itertools
from pathlib import Path
base=Path('artifacts/battleV2')
names=['ZJ','拳','铃','鸣','砚','玄','剑']
def collect(tag,group=None):
 rows=[];stats=[collections.Counter() for _ in names];pairs=collections.defaultdict(list)
 for f in (base/tag).glob('*.jsonl'):
  for l in f.read_text().splitlines():
   if not l.endswith(']'):continue
   n,g,r,m,dist,seed,frames,tick,res,x,y,players=json.loads(l)
   if group!=None and g!=group:continue
   rows.append((frames,tick,res,x,y))
   for j,s in enumerate(players):
    a=s['id'];b=players[1-j]['id']
    pt=.5 if res in ('','DRAW') else float(res==f'P{j+1} WINS')
    pairs[a,b].append(pt)
    c=stats[a];c.update(dict(games=1,points=pt,hp=[x,y][j],frames=frames,guard=s['guard'],perfect=s['perfect'],blocked=s['blocked'],chain=s['best'],dash_j=s['dash_j'],ctrl=s['control']))
    c['maxctrl']=max(c['maxctrl'],s['control'])
    for k in ['damage','uses','connect','whiff']:
     for id,v in s[k].items():
      c[k+id]+=v
      c[k]+=v
      if id in ['1','2','3','6','7','10','11']:c[k+'J']+=v
      if id in ['4','9']:c[k+'L']+=v
 return rows,stats,pairs
def pct(v):return round(sum(v)*100/len(v)) if v else '-'
if __name__=='__main__':
 for tag in sys.argv[1:]:
  rows,stats,pairs=collect(tag)
  print(tag,len(rows),sum(not r[2] for r in rows),'timeout')
  for i,c in enumerate(stats):
   print(names[i],round(c['points']*100/c['games']),*[pct(pairs[i,j]) for j in range(7)],'J% L% L/game hit% yield control',round(100*c['damageJ']/c['damage']),round(100*c['damageL']/c['damage']),round(c['uses4']/c['games'],2),round(c['connect4']*100/max(1,c['uses4'])),round(c['damageL']/max(1,c['uses4']),1),c['maxctrl'])
