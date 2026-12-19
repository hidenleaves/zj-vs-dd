from pathlib import Path
import concurrent.futures, subprocess,sys,re
base=Path("artifacts/battleV2")
def run(t):
 log=base/(t.stem+".log")
 with log.open('wb') as l:
  r=subprocess.run([sys.argv[1],"--headless","--log-file",str(log.resolve())+".godot","-s",str(t),"--quit-after","4000"],stdout=l,stderr=l)
 errors=list(dict.fromkeys(x for x in log.read_text(errors="replace").splitlines() if re.search('^FAIL|^SCRIPT ERROR|^ERROR:',x)))
 return t.stem+" "+str(r.returncode)+" "+" ".join(errors[:4])
with concurrent.futures.ThreadPoolExecutor(5) as pool:
 for line in pool.map(run,[f for f in Path("tests").glob("test_*.gd") if f.stem[5:] not in ['online','server_client','version_client','sample','menu_video'] and (len(sys.argv)==2 or f.stem[5:] in sys.argv[2:])]):
  print(line,flush=True)
