finish();
await document.fonts.ready;
const route=$('outgoing');
if(route.dataset.state!=='已送达'||getComputedStyle(document.querySelector('.letterPosition')).opacity!=='0'
 ||route.getAnimations({subtree:true}).some(a=>a.effect.getTiming().iterations===Infinity)){
 throw Error('delivered route still moving')
}
return 'delivered, no motion or receipt';
