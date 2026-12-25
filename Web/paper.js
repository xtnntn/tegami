function restore(v){
 const saved=drafts[draftKey(v)];
 current=saved?.current??0;
 fields.forEach((field,i)=>field.value=saved?.values[i]??'');
 fitLines();
 focusField(fields[current],saved?.scroll??0,saved)
}
function focusField(d,y,saved){
 const start=saved?.start??d.selectionStart,end=saved?.end??d.selectionEnd;
 const direction=saved?.direction??d.selectionDirection;
 d.focus({preventScroll:true});
 d.setSelectionRange(start,end,direction);
 paper.scrollTop=y;
 // Some browsers scroll to the caret one frame after focus.
 requestAnimationFrame(()=>{
  if(document.activeElement===d&&d.selectionStart===start&&d.selectionEnd===end)paper.scrollTop=y
 })
}
// Work in full line boxes so wrapped paragraphs and all later fields stay on the rules.
function fitLines(){
 if(!editing()||!paper.clientHeight)return;
 const row=parseFloat(getComputedStyle($('draft')).lineHeight);
 const y=paper.scrollTop;
 const base=Math.max(3,Math.floor(paper.clientHeight/row)-fields.length+1);
 for(const field of [$('opening'),$('draft'),$('wish')]){
  field.style.height=row+'px';
  const natural=Math.ceil((field.scrollHeight-1)/row);
  const count=Math.max(field===$('draft')?base:1,natural);
  field.style.height=count*row+'px';
  field.scrollTop=0
 }
 paper.scrollTop=y
}
const observer=new ResizeObserver(fitLines);observer.observe(paper);
document.fonts.ready.then(()=>{fitLines();redrawMarks()});
fields.forEach((field,i)=>{
 field.addEventListener('focus',()=>{current=i});
 field.addEventListener('keydown',e=>{
  if(e.isComposing||e.keyCode===229||e.key!=='Enter'||e.shiftKey||field.id==='draft')return;
  e.preventDefault();(fields[i+1]||$('save')).focus()
 });
 field.addEventListener('input',()=>{
  if(field.tagName!=='TEXTAREA')return;
  fitLines();
  // Follow the insertion point without pulling the whole sheet to its end.
  const pre=field.value.slice(0,field.selectionEnd);
  const mirror=field.cloneNode(false);
  mirror.removeAttribute('id');
  mirror.style.cssText='position:absolute;visibility:hidden;top:0;left:0;height:0;pointer-events:none;min-height:0;width:'+field.clientWidth+'px;text-indent:'+getComputedStyle(field).textIndent;
  mirror.tabIndex=-1;mirror.value=pre;paper.append(mirror);
  const edge=field.getBoundingClientRect().top-paper.getBoundingClientRect().top+mirror.scrollHeight;
  mirror.remove();
  const row=parseFloat(getComputedStyle(field).lineHeight);
  if(edge>paper.clientHeight)paper.scrollTop+=edge-paper.clientHeight;
  if(edge<row)paper.scrollTop+=edge-row
 })
});
redrawMarks();
