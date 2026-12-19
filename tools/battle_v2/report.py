from stats import *
import csv,shutil,html,zipfile,statistics
o=Path(sys.argv[1])
o.mkdir(exist_ok=True,parents=True)
ids='zj boxer xuanling naruto yanqiu xuanyi qingya'.split()
names='ZJ 拳术师 玄铃 鸣人 砚秋 玄一 青崖剑使'.split()
def ratio(x,y):return round(x*100/y,2) if y else '—'
def avg(x,y):return round(x/y,2) if y else '—'
def write(k,rows):
 with (o/(k+'.csv')).open('w',encoding='utf-8-sig',newline='') as f:csv.writer(f).writerows(rows)
doc=['''<!doctype html><meta charset=utf-8><title>战斗系统 V2 · 验收</title><style>body{margin:36px auto;padding:0 24px;max-width:1250px;background:#101926;color:#e3eaf3;font:16px/1.65 system-ui}a,h2{color:#71e1d4}h2{margin-top:42px}h3{color:#ffc775}table{border-collapse:collapse;font-size:14px;width:100%}td,th{padding:6px;border-bottom:1px solid #374159;text-align:right}th{background:#233248}td:first-child,th:first-child{text-align:left}b{color:#ffc775}div{overflow:auto}img{width:100%}nav{background:#233248;padding:10px}</style>
<h1>战斗系统 V2 · 七人对战验收</h1><nav><a href="gallery.html">新旧实机动图</a>　<a href="moves.csv">招式数值</a>　<a href="yield.csv">每招收益</a>　<a href="matchups.csv">逐组数据</a>　<a href="probes.csv">连招记录</a>　<a href="groups.csv">分组汇总</a>　<a href="changes.patch">代码差异</a></nav>
<p>本地候选版。主样本每版 4,200 局。21 组异角色各 200 局，每个角色出战 1,200 局。两侧交换，按角色固定随机种子。下表均用百分数。胜率只计获胜，得分率给平局和 2,400 帧超时各半分。对角线未测。</p>''']
def table(rows):
 doc.append('<div><table>')
 for i,row in enumerate(rows):
  cell='th' if not i else 'td'
  doc.append('<tr>'+''.join(f'<{cell}>{html.escape(str(x))}</{cell}>' for x in row)+'</tr>')
 doc.append('</table></div>')
def data(tag):
 return [json.loads(l) for f in (base/tag).glob('*.jsonl') for l in f.read_text().splitlines()]
def records(rows):
 m=collections.defaultdict(list)
 for r in sorted(rows,key=lambda r:r[0]):
  for i,s in enumerate(r[-1]):
   a,b=s['id'],r[-1][1-i]['id']
   v=int(r[8]==f'P{i+1} WINS') if r[8] not in ('','DRAW') else .5
   m[a,b].append(v)
 return m
main=['baseline','final']
tags=['baseline','r1','r2','r3','r5','r6a','r6b','r6c','r6d','final','hell']
states={t:collect(t) for t in tags}
full={t:data(t) for t in main+['extra','extraB','hell']}
assert len(full['final'])==len(full['baseline'])==4200
assert all(x[:6]==y[:6] and [p['id'] for p in x[-1]]==[p['id'] for p in y[-1]] for x,y in zip(full['final'],full['baseline']))
groups=['版本 分组 角色 场次 胜率 得分率 平均余血 平均秒 普攻占比 L占比 其他技能占比 实际DPS L使用每局 L命中率 L每次收益 完防占格挡 最大受控帧 平均单局最大连伤 冲刺后J次数'.split()]
mat=['版本 组 角色 对手 样本 胜 负 超时及平局 胜率 得分率'.split()]
moves=['角色 ID 版本 招式编号 分级 单次伤害 段数 配置满伤 首个有效帧 有效帧数 收招帧 总帧 距离 硬直 推力 能量消耗 冷却 间隔 命中停顿 后继 续接起 续接止 击倒 霸体'.split()]
yields=['角色 版本 招式编号 次数 每局 使用占比 非格挡命中率 实扣血每次 伤害占比 未接触收招计数'.split()]
def group(t,g=None):
 rows,st,pairs=states[t] if g==None else collect(t,g)
 lab='全部' if g==None else 'ABCD'[g]
 for i,c in enumerate(st):
  n=c['games'];v=sum([pairs[i,j] for j in range(7)],[])
  groups.append([t,lab,names[i],n,ratio(v.count(1),n),ratio(sum(v),n),avg(c['hp'],n),avg(c['frames'],60*n),ratio(c['damageJ'],c['damage']),ratio(c['damageL'],c['damage']),ratio(c['damage']-c['damageJ']-c['damageL'],c['damage']),avg(60*c['damage'],c['frames']),avg(c['uses4'],n),ratio(c['connect4'],c['uses4']),avg(c['damageL'],c['uses4']),ratio(c['perfect'],c['blocked']),c['maxctrl'],avg(c['chain'],n),c['dash_j']])
  for j in range(7):
   v=pairs[i,j]
   if v:mat.append([t,lab,names[i],names[j],len(v),v.count(1),v.count(0),v.count(.5),ratio(v.count(1),len(v)),ratio(sum(v),len(v))])
for tag in tags:
 group(tag)
 if tag in main:
  for g in range(4):group(tag,g)
def g(t,l='全部'):return [x for x in groups if x[0]==t and x[1]==l]
def pair(a,b):return str(a)+' → '+str(b)
doc.append("""<p><b>整体普攻占比 45.58% → 39.69%。</b> L 使用 10,100 → 16,693 次，大招 1,575 → 1,247 次。半条能量的消费频率提高，满能量爆发的机会下降。应优先人测 ZJ 贴身压拳、拳术师追玄铃及大招储能。得分率不能直接解释为玩家胜率。</p>
<p>46 个本地回归脚本最终分别通过。一次并行跑中选角转轮断言失败，单独复跑 1,128 项通过，保留失败日志。98 组招式探针、联机直连帧 800 摘要 42533517、房间服帧 895 摘要 3668484183。直连协议 22、房间协议 19，旧端需同步升级，未上线。旧本地调校文件保留，V2 另用 balance_v2.cfg。三套实机预览共 99 个 GIF，33 组开关特效的帧数、扣血序列及最终血量完全相同。</p>""")
doc.append('<h2>旧版 → 新版</h2>')
table([['角色','胜率','得分率','普攻占比','L 次/局','L 命中率','L 均伤','DPS']]+[[a[2]]+[pair(a[j],b[j]) for j in [4,5,8,12,13,14,11]] for a,b in zip(g('baseline'),g('final'))])
for t in main:
 c=states[t][1]
 print(t,ratio(sum(x['damageJ'] for x in c),sum(x['damage'] for x in c)),sum(x['uses4'] for x in c),sum(x['uses5'] for x in c))
 doc.append('<h3>'+('原版' if t=='baseline' else 'V2')+' · 行角色对列角色的胜率 / 得分率</h3>')
 m=states[t][2]
 table([['%']+names]+[[names[i]]+[f'{ratio(m[i,j].count(1),len(m[i,j]))} / {ratio(sum(m[i,j]),len(m[i,j]))}' if i!=j else '—' for j in range(7)] for i in range(7)])
doc.append('<h2>重点复测 · 8 组各 1,000 局</h2><p>每组沿用主样本 200 局，再加种子编号 200～999 的 800 局。复测不重复加权到上面的整体结果。区间按同种子交换方的两局平均得分计算近似 95% 区间，不能解释玩家水平差异。</p>')
mm=records(full['final']+full['extra']+full['extraB'])
rr=[['角色','对手','胜','负','平或超时','得分率','约±百分点']]
for a,b in itertools.combinations(range(7),2):
 v=mm[a,b]
 if len(v)==1000:
  q=[sum(v[j:j+2])/2 for j in range(0,1000,2)]
  rr.append([names[a],names[b],v.count(1),v.count(0),v.count(.5),ratio(sum(v),1000),round(196*statistics.stdev(q)/len(q)**.5,1)])
assert len(rr)==9
table(rr);write('focus',rr);print(rr)
doc.append('<h2>AI 分组 · 得分率</h2><p>A、B 为地图 0，初距 320，分别延迟 1、6 个逻辑帧。C 将地图 1～5 分别配 70、155、310、418、238 像素，未独立拆分地图效应。D 将进攻偏好设为 0.93 和 0.32。C、D 交替反应延迟，D 的风格与席位、反应有关联。地狱单列 504 局，拳术师启用六帧防御与一帧压制观察，玄铃载入 PSO，其余沿用地狱配置。未调整原有反应速度或重新训练。</p>')
table([['分组']+names]+[[t+' '+z]+[x[5] for x in g(t,z)] for t in main for z in 'ABCD']+[['地狱专属']+[x[5] for x in g('hell')]])
doc.append('<h3>历轮记录</h3>')
table([['版本','局数','超时']+names]+[[t,len(states[t][0]),sum(not x[2] for x in states[t][0])]+[x[5] for x in g(t)] for t in tags])
doc.append('<p>R1 降低普攻，R2 调整霸体、远攻与回能，R3 拆分 L，R4 单独验收视觉并复用 R3 数值，R5 调整 AI，R6a～d 分别修正近身漏判、狼与墨印、挡防回能、召唤协同。R7 校验操作、回归及联网。小样本用于调试，最终样本包含初筛种子，仍需独立人测。</p>')
profiles={t:json.loads((base/t/'0.jsonl.moves').read_text()) for t in main}
def grade(i,m):
 if m==4:return 'CBC DCCC'.replace(' ','')[i]
 if m==8:return 'B' if i in (2,3,5,6) else 'A'
 if m==5:return 'B' if i==6 else 'A'
 if m==9:return 'B'
 return 'B' if m!=6 else 'A'
for i,id in enumerate(ids):
 for t in main:
  c=states[t][1][i]
  for k,s in sorted(profiles[t][id].items(),key=lambda x:int(x[0])):
   m=int(k); start=s['start'];active=s['active'];end=s['end'];link=s['link']
   hits=3 if m==4 and i==2 else s.get('hits',1)
   lo=s.get('link_start',start+active);hi=s.get('link_end',start+7)
   if i==2 and m in [2,3]:lo=14 if m==2 else 17;hi=lo+5
   moves.append([names[i],id,t,k,grade(i,m),s['damage'],hits,hits*s['damage'],start,active,max(0,end-start-active+1),end,s['reach'],s['stun'],s['push'],{4:50,5:100}.get(m,0),s.get('cooldown',0),s.get('interval',''),s['pause'],link,lo if link else '',min(end,hi) if link else '',s.get('knockdown',False),s.get('armor',False)])
   u=c['uses'+k]
   yields.append([names[i],t,k,u,avg(u,c['games']),ratio(u,c['uses']),ratio(c['connect'+k],u),avg(c['damage'+k],u),ratio(c['damage'+k],c['damage']),c['whiff'+k]])
for k,rows in zip(['groups','matchups','moves','yield'],[groups,mat,moves,yields]):write(k,rows)
doc.append('<h2>实测连招 · 41 像素起手</h2><p>满能量、地面、拳术师木桩，没有防御。每格为总扣血 / 最大连续伤害。首击确认接 L，砚秋第二击确认。L 后首次恢复自由即尝试普攻并追击。爆发测试为一整套普攻后首个自由帧尝试大招，包含可防御空隙。左右两侧、每次命中帧见明细。</p>')
probes=json.loads((base/'probes.json').read_text())
write('probes',[list(probes[0])]+[list(x.values()) for x in probes])
table([['角色','旧普攻满伤','普攻','普攻接 L','L 接普攻','L','大招','爆发尝试']]+[[n,sum(s['damage']*s.get('hits',1) for m,s in profiles['baseline'][id].items() if int(m) in (1,2,3,7,10,11))]+[str(x['damage'])+' / '+str(x['continuous']) for x in probes if x['id']==id and not x['side'] and x['plan']!='miss'] for id,n in zip(ids,names)])
doc.append('''<p>七人基础生命 100、步行 3 像素/帧、冲刺 7 帧 × 10 像素、冷却 12 帧，跳速初值 −14。起始能量 50，L 为 4 号技，耗 50；大招为 5 号技，耗 100。两者没有额外冷却。普通防御正面承受向上取整 10% 且至少 1 点，锁 9 帧、推 6，完防窗口 6 帧，锁 6 帧，免伤免推。普通可回能接触原为 10，新版非完防格挡给攻击者 3，命中给拳术师 7、其他 10，拳术师多段仅首次，L 和追击 9 不回能，受击者加 5。空挥不能取消接 L。倒地/起身无敌分别 18/10，鸣人 8/5。</p>
<p>招式表中的首帧从 1 起算，前摇等于首帧减一。推力为配置值，实际受边界及连击影响。距离是配置包围范围，真实接触还受像素、前移、锁点和高度限制。砚秋 8 号本体 12 帧，墨印独立到第 30 帧才攻击。拳术师 9 是命中派生。玄铃 4 的 1 帧对应召唤，最多三爪。鸣人普攻普通续接最迟到总帧，额外的下一帧输入由专门的状态分支处理。大招演出有独立时停，不能用动作帧直接推算现实秒数。无新增全局伤害衰减。</p>
<h2>逐招审查与反制</h2><p>A 保留，B 调参数，C 局部改造，D 改核心机制。编号按运行时 ID，描述取自机制。每段的配置与实测使用次数、命中、收益分别见上方两张明细表。未观察到使用的招式不填命中率。</p>''')
notes=[
('机械中距','直拳、上挑、终结腿按 5/7/10，补上伸缩杆贴身接触。空踢打落点，落空落地可反打。','起手前五次伺服前移至多 30，随后伸出直线冲杆，命中推离。可抢空挥，跳过窄轴后反击。AI 补上两段续按。','双脉冲打地面承诺动作，必须面对目标，保留纵向盲区。没有独立远攻。'),
('近身压制','短拳、挑拳、贴身追击、五拳按 4/5/7/2×5，缩短吸附。空拳封跳，不能替代贴地突进。','第 7 帧才开始接触，命中 8 转 9 号追击 10，格挡不升空，空挥至 36 帧。AI 在中距或第一拳确认时花能。','第 61 帧贯穿冲击，近距离蓄力能被打断，远处可跳；没有常规远程。'),
('召唤协同','直拳、上勾、灵狐、追踢为 4/5/6/8。第三段 150 内锁点，空挥可引出地面陷阱，命中追踢。空踢可压起身，防住再反打。','第 8 帧召狼，30 生命，追踪最多 180 帧，三爪各 6。第 9 攻击帧咬合，各爪间能跳离、格挡或击杀。AI 在有狼或低能量时允许空拳引狐。','横向狐火最多八次，利用起身压制。8 号雷线第 9 帧，跳离细线即可反击，收招至 38 帧。'),
('机动追击','两拳一踢 5/6/9。霸体仅终结踢起手，前两拳可打断，收招可惩罚。空踢用于落点换位。','原本直接继承机械参数。现在正常最多前移 24，手里剑冷却中增至 60；仍需身体接触，无无敌，格挡后可反击。','大招投射单击 32，可提前跳开。8 号手里剑 7 点，冷却 100，投后追步和等待再投之间取舍。'),
('墨印控场','五段 4/6/3/3/4，第四段影击、第五段收笔。第二击可转 L。空中笔触打落点，避开窄墨线可还击。','无印每帧最多前移 11。有未换位墨印时消耗它，原地笔锋从 59 增至 135，失去换位，冷却照走。AI 有印才优先转 L。','全屏瀑布首击确认才有第二击，可格挡。8 号落印延迟、180 帧冷却，二次输入交换位置，提前交换和延迟回响不会叠加双发。'),
('折扇节奏','闭扇、踢击、扇刃 5/6/9，空中扇扫打斜下。无扇不能普通攻击或防御，逼其交大招召回。','三拍依次 116/141/166，近身上限 18。外圈只吃末拍，收招到 43。无扇仍可用幻影，AI 会降低优先级。','血月五段 40，回收折扇。8 号旋扇第 9 帧起手，命中锁 60 帧；冲刺穿过或格挡令其失扇 180 帧。'),
('精准剑程','平斩、挑斩、重斩 5/6/9，实击攒两层剑意，受击消失。空中斩覆盖落点，地面长剑可被越过。','风回斩消耗全部剑意，0/1/2 层距离 108/118/128，伤害 17/21/25。第 9 帧生效，纵向缩窄，38 帧才收完。AI 根据层数决定距离。','五击大招从 50 降至 40，近身抢前摇。8 号巨剑锁施法时位置，冷却 80，看到落点后横移或冲刺。')]
for i,(title,j,l,u) in enumerate(notes):
 doc.append(f'<h3>{names[i]} · {title}</h3><p><b>地面 B / 空中 A　</b>{j}</p><p><b>L · {grade(i,4)}　</b>{l}</p><p><b>大招 {grade(i,5)}'+(' / 远攻 '+grade(i,8) if i>=2 else '')+f'　</b>{u}</p>')
doc.append('''<h2>表现与剩余风险</h2><img src="overview.png"><p>按行依次为地面、空中、远攻、L、大招。前两位无独立远攻。保留现有角色图集、实体武器和大招演出。程序绘制机械充能、拳路与追步、狼爪提示、折扇分拍和剑意线。墨线沿用动态宽度。真实命中反馈沿用碰撞事件，未新增战斗冻结。轻重停顿详见招式表。关闭战斗特效时额外隐藏墨迹和螺旋投射。</p>
<p>主样本超时从 345 局降至 317 局。拳术师的普攻占比明显下降，部分角色反而上升。ZJ 对拳术师、拳术师对玄铃仍极端，地狱 AI 存在明显策略优势。连招测试使用静止目标，不能证明不存在无限压制。未完成每张人物源图的解剖验收、全部无特效动作的逐帧复核、新绘大招素材和真人对战平衡验证。优先复核鸣人的出招与收招、玄铃召唤和第三段共用手势、拳术师贴身打点及各角色空中招式。没有把现有图集当作新绘素材。</p>
<p>统计按实际生命损失，含防御削血。普攻含空中及派生，技能为其余招式。命中率为有非格挡命中的施放次数占比，多段按施放去重，召唤和延迟攻击按最近施放归属。同时命中可能把同帧总扣血归给首个事件。完防比例按格挡事件计算。最大受控只计连续 STUN。空挥列仅统计到收招末帧仍未接触的次数，取消、召唤与延迟技不适合据此计算被反打概率。DPS 含演出与时停按 60 帧/秒折算。每局种子、胜负与原始计数保存在 raw.zip。</p>''')
(o/'index.html').write_text(''.join(doc),encoding='utf8')
with zipfile.ZipFile(o/'raw.zip','w',zipfile.ZIP_DEFLATED) as z:
 for t in tags+['extra','extraB']:
  for f in (base/t).glob('*.jsonl*'):z.write(f,t+'/'+f.name)
 for pat in ['*.txt','test_*.log','v2_direct*.log','after.log','old.log','clean.log','probes.json']:
  for f in base.glob(pat):z.write(f,f.name)
