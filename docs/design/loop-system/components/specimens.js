// These specimens use the same renderers and handlers as the screen flows.
views.actionsKit=()=>sheet('Actions',bookLabel(5,'33% read · EPUB')+
 menuLink('list','Add to list',()=>membership([5]))+
 menuLink('download','Downloads',()=>scenes.downloads())+
 act('Remove from device',()=>ask('Remove this download?','The book stays in your library.','Remove',()=>{paint();toast('Removed · preview')}),'linkY danger')+
 band('Unavailable')+act('Sync offline',null,'minor'),primary('Continue reading',()=>openReader(5))+act('Book details',()=>detail(5),'minor'))
views.choicesKit=o=>sheet('Selections',
 seg(['Books','Comics'],o.format||'Books',v=>{o.format=v;paint()})+
 chooseSetting(o,'layout','Layout',['Auto','Single','Spread'])+
 band('Genres')+['Mystery','Fantasy','Historical'].map(t=>check(t,o.genres.includes(t),()=>flip(o.genres,t))).join('')+
 toggle('Keep downloaded',o,'keep','For offline reading'),primary('Done',pop))
views.inputsKit=o=>sheet('List details',field('List name',o,'label','Weekend reading')+
 area('Description',o,'about','Why these books belong together')+
 field('Title',o,'q','Filter by title','search',true)+
 [5,3,9].filter(i=>normalize(B(i).title).includes(normalize(o.q||''))).map(i=>check(B(i).title,o.ids.includes(i),()=>flip(o.ids,i),B(i).author,cover(i))).join(''),
 primary('Save changes',()=>toast(o.label?.trim()?'Saved · preview':'Enter a list name')))
views.iconsKit=()=>sheet('Icon library','<div class="iconsKit">'+Object.keys(icons).map(k=>act(I(k,24)+'<small>'+k+'</small>',()=>toast(k+' · 24 × 24'))).join('')+'</div>')
for(const name of ['actionsKit','choicesKit','inputsKit','iconsKit']){
 scenes[name]=()=>push(name,{genres:['Mystery'],ids:[5],keep:true})
}
