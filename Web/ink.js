
'use strict';
const $=id=>document.getElementById(id),canvas=$('film'),ctx=canvas.getContext('2d'),reduce=matchMedia('(prefers-reduced-motion: reduce)');
const clamp=x=>Math.max(0,Math.min(1,x)),ease=t=>(t=clamp(t),t*t*(3-2*t)),mix=(a,b,f)=>a+(b-a)*f;
let R,mid,width,height,job,active=false,now=0;
function resize(){
 width=innerWidth;height=innerHeight;
 const d=Math.min(2,devicePixelRatio||1);
 canvas.width=Math.round(width*d);canvas.height=Math.round(height*d);
 R=Math.min(width/1360,height/785);
 mid=width/2/R;
 ctx.setTransform(R*d,0,0,R*d,width*d/2,height*d/2);
 ctx.lineCap=ctx.lineJoin='round';
 redrawMarks();
 if(active)render(now)
}
// Pen centerlines in writing order. The same sampled point drives both nib and wet stroke.
const script=[
 // て
 [0,620,'M3 14 Q6 17 14 15 C32 11 50 6 66 5 Q71 5 65 7 C48 14 33 29 34 46 C35 60 47 66 62 67'],
 // が
 [792,1290,'M98 26 Q102 29 109 27 C120 24 134 18 139 23 C145 29 136 59 128 64 Q125 67 117 57'],
 [1440,1725,'M126 3 Q128 6 125 14 C118 33 106 53 98 63'],
 [1900,2070,'M150 19 C159 24 166 33 168 40'],
 [2175,2250,'M155 5 Q161 8 164 13'],
 [2335,2410,'M165 0 Q171 3 174 8'],
 // み
 [2555,3100,'M211 11 Q215 13 222 11 L239 7 Q244 6 242 10 C236 22 225 49 217 58 C209 67 201 57 204 49 C210 31 251 36 277 54'],
 [3220,3420,'M261 25 C263 43 254 62 238 70']
].map(([a,b,d])=>{
 const path=document.createElementNS('http://www.w3.org/2000/svg','path');path.setAttribute('d',d);
 const length=path.getTotalLength(),count=Math.ceil(length*1.4);
 const pts=Array.from({length:count+1},(_,i)=>path.getPointAtLength(length*i/count));
 return {a,b,pts,count}
});
function point(s,t){
 const p=clamp((t-s.a)/(s.b-s.a)),k=p*.63+ease(p)*.37;
 return Math.round(k*s.count)
}
function pen(t){t=Math.max(0,t);
 for(let j=0;j<script.length;j++){
  const s=script[j];
  if(t<s.a){
   const prev=script[j-1],A=prev.pts[prev.count],B=s.pts[0],u=(t-prev.b)/(s.a-prev.b);
   return [mix(A.x,B.x,ease(u)),mix(A.y,B.y,ease(u))-14*Math.sin(u*Math.PI)]
  }
  if(t<=s.b){const p=s.pts[point(s,t)];return [p.x,p.y]}
 }
 const end=script.at(-1).pts.at(-1);return [end.x,end.y]
}
function write(t,ctx=canvas.getContext("2d"),width=1){
 ctx.strokeStyle='#242726';
 for(const s of script){
  if(t<s.a)break;
  let end=point(s,t);
  for(let j=1;j<=end;j++){
   const a=s.pts[j-1],b=s.pts[j],f=(b.y-a.y)/Math.hypot(b.x-a.x,b.y-a.y);
   const flow=Math.sin(Math.PI*j/s.count);
   ctx.lineWidth=width*(2.36+1.66*Math.max(0,f)+.95*flow);
   ctx.beginPath();ctx.moveTo(a.x,a.y);ctx.lineTo(b.x,b.y);ctx.stroke()
  }
 }
}
// Original line study based on the supplied hand pose. Extend the forearm to the edge at every size.
function hand(x,y,t){
 ctx.save();ctx.translate(x,y);
 const [,tip]=pen(t);
 let mean=0;
 for(let i=-140;i<=140;i+=20)mean+=pen(Math.max(0,t+i))[1]/15;
 const rot=.015*Math.sin(t*.0025)-.08*ease((t-3440)/440)+.002*(tip-mean);
 ctx.rotate(rot);ctx.scale(1.52,1.52);ctx.translate(-485,-375);
 const left=485-(mid+x+225)/1.52;
 ctx.lineWidth=.86;ctx.strokeStyle='#343634';ctx.fillStyle='#fdfcf9';
 const draw=(d,opaque=false)=>{let p=new Path2D(d);if(opaque)ctx.fill(p);ctx.stroke(p)};
 draw('M'+left+' 71 C'+(left+70)+' 102 161 200 249 246 Q280 258 300 254 C316 251 322 239 347 232 L368 221 Q375 216 385 222 L427 246 C440 253 440 266 448 283 C454 296 451 302 456 314 Q460 332 445 323 L438 318 Q440 332 423 331 C419 332 422 346 426 347 Q432 349 439 337 Q443 358 427 353 L415 348 Q414 369 398 353 Q381 365 385 341 Q388 306 357 321 C342 330 326 336 308 337 Q293 338 276 327 C245 307 217 317 '+left+' 260',true);
 draw('M381 319 C391 320 400 328 415 324 C424 324 439 320 434 307 Q432 300 418 294 M384 339 Q389 322 399 328 C410 332 396 358 392 352 Q390 349 396 348 Q403 358 409 359 Q415 360 417 347 Q416 343 411 346 Q396 355 402 337 Q407 324 416 334 Q419 340 415 347 M417 332 Q425 332 430 328');
 draw('M485 375L462 358L322 202Q318 197 323 194Q327 192 331 196L473 354Z',true);
 draw('M465 356L473 354 M478 369L481 368L485 375Z');
 draw('M436 313 C438 305 428 296 413 291 L382 284 Q365 280 358 271 C351 261 363 257 367 270 C375 293 387 286 377 266 Q388 281 398 287 Q409 291 412 292 L427 302 Q436 320 414 325 Q403 327 380 318 C363 310 345 335 326 333 Q297 335 288 323 C276 308 290 285 296 294 C301 301 288 314 298 321 Q302 326 318 327 Q344 331 328 336',true);
 draw('M415 293 Q402 290 388 287 M412 322 Q424 323 425 309 Q426 301 420 299 Q420 314 412 320 Q410 322 412 322 M420 291 C412 278 416 263 423 260 Q434 256 422 273 Q410 287 397 269 C389 260 395 237 399 253 Q401 264 396 271');
 ctx.restore()
}
const duration=5520;
function render(ms){
 now=ms;
 const blend=ease((ms-4740)/780);
 $('ui').style.opacity=blend;
 $('intro').style.opacity=1-ease((ms-4370)/490);
 ctx.clearRect(-mid,-height/(2*R),2*mid,height/R);
 const t=ms-425;
 ctx.save();ctx.globalAlpha=ease(ms/320);
 ctx.save();ctx.translate(-140,-30);ctx.rotate(-.036);write(t);ctx.restore();
 const [x,y]=pen(Math.max(0,t)),start=ease(ms/425),end=ease((t-3420)/540);
 ctx.globalAlpha*=1-ease((t-3480)/465);
 if(ctx.globalAlpha>.001)hand(-140+x*Math.cos(.036)+y*Math.sin(.036)-124*(1-start)-158*end,
  -30+y*Math.cos(.036)-x*Math.sin(.036)-82*(1-start)-113*end,t);
 ctx.restore()
}
function finish(){
 cancelAnimationFrame(job);active=false;$('intro').hidden=true;$('ui').style.opacity=1;$('ui').inert=false;pauseRoute()
}
function start(manual=false){
 cancelAnimationFrame(job);
 if(!manual&&reduce.matches)return finish();
 $('ui').inert=true;$('intro').hidden=false;active=true;pauseRoute();now=0;resize();
 let epoch;
 function step(t){epoch??=t;if(t-epoch>=duration)return finish();render(t-epoch);job=requestAnimationFrame(step)}
 job=requestAnimationFrame(step)
}
// Reuse the pen strokes at a smaller optical size in the corner.
function fitDrawing(node,w,h){
 const physical=Math.max(1,window.devicePixelRatio||1)*node.offsetWidth;
 if(!physical)return;
 const ratio=Math.ceil(physical*1.8)/w;
 node.width=Math.round(w*ratio);node.height=Math.round(h*ratio);
 const g=node.getContext('2d');g.scale(ratio,ratio);return g
}
function redrawMarks(){
 const mark=fitDrawing($('kana'),300,101);
 if(mark){
  mark.translate(9,19);mark.rotate(-.036);mark.lineCap=mark.lineJoin='round';write(3420,mark,1.28)
 }
 drawEnvelope();
 document.querySelectorAll('canvas.icon').forEach(drawIcon)
}
function drawIcon(icon){
 const p=fitDrawing(icon,36,36);if(!p)return;
 p.lineCap=p.lineJoin='round';p.strokeStyle=p.fillStyle=getComputedStyle(icon).color;
 p.lineWidth=1.45;
 const line=(d,fill=false)=>{const q=new Path2D(d);if(fill)p.fill(q);p.stroke(q)};
 switch(icon.dataset.icon){
  case 'envelope':
   line('M3 9Q18 8.5 33 9L33 27Q18 27.6 3 27Z M3 9L16 19Q18 20.6 20 19L33 9 M3 27L14 17.7 M33 27L22 17.7');break;
  case 'sealed':
   line('M5 10H31V27H5Z M5 10L18 20 31 10 M5 27L14 17 M31 27L22 17');
   line('M21 19A3 3 0 1 1 15 19A3 3 0 1 1 21 19',true);break;
  case 'travelling':
   line('M2 16H8M5 21H8M10 13L31 9 34 23 13 27Z M10 13L22 19 31 9 M13 27L20 18M34 23L25 17');break;
  case 'delivered':
   line('M6 12Q6 6 17 6T28 12L28 25L6 25Z M11 13H23 M14 17H20 M17 25V31 M12 31H22');break;
  case 'archive':
   line('M3 10L32 10L32 16L3 16Z M6 16L6 29L29 29L29 16 M14 21H21 M7 6H28');break;
  case 'drafts':
   line('M7 8L26 5L29 28L10 31Z M25 6L30 6L31 25L29 25 M11 13L22 11 M12 18L23 16 M13 23L19 22');break;
  case 'pen':
   line('M6 27L9 20L25 4Q27 2 29 4L30 5Q32 7 30 9L14 25Z M9 20L14 25 M23 6L28 11 M6 27L10 23 M4 31Q10 29 16 30T31 29');break;
  case 'fold':
   line('M6 6L29 6L29 22L20 31L6 30Z M20 30L20 22L29 22 M12 13L23 13 M12 18L19 18');break;
  case 'twig':
   p.lineWidth=1.1;line('M3 26Q17 16 31 13 M13 20Q12 15 5 13Q6 19 13 20 M20 17Q22 10 28 7Q28 13 20 17 M16 19Q22 23 27 22Q23 18 16 19 M17 18Q15 14 16 9Q20 13 17 18');
   break
 }
}
// The date belongs to the envelope. Fade the ink as the flap lifts.
function cancellation(p,mark){
 p.save();p.translate(231,78);p.rotate(-.16);
 p.strokeStyle=p.fillStyle=mark.unread==='true'?'#ac4734':'#60746d';
 p.lineWidth=1.45;
 p.stroke(new Path2D('M-35 0a35 34.7 0 1 0 70 0a35 34.7 0 1 0-70 0 M-30-10h60M-30 10h60'));
 p.lineWidth=.95;
 p.stroke(new Path2D('M-31.5 0a31.5 31.7 0 1 0 63 0a31.5 31.7 0 1 0-63 0 M-18 19l10-6 9 6 7-4 10 6 M-9 23Q0 22 9 23'));
 p.lineWidth=1.65;
 p.stroke(new Path2D('M-7-23H7M-7-19H7M0-19V-13'));
 for(const y of [-6,0,6]){
  p.save();p.translate(-90,y);
  p.stroke(new Path2D('M0 1Q9-4 19 0T38 0Q47-4 54-1'));
  p.restore()
 }
 p.font='12px Yozai, monospace';p.textAlign='center';
 p.fillText(mark.stamp.slice(2,10).replaceAll('-','.'),0,4.5,52);
 p.restore()
}
// The mailbox and the first frame share the same outline, angle and seal.
function stationery(p,t=0,mark){
 const lift=ease(t/.27),unseal=ease(t/.135),pull=ease((t-.22)/.41),expand=ease((t-.58)/.42);
 const hinge=Math.cos(lift*Math.PI);
 p.lineCap=p.lineJoin='round';p.lineWidth=1.35;
 const ink='#383a36',ivory='#fdfcf9';
 const trace=(d,fill=null,line=ink,w=1.35)=>{
  const path=new Path2D(d);
  if(fill){p.fillStyle=fill;p.fill(path)}
  if(line){p.lineWidth=w;p.strokeStyle=line;p.stroke(path)}
 };
 const flap='M28 46 Q91 94 156 139 Q164 145 173 139 Q235 95 301 46 Q189 45 28 46Z';
 const top=54-173*pull-81*expand;
 const envOpacity=1-ease((t-.55)/.24);
 const paperSide=(front)=>{
  p.save();
  const wide=1+2.05*expand,high=1+3.55*expand;
  const cx=165,cy=top+68;
  p.translate(cx,cy);p.rotate(.036*Math.sin(Math.PI*pull)-.016*Math.sin(Math.PI*expand));p.scale(wide,high);p.translate(-cx,-68);
  p.globalAlpha*=1-ease((t-.71)/.25);
  if(front&&pull>.5){
   p.shadowBlur=9;p.shadowColor='#44362616';p.shadowOffsetY=4
  }
  trace('M42 0H288V135H42Z',ivory,'#565d56',1/wide);
  p.shadowColor='transparent';
  p.globalAlpha*=ease((t-.25)/.26)*(1-ease((t-.65)/.19));
  for(let j=0;j<5;j++){
   const y=39+17*j;
   trace('M64 '+y+' L'+(j===4?167:263)+' '+y,null,'#9a9f947d',.72/high)
  }
  trace('M151 24Q164 18 179 17 M163 20Q157 21 156 15Q161 15 163 20 M168 18Q174 13 178 14Q174 18 168 18 M166 19Q171 19 176 23Q169 24 166 19',null,ink,1/wide);
  p.restore()
 };
 const dy=76*lift+69*pull+130*expand;
 p.save();p.globalAlpha*=envOpacity;
 p.translate(0,dy);
 if(hinge<0){
  p.save();p.translate(0,46);p.scale(1,hinge);p.translate(0,-46);
  trace(flap,'#efeee8');p.restore()
 }
 trace('M31 46 Q90 45 161 46 T298 46 Q301 46 301 49 Q300 121 302 196 Q302 199 299 199 Q201 198 158 199 T32 199 Q29 199 29 196 Q30 126 28 49 Q28 46 31 46Z','#e8e8e1');
 if(pull<1)paperSide(false);
 trace('M28 46 Q91 94 156 139 Q164 145 173 139 Q235 95 301 46 L302 198 Q201 198 158 199 T30 199Z',ivory);
 trace('M30 198 Q75 160 130 121 M301 198 Q250 155 199 121',null,ink,1.05);
 if(hinge>0){
  p.save();p.translate(0,46);p.scale(1,hinge);p.translate(0,-46);
  trace(flap,ivory);p.restore()
 }
 if(unseal<1){
  p.globalAlpha*=1-unseal;
  if(mark?.stamp)cancellation(p,mark);
  p.translate(165,142-17*unseal);p.rotate(.34*unseal);p.translate(-165,-142);
  trace('M177 142A12 12 0 1 0 153 142A12 12 0 1 0 177 142',ivory,ink,1.05);
  trace('M158 151 Q165 143 171 133 M165 142 Q166 135 162 134 Q160 138 165 142 M163 145 Q168 140 172 143 Q170 147 163 145',ink,ink,1.02)
 }
 p.restore();
 if(pull>=1){
  p.save();p.translate(0,145+32*expand);paperSide(true);p.restore()
 }
}
function drawEnvelope(){
 const p=fitDrawing($('envelope'),330,222);if(!p)return;
 p.translate(165,122);p.rotate(-.045);p.translate(-165,-122);stationery(p,0,$('envelope').dataset)
}
let opening=null;
const openDuration=1720;
function beginOpening(){
 if(reduce.matches)return readLetter(openingItem,false);
 const el=$('envelope'),r=el.getBoundingClientRect(),s=el.offsetWidth/330;
 const matrix=new DOMMatrix(getComputedStyle(el).transform==='none'?undefined:getComputedStyle(el).transform);
 const angle=Math.atan2(matrix.b,matrix.a);
 const layer=$('turnCanvas'),d=Math.min(2,devicePixelRatio||1);
 layer.width=innerWidth*d;layer.height=innerHeight*d;
 opening={x:r.x+r.width/2,y:r.y+r.height/2,s,angle,d,raf:0,mark:{...el.dataset}};
 pauseRoute();
 $('turn').hidden=false;$('inbox').classList.add('inFlight');$('ui').inert=true;
 $('turn').focus({preventScroll:true});
 openingFrame(0);
 let start;
 const frame=ms=>{
  if(!opening)return;
  start??=ms;
  const t=clamp((ms-start)/openDuration);
  openingFrame(t);
  if(t<1)opening.raf=requestAnimationFrame(frame);
  else endOpening()
 };
 opening.raf=requestAnimationFrame(frame)
}
function openingFrame(t){
 const {x,y,s,angle,d}=opening,p=$('turnCanvas').getContext('2d');
 p.setTransform(d,0,0,d,0,0);p.clearRect(0,0,innerWidth,innerHeight);
 const align=ease(t/.48);
 p.save();p.translate(mix(x,innerWidth/2,align),mix(y,innerHeight/2,align));
 p.rotate(angle*(1-align));p.scale(s,s);p.translate(0,11);
 p.rotate(-.045*(1-align));p.translate(-165,-122);
 stationery(p,t,opening.mark);p.restore();
 $('inbox').style.opacity=1-ease(t/.18);
 if(t>=.68&&!opening.reading){
  opening.reading=true;readLetter(openingItem,false)
 }
 if(opening.reading){
  const reveal=ease((t-.755)/.245);
  $('letter').style.opacity=reveal;
  $('letter').style.transform='translateY('+(1-reveal)*12+'px)'
 }
}
function endOpening(){
 if(!opening)return;
 const visible=opening.reading;cancelAnimationFrame(opening.raf);opening=null;
 $('turn').hidden=true;$('inbox').classList.remove('inFlight');$('inbox').style.opacity='';
 $('letter').style.opacity='';$('letter').style.transform='';
 $('ui').inert=false;pauseRoute();if(!visible)readLetter(openingItem,false)
}
$('turn').onclick=endOpening;
addEventListener('resize',endOpening)

