const canvas = document.querySelector('.drawing canvas');
const ctx = canvas.getContext('2d');
const buttons = document.querySelectorAll('[data-view]');
let angle = .58, separation = 0, mode = 'solid', frame;
function draw() {
  const dark = getComputedStyle(document.documentElement).colorScheme === 'dark' ||
    (getComputedStyle(document.documentElement).colorScheme === 'light dark' && matchMedia('(prefers-color-scheme:dark)').matches);
  const ink = dark ? '#97c6ff' : '#144e9a';
  const light = dark ? '#233d61' : '#fafcff';
  const shade = dark ? '#172f51' : '#c8defb';
  const wire = mode === 'wire';
  ctx.setTransform(2,0,0,2,0,0);
  ctx.clearRect(0,0,720,520);
  const c=Math.cos(angle), s=Math.sin(angle);
  // Perspective projection from the street corner, with a low horizon.
  function project([x,y,z]){
    const scale=1550/(1550+(x-175)*s+(y-150)*c);
    return [360+((y-150)*s-(x-175)*c)*scale,323+(80-z)*scale];
  }
  function path(points,fill=null,width=1,color=ink){
    ctx.beginPath();
    points.forEach(([x,y])=>ctx.lineTo(x,y));
    if(fill){ctx.closePath();ctx.fillStyle=fill;ctx.fill()}
    ctx.strokeStyle=color;ctx.lineWidth=width;ctx.stroke();
  }
  const line=(a,b,w=.65,col=ink)=>path([project(a),project(b)],null,w,col);
  const face=(pts,fill,w=1)=>path(pts.map(project),wire?light+'55':fill,w);
  function box(x,y,z,a,b,h,front=light,side=shade){
    const A=[x,y,z], B=[x+a,y,z], C=[x,y+b,z];
    const D=[x,y,z+h], E=[x+a,y,z+h], F=[x,y+b,z+h];
    face([B,[x+a,y+b,z],C,A],shade,.6);
    face([A,B,E,D],front);
    face([A,C,F,D],side);
    if(z+h<80) face([D,E,[x+a,y+b,z+h],F],light,.8);
  }
  function glass(x,y,z,a,b,h){
    const grad=ctx.createLinearGradient(260,390-z-h,280,405-z);
    grad.addColorStop(0,'#12386a');grad.addColorStop(.45,'#548bc8');grad.addColorStop(1,'#c7e4ff');
    box(x,y,z,a,b,h,grad,grad);
    for(const side of [0,1]){
      const pt=(n,k)=>[x+(side?0:n),y+(side?n:0),z+k];
      for(let i=0;i<(side?b:a);i+=24){
        line(pt(i,0),pt(i,h),2);
        line(pt(i+2,0),pt(i+2,h),.8,light);
        line(pt(i+9,0),pt(i+9,h),.6,'#ffffff77');
      }
      line(pt(0,h-17),pt(side?b:a,h-17),1.3);
    }
  }
  // Extension lines and dimension ticks.
  ctx.font='11px monospace';ctx.fillStyle=ink;
  for(const x of [68,123,424,623]){
    path([[x,25],[x,465]],null,.5,ink+'77');
    path([[x-5,55],[x+5,45]],null,1);
  }
  for(const y of [50,117,275,414]){
    path([[22,y],[690,y]],null,.5,ink+'77');
    path([[42,y-5],[52,y+5]],null,1);
  }
  ctx.fillText('12 400',247,43);ctx.fillText('8 600',506,43);
  ctx.fillText('+6.80',3,110);ctx.fillText('±0.00',3,407);
  for(let i=-200;i<650;i+=38){
    line([i,-130,0],[i,560,0],.5,ink+'42');
    line([-110,i,0],[560,i,0],.5,ink+'42');
  }
  for(const z of [10,132,254+separation]){
    line([-130,0,z],[540,0,z],.6,ink+'88');
    line([0,-130,z],[0,540,z],.6,ink+'88');
  }
  let seed=43;
  const random=()=> (seed=seed*16807%2147483647)/2147483647;
  function tree(x,y,h){
    function branch(x,y,len,a,n){
      const u=x+Math.sin(a)*len,v=y-Math.cos(a)*len;
      path([[x,y],[u,v]],null,n*.32,ink+'aa');
      if(n>1)for(let i=-1;i<=1;i++)branch(u,v,len*(.58+random()*.23),a+i*.56+random()*.45-.22,n-1);
      else for(let i=0;i<7;i++){
        ctx.fillStyle=ink+'35';ctx.fillRect(u+random()*14-7,v+random()*11-6,2,2);
      }
    }
    branch(x,y,h*.35,0,h<35?3:5);
  }
  tree(95,391,149);tree(635,392,193);tree(673,389,99);
  box(-26,-28,0,420,385,9);
  for(let i=0;i<4;i++)box(49,-63+i*10,i*3,117,44-i*10,3);
  box(18,27,9,325,265,109,shade);
  glass(13,22,10,300,260,108);
  box(158,0,9,86,26,109);
  for(let i=162;i<242;i+=5)line([i,0,10],[i,0,118],2);
  box(314,0,9,36,28,109);
  box(0,143,9,14,160,109);
  for(let i=0;i<5;i++)line([0,143,22+i*18],[0,303,22+i*18]);
  box(0,4,9,10,10,109);
  const z=118+separation;
  box(-8,-12,z,375,328,14);
  glass(19,26,z+14,318,258,97);
  box(260,-12,z+14,107,38,97);
  for(let i=1;i<5;i++)line([260,-12,z+14+i*19],[367,-12,z+14+i*19]);
  box(-8,182,z+14,27,134,97);
  for(let i=185;i<317;i+=6)line([-8,i,z+14],[-8,i,z+111],2);
  for(let i=8;i>=0;i--)box(165+i*9,-5,z+14,3,30,97,shade,ink);
  box(-8,-12,z+14,13,14,97);
  face([[-8,-12,z+14],[165,-12,z+14],[165,-12,z+42],[-8,-12,z+42]],'#87beff55');
  face([[-8,-12,z+14],[-8,182,z+14],[-8,182,z+42],[-8,-12,z+42]],'#87beff55');
  for(let i=0;i<5;i++){
    line([i*33,-12,z+14],[i*33,-12,z+42]);
    line([-8,i*36,z+14],[-8,i*36,z+42]);
  }
  box(-8,-12,z+111+separation*.55,375,328,22);
  box(286,-29,8,92,29,17);
  for(let i=0;i<13;i++)tree(96+i*6,395+i*.4,10+random()*10);
  tree(568,417,72);tree(590,411,49);
}
buttons.forEach(button=>button.onclick=()=>{
  mode=button.dataset.view;
  buttons.forEach(b=>b.setAttribute('aria-pressed',b===button));
  const target=mode==='split'?36:0;
  cancelAnimationFrame(frame);
  function animate(){
    separation+=.18*(target-separation);
    if(Math.abs(target-separation)<.3 || matchMedia('(prefers-reduced-motion:reduce)').matches) separation=target;
    else frame=requestAnimationFrame(animate);
    draw();
  }
  animate();
});
let start;
canvas.onpointerdown=e=>{start=[angle,e.clientX];canvas.setPointerCapture(e.pointerId)};
canvas.onpointermove=e=>{
  if(canvas.hasPointerCapture(e.pointerId)) {
    angle=Math.min(1.19,Math.max(.23,start[0]+(e.clientX-start[1])*.005));
    draw();
  }
};
new MutationObserver(draw).observe(document.documentElement,{attributes:true,attributeFilter:['data-theme']});
matchMedia('(prefers-color-scheme:dark)').addEventListener('change',draw);
draw();
document.querySelector('[data-explode]').onclick = e => {
  e.preventDefault();
  document.querySelector('[data-view=split]').click();
  document.querySelector('.drawing').scrollIntoView({block:'center'});
};
