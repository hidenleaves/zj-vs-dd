from PIL import Image,ImageChops
from pathlib import Path
import sys,shutil
b=Path("artifacts/battleV2")
out=Path(sys.argv[1])
d=out/'frames'
d.mkdir(exist_ok=True,parents=True)
ids='zj boxer xuanling naruto yanqiu xuanyi qingya'.split()
labels='ZJ 拳术师 玄铃 鸣人 砚秋 玄一 青崖剑使'.split()
html="""<!doctype html><meta charset=utf-8><title>对战实录 · 战斗系统 V2</title><style>body{margin:auto;max-width:1320px;padding:24px;color:#edebdf;background:#111728;font:16px/1.6 system-ui}h2,a{color:#8df2dd}h2{border-top:1px solid #49566b;padding-top:24px}figure{display:inline-block;width:32%;margin:0}img{width:100%;image-rendering:pixelated}nav{position:sticky;top:0;background:#111728;padding:12px}</style><h1>对战实录 · 战斗系统 V2</h1><p>训练场固定输入，依次为旧版、V2、V2 关闭攻击特效。点图查看静帧。按技能帧采样，大招每四帧一张，其他每两帧一张。为观察动作以约半速播放，三个循环各自计时。</p><nav>"""
html+='　'.join(f'<a href="#{i}">{n}</a>' for i,n in zip(ids,labels))+'</nav>'
sheet=Image.new("RGB",(7*208,5*116),"#121628")
for col,(i,n) in enumerate(zip(ids,labels)):
 html+=f'<h2 id="{i}">{n}</h2>'
 for row,(m,name) in enumerate([(1,'地面普攻连段'),(6,'空中普攻'),(8,'远攻'),(4,'L 技能'),(5,'大招')]):
  key=f'{i}_{m}'
  if not list((b/'after').glob(key+'_*.png')):continue
  html+=f'<h3>{name}</h3>'
  for tag,title in [('old','原版'),('after','V2'),('clean','关闭特效')]:
   paths=sorted((b/tag).glob(key+'_*.png'))
   count=next(int(l.split()[1]) for l in (b/(tag+'.log')).read_text().splitlines() if l.startswith(key+' '))
   paths=paths[:count]
   assert len(paths)==count
   frames=[Image.open(p).convert("RGB") for p in paths]
   idx={1:5,6:2,8:9,4:7,5:int(len(paths)*.65)}[m]
   if m==4:idx=[5,4,13,4,4,9,5][col]
   if m==8 and col==4:idx=15
   short=f'{tag}_{key}'
   shutil.copyfile(paths[idx],d/(short+'.png'))
   if tag=='after':sheet.paste(frames[idx].crop((147,120,459,294)).resize((208,116)),(col*208,row*116))
   frames[0].save(d/(short+'.gif'),save_all=True,append_images=frames[1:],duration=130 if m==5 else 70,loop=0,optimize=False)
   html+=f'<figure>{title} · {len(paths)} 张<a href="frames/{short}.png"><img loading="lazy" src="frames/{short}.gif"></a></figure>'
(out/'gallery.html').write_text(html,encoding='utf8')
sheet.save(out/'overview.png')
print(len(list(d.glob('*.gif'))))
