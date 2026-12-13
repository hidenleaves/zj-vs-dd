/** node tools/bake_pixelfx.mjs <patch-gg/pixelfx checkout> <directory containing node_modules/pngjs>
 * Source revision 5294518ce7c72e48b6100a744596e0acf57f2826. See third_party/pixelfx/LICENSE.
 * Render only artwork. The duel owns the character, contacts, damage and freeze.
 */
import {readFileSync, writeFileSync, mkdirSync} from "node:fs";
import {pathToFileURL} from "node:url";
import {resolve} from "node:path";
import {createRequire} from "node:module";
const {PNG}=createRequire(resolve(process.argv[3]||".","package.json"))("pngjs");
const root=pathToFileURL(resolve(process.argv[2],"src")+"/");
const {createFrame,clearFrame,createFx,composite}=await import(new URL("core/index.js",root));
const out="assets/vfx/pixelfx";
mkdirSync(out,{recursive:true});
const seq=(n,start,step)=>Array.from({length:n},(_,i)=>start+i*step);
async function bake(name,id,times,options={}){
  const url=new URL("fx/"+id+".js",root);
  let src=readFileSync(url,"utf8").replace(/from "([^"]+)"/g,(_,p)=>'from "'+new URL(p,url)+'"');
  // Exclude canned hits, including when a move is blocked or misses.
  if(name==="upper")src=src.replace("HIT = A.t0 + A.sweep * 0.8","HIT = Infinity");
  if(name==="jab")src=src.replace("!struck && t >= OUT","false").replace("const q = t - OUT;","const q = -1;");
  const mod=await import("data:text/javascript;base64,"+Buffer.from(src).toString("base64"));
  const {size:[w,h],origin:[x,y]}=mod.meta;
  const fx=createFx(mod,{x,y,...options}),frame=createFrame(w,h);
  const cols=4,sheet=new PNG({width:w*cols,height:h*Math.ceil(times.length/cols)});
  let elapsed=0;
  for(const [i,time] of times.entries()){
    while(time-elapsed>1e-8){const step=Math.min(1/60,time-elapsed);fx.update(step);elapsed+=step}
    clearFrame(frame);
    if(name==="bolt")fx.draw(frame,"front");else fx.draw(frame);
    const rgba=Buffer.from(composite(frame,new Uint8ClampedArray(w*h*4),null));
    // Feather cropped light buffers at cell edges, preserving the bolt's bright channel.
    for(let v=0;v<h;v++)for(let u=0;u<w;u++){
      const k=(v*w+u)*4+3;
      const edge=Math.min(u,w-1-u,v,h-1-v);
      rgba[k]=Math.round(rgba[k]*Math.min(1,edge/8));
    }
    for(let row=0;row<h;row++)rgba.copy(sheet.data,((Math.floor(i/cols)*h+row)*sheet.width+i%cols*w)*4,row*w*4,(row+1)*w*4);
  }
  writeFileSync(out+"/"+name+".png",PNG.sync.write(sheet));
  console.log(name,w,h,times.length);
}
await bake("bolt","lightning/lightning-strike",[.77,.797,.864,.938,1.05,1.09,1.17,1.275,1.31,1.39,1.48,1.61]);
await bake("portal","arcane/portal",seq(12,0,.075),{width:23,height:25});
await bake("rune","arcane/rune-circle",seq(32,0,.045));
await bake("upper","melee/uppercut",[.024,.038,.056,.076,.097,.123,.154,.186,.216,.25,.29,.33]);
await bake("jab","melee/thrust",[.008,.02,.04,.07,.09,.12,.15,.18,.21,.24,.27,.30],{reach:32});
await bake("spark","impacts/hit-spark",seq(16,.016,.03),{height:0});
await bake("magic","impacts/hit-spark",seq(16,.016,.03),{height:0,palette:["#301855","#6046b7","#7266ff","#47bcff","#7beaff","#ceffff","#ffffff"]});
await bake("breath","fire/fire-breath",seq(44,0,1/30));
