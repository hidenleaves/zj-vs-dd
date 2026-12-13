/* Original 64x80 spirit poses. node tools/spirit_poses.cjs <directory containing node_modules/pngjs> */
const {PNG}=require(require.resolve("pngjs",{paths:[require("path").resolve(process.argv[2]||".")]}))
const colors="241938 504277 9084be d2c8ed fff4ed ffffff d45980 ff9aab 42348a 7667de 83e6ff ffc460 a73655".split(" ").map(c=>Buffer.from(c+"ff","hex"))
let img,ox,oy,sign
function poly(c,...v){
 let pts=[];for(let i=0;i<v.length;i+=2)pts.push([ox+sign*v[i],oy+v[i+1]])
 for(let y=Math.floor(Math.min(...pts.map(p=>p[1])));y<Math.max(...pts.map(p=>p[1]));y++){
 let xs=[]
 pts.forEach(([x,a],i)=>{let [u,b]=pts[(i+1)%pts.length];if((a>y+.5)!=(b>y+.5))xs.push(x+(u-x)*(y+.5-a)/(b-a))})
 xs.sort((a,b)=>a-b)
 for(let j=0;j<xs.length;j+=2)for(let x=Math.round(xs[j]);x<Math.round(xs[j+1]);x++)colors[c].copy(img.data,4*(y*img.width+x))
 }}
function dot(c,x,y,w=1,h=1){poly(c,x,y,x+w,y,x+w,y+h,x,y+h)}
function both(fn){for(sign of [-1,1])fn();sign=1}
function front(i){
 let u=Math.min(1,i/5),a=Math.round(10*(1-u)),b=Math.round(5*(1-u)),k=Math.round(4*Math.sin(i*.65)),j=Math.round(2*Math.sin(i*.7))
 // flowing brush tail, behind the two hind feet
 poly(0,-6,42,6,42,10+k,57,7+k,69,k-2,79,k-2,74,k-9,70,k-10,60)
 poly(2,-5,44,5,44,8+k,58,6+k,67,k,76,k,72,k-7,68,k-8,60)
 poly(4,-4,47,3,47,k+5,61,k,58,k-1,65,k-7,60)
 poly(8,k-8,61,k-3,65,k,62,k+2,66,k+8,59,k+6,67,k,76,k,72,k-7,68)
 poly(9,k-6,65,k,69,k+5,65,k,74,k,71)
 poly(10,k-3,68,k,73,k+2,69,k,71)
 both(()=>{
 let x=13+b,y=65-b
 poly(0,1,38,12,39,x+4,48,x+2,y-7,x+5,y-3,x+3,y+1,x-3,y+1,x-6,y-4,3,53)
 poly(2,4,41,11,40,x+2,49,x,y-6,x+3,y-2,x+2,y,x-2,y,x-4,y-5)
 poly(4,7,41,11,41,x+1,49,x-1,y-6,x-4,y-10)
 dot(4,x-2,y-4,4,3);dot(1,x,y-1,1,2)
 // foreleg and paw pads
 let h=2+a+j,w=24-b
 poly(0,6,36,15,37,w+5,h+12,w+6,h+5,w+4,h+3,w+4,h+1,w+1,h+1,w,h,w-3,h,w-6,h+4,w-6,h+11,7,26)
 poly(2,9,34,14,34,w+3,h+12,w-3,h+9)
 poly(4,9,30,14,31,w+1,h+10,w-4,h+9)
 poly(5,w-5,h+5,w-2,h+1,w+2,h+2,w+5,h+6,w+3,h+11,w-2,h+12,w-5,h+9)
 dot(6,w-2,h+7,5,3);dot(7,w-1,h+6,3,3);for(let z=-3;z<=3;z+=3)dot(6,w+z-1,h+3+Math.abs(z)/3,2,2)
 poly(9,w-6,h+13,w+3,h+14,w+2,h+17,w-7,h+15)
 dot(10,w-3,h+14,3,1)
 })
 poly(0,-11,27,11,27,11,45,6,53,0,57,-6,53,-11,45)
 poly(2,-9,30,9,30,10,44,5,51,0,54,-5,51,-10,44)
 poly(4,-9,33,8,33,6,46,0,52,-7,45)
 poly(5,-9,34,10,35,0,47)
 oy+=b
 both(()=>{
 poly(0,3,18,17,5,16,22,12,27)
 poly(4,5,18,15,8,14,23)
 poly(6,7,18,14,11,12,21)
 poly(7,9,17,13,14,12,20)
 })
 poly(0,-6,15,0,12,6,15,14,20,16,26,20,29,16,30,18,34,11,33,6,37,-6,37,-11,33,-18,34,-16,30,-20,29,-16,26,-14,20)
 poly(3,-6,16,0,14,6,16,14,22,15,27,17,29,14,29,16,32,11,31,5,35,-5,35,-11,31,-16,32,-14,29,-17,29,-14,26,-13,21)
 poly(4,-10,19,0,14,11,20,13,27,8,30,4,34,-4,34,-10,30,-13,26)
 both(()=>{
 poly(0,3,25,12,22,10,27,6,29,4,28);dot(9,6,25,3,3);dot(10,7,27,2,1);dot(5,6,25)
 poly(6,10,29,15,26,12,29,14,29,9,31)
 poly(6,3,20,10,17,6,21);poly(5,1,30,5,28,8,30,2,33)
 })
 poly(6,0,15,2,19,0,24,-2,19);dot(11,-1,18,2,3)
 dot(0,-2,29,4,2);poly(0,-3,32,3,32,0,36);dot(7,-1,33,2,1)
 poly(0,-11,34,0,37,11,34,8,40,0,42,-8,40)
 poly(12,-9,35,0,38,9,35,7,39,0,41,-7,39)
 poly(11,0,37,4,40,0,44,-4,40);dot(5,-1,39,2,2)
 oy-=b
}
function profile(i){
 let d=Math.round(3*Math.sin(i*Math.PI/4)),g=i===0?0:Math.min(5,i+1)
 // trailing tail, arched back and paws
 poly(0,-9,50,-23,56,-30,49,-31,36+d,-26,40+d,-24,31+d,-18,45,-5,36)
 poly(9,-9,48,-23,54,-29,48,-30,39+d,-25,44+d,-24,36+d,-19,48,-6,39)
 poly(10,-26,46+d,-23,48,-22,43+d,-19,50,-25,50)
 poly(0,-24,52,-21,36,-13,29,-6,23,8,32,12,49,5,52,1,47,-11,53,-14,58,-22,58)
 poly(3,-22,51,-19,37,-8,27,7,34,10,48,6,50,2,44,-13,52,-15,56,-21,56)
 poly(4,-20,46,-17,35,-9,30,1,42,-9,49,-11,40)
 poly(0,-7,35,5,37,12,48,20,51,20,56,10,56,2,51,-6,48)
 poly(4,-5,37,4,38,11,50,18,52,18,54,10,54,2,49,-5,47)
 poly(0,-10,24,-12,6,1,15,10,9,11,20,18,25,21,30,31,31,29,35,19,36,26,36+g,22,40+g,12,41+g,5,46,0,43,-7,46,-5,40,-16,41,-12,35,-20,34)
 poly(3,-8,24,-10,10,0,18,9,12,9,22,16,26,20,32,28,32,27,34,14,35,23,37+g,18,39+g,11,40+g,6,43,1,40,-5,43,-3,38,-13,39,-8,34,-16,33)
 poly(4,-7,23,-9,11,2,19,14,24,19,32,25,33,11,36,5,42,3,37,-9,38,-4,32,-14,32)
 poly(6,-7,14,-5,24,2,21);poly(7,-5,18,-3,23,0,21)
 poly(0,4,25,16,28,14,32,9,31);dot(9,10,28,4,3);dot(10,11,30,3);dot(5,10,28)
 poly(6,3,32,10,33,1,35,-4,34);poly(6,10,21,17,25,14,26)
 dot(0,27,31,4,2);poly(12,14,35,26,35,25,35+g,17,36+g);poly(5,19,35,22,35,20,38)
 poly(0,-12,38,1,44,7,44,3,49,-11,44);poly(6,-10,40,2,45,5,45,2,47,-9,43);dot(11,1,45,4,4)
}
for(let [name,fn,n] of [['pounce',front,12],['roar',profile,8]]){
 img=new PNG({width:256,height:80*n/4})
 for(let i=0;i<n;i++){ox=32+i%4*64;oy=80*Math.floor(i/4);sign=1;fn(i)}
 require('fs').writeFileSync('assets/characters/xuanling/'+name+'.png',PNG.sync.write(img))
}
