// node screens.cjs IN.json OUTDIR [BACKDROP] : draws what tests/play/screens.luau wrote, with the real letters, and says which words don't fit.
// needs playwright, IMG=images.json (id: file) and FONT=dotgothic16.woff2
const{chromium}=require('playwright'),fs=require('fs');const[,,inp,out,bg]=process.argv;const D=JSON.parse(fs.readFileSync(inp));const IMG=JSON.parse(fs.readFileSync(process.env.IMG));
const uri=(f,t)=>`data:${t||(f.endsWith('jpg')?'image/jpeg':'image/png')};base64,${fs.readFileSync(f).toString('base64')}`;
const cal=(s,o)=>s===0?`${o}px`:`calc(${s*100}% + ${o}px)`,col=(c,a)=>`rgba(${c.map(x=>Math.round(x*255))},${a})`,esc=s=>s.replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/\n/g,'<br>');
const seen={};const pic=(id,tint)=>{if(!IMG[id])return'';const u=uri(IMG[id]);return u};
function node(n,inlist,z){
 if(['UICorner','UIStroke','UIListLayout','UISizeConstraint','UIScale','UIPadding'].includes(n.kind))return'';
 const k=Array.isArray(n.kids)?n.kids:[],r=k.find(x=>x.round),l=k.find(x=>x.line),g=k.find(x=>x.kind=='UIListLayout'),w=k.find(x=>x.grow),p=k.find(x=>x.inset);let st='box-sizing:border-box;';
 if(n.board)st+=`position:absolute;left:50%;top:46%;width:${n.board[0]}px;height:${n.board[1]}px;transform:translate(-50%,-50%);`;
 else if(n.pos){
  const s=w?w.grow:1;if(inlist)st+=`position:relative;flex:none;order:${n.order};`;
  else st+=`position:absolute;left:${cal(n.pos[0],n.pos[1])};top:${cal(n.pos[2],n.pos[3])};transform-origin:${n.anchor[0]*100}% ${n.anchor[1]*100}%;transform:translate(${-n.anchor[0]*100}%,${-n.anchor[1]*100}%) rotate(${n.turn||0}deg) scale(${s});`;
  const ay=n.auto=='Y',ax=n.auto=='X';st+=(ax?`min-width:${n.size[1]}px;`:`width:${cal(n.size[0],n.size[1])};`)+(ay?`min-height:${n.size[3]}px;`:`height:${cal(n.size[2],n.size[3])};`);
  st+=`background:${col(n.back,1-n.clear)};z-index:${n.z};`;if(r)st+=`border-radius:${r.round[0]>0?'999px':r.round[1]+'px'};`;if(l)st+=`box-shadow:0 0 0 ${l.line[4]}px ${col(l.line.slice(0,3),1-l.line[3])};`;if(n.clip)st+='overflow:hidden;';if(p)st+=`padding:0 ${p.inset[1]}px 0 ${p.inset[0]}px;`;
 }else st+='position:absolute;inset:0;';
 let t='';
 if(n.text!==undefined&&n.text!==''){const dot=String(n.font)=='115505072169205',hand=/Marker/.test(n.font);const X={Left:'flex-start',Center:'center',Right:'flex-end'}[n.ax],Y={Top:'flex-start',Center:'center',Bottom:'flex-end'}[n.ay];const px=dot?n.big/1.448:n.big*.72;
  const inl=p?`left:${p.inset[0]}px;right:${p.inset[1]}px;top:0;bottom:0`:'inset:0';
  t=`<div class="t" data-cut="${n.cut}" data-t="${esc(n.text).replace(/"/g,'')}" style="${n.auto=='Y'||n.auto=='X'?'position:relative;height:100%':'position:absolute;'+inl};display:flex;justify-content:${X};align-items:${Y};color:${col(n.color,1-n.ink)};font:400 ${px}px ${dot?'Dot':hand?'"Permanent Marker","Comic Neue",cursive':'sans-serif'};line-height:${dot?1.448:1.2};text-align:${n.ax.toLowerCase()};white-space:${n.wrap?'normal':'nowrap'};${n.edge<1?'text-shadow:1px 0 rgba(0,0,0,.45),-1px 0 rgba(0,0,0,.45),0 1px rgba(0,0,0,.45),0 -1px rgba(0,0,0,.45);':''}"><span>${esc(n.text)}</span></div>`}
 if(n.image&&IMG[n.image]){const u=uri(IMG[n.image]),fit={Fit:'contain',Crop:'cover',Stretch:'100% 100%',Tile:'cover'}[n.fit];const white=n.tint.every(c=>c>.99);
  t+=white?`<div style="position:absolute;inset:0;background:url(${u}) center/${fit} no-repeat;opacity:${1-n.fade};${n.fit=='Crop'?'image-rendering:auto':''}"></div>`:`<div style="position:absolute;inset:0;background:${col(n.tint,1)};opacity:${1-n.fade};-webkit-mask:url(${u}) center/${fit} no-repeat"></div>`}
 const inner=k.map(x=>node(x,!!g)).join('');
 return`<div data-n="${n.name}" ${n.clip?'data-clip="1"':''} style="${st}">${t}${g?`<div style="display:flex;flex-direction:column;gap:${g.gap}px;width:100%;position:relative">${inner}</div>`:inner}</div>`}
(async()=>{const b=await chromium.launch();const{w,h}=D;const p=await b.newPage({viewport:{width:w,height:h},deviceScaleFactor:w<700?2:1.25});let wrong=0;
 for(const s of D.shots){await p.setContent(`<style>@font-face{font-family:Dot;src:url(${uri(process.env.FONT,'font/woff2')})}</style><body style="margin:0;${bg?`background:url(${uri(bg)}) center/cover`:'background:#4a4530'};position:relative;width:${w}px;height:${h}px;overflow:hidden">${s.guis.map((g,i)=>`<div style="position:absolute;inset:0;z-index:${i};pointer-events:none;isolation:isolate">${node(g,false)}</div>`).join('')}</body>`);
  await p.evaluate(()=>document.fonts.ready);
  const bad=await p.evaluate(()=>{const o=[];for(const t of document.querySelectorAll('.t')){const a=t.parentElement.getBoundingClientRect(),q=t.firstElementChild.getBoundingClientRect();if(a.width<1)continue;if(q.width>a.width+1.5||q.height>a.height+4)o.push(`"${t.dataset.t}" ${Math.round(q.width)}x${Math.round(q.height)} in ${Math.round(a.width)}x${Math.round(a.height)}`+(t.dataset.cut=='AtEnd'?' (cut off)':''));
    if(!t.closest('[data-clip]')&&(q.left<-1||q.right>innerWidth+1||q.top<-1||q.bottom>innerHeight+1))o.push(`"${t.dataset.t}" off the screen`)}return o});
  for(const x of bad){wrong++;console.log('WRONG',`${w}x${h}`,s.name,x)}
  await p.screenshot({path:`${out}/${s.name}_${w}x${h}.png`})}
 await b.close();console.log(`${w}x${h}: ${D.shots.length} screens, ${wrong} words that don't fit`)})()
