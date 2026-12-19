from pathlib import Path
import subprocess,sys,time,concurrent.futures,os,json
engine,tag,count=sys.argv[1:4]
dest=Path("artifacts/battleV2")/tag
dest.mkdir(exist_ok=True,parents=True)
workers=10
t=time.time()
def worker(i):
 f=(dest/f'{i}.jsonl').resolve()
 with open(dest/f'{i}.log','w') as log:
  subprocess.run([engine,'--headless','--single-threaded-scene','--log-file',str(dest.resolve()/f'engine{i}.txt'),'-s','tests/benchmark_v2.gd','--',str(f),str(i),str(workers),count,*sys.argv[4:]],stdout=log,stderr=log,check=True)
 return sum(1 for _ in f.open())
with concurrent.futures.ThreadPoolExecutor(workers) as pool:
 print(tag,sum(pool.map(worker,range(workers))),round(time.time()-t,1))
