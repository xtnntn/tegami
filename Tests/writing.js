finish();
await document.fonts.ready;
await window.menuAction('write');
$('fresh').click();
const body=$('draft');
if(view!=='new'||!getComputedStyle(body).textIndent.includes('each-line'))throw Error('paragraph CSS');
$('greeting').value='小川：';
$('opening').value='你好。';
$('wish').value='祝好';
$('signature').value='阿澄';
$('date').value='十二月二十五日';
body.focus();
const paragraphs=[
 '上次说的那棵树，我今天又去看了。',
 '我带了相机，走到桥上才发现，前两天为了把照片拷出来，我把存储卡留在电脑里了。',
 ''
];
for(const [i,line] of paragraphs.entries()){
 if(i)document.execCommand('insertLineBreak');
 if(line)document.execCommand('insertText',false,line)
}
if(body.value!==paragraphs.join('\n'))throw Error('extra whitespace or lost breaks');
document.execCommand('undo');
if(body.value===paragraphs.join('\n'))throw Error('undo');
document.execCommand('redo');
if(body.value!==paragraphs.join('\n'))throw Error('redo');
window.composed=0;
for(const event of ['compositionstart','compositionend'])body.addEventListener(event,()=>window.composed++);
await window.flushDraft();
return 'new sheet, line breaks, undo, redo, ready for native input';
