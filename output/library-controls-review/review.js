const cards=rows=>rows.map(([t,p])=>`<article><h3>${t}</h3><p>${p}</p></article>`).join('')
$('#decisions').innerHTML=cards([
['01 &nbsp; One stable eye','Android landscape gets a crossed eye immediately left of Search. iPhone keeps its circle before Downloads because Search belongs to the glass tabs. An open eye restores shelves in the same slot. Remove the inline text fallback.'],
['02 &nbsp; Quick actions under •••','Use a compact, anchored menu on both platforms. Keep the existing shelf shortcut for discoverability. It calls the same action as the eye. Keep the deeper Filters, Sort and Downloads panels.'],
['03 &nbsp; Independent commands','Outline Filters. Fill Sort with the raised surface and show its key and direction. Keep the heading alongside when it fits. The entire Sort button opens Sort and display.']])
$('#behavior').innerHTML=cards([
['Android landscape · measured layout','At 1280 × 776 dp, the 88 dp rail leaves 1192 dp. The 640 dp Search field starts at x 364. Put the eye at x 304–352 and y 16–64. Downloads and More stay at the end. Constrain field width before moving any target on narrower rail windows. Mirror in RTL. Keep the placeholder, clear action, connectivity badge, retry and panel origin tied to the field.'],
['Parallel and large text','The current reading pane requires ≥840 dp of content, landscape, text scale ≤1.3 and 400 dp left for the grid. It uses 35% after the dock, bounded to 350–420 dp. Keep independent pane scrolling. With bigger text, stack the reading area. Today the bright inline header can replace Search with a source title. In rail layouts keep a single Search field in that row in both states. The rail already selects the source.'],
['iPhone · portrait','The eye already stays in the toolbar at normal size, but changes to a bookmark for restore. Above Large the toolbar and menu lose their binding and fall back to separate local state. Keep one value and one symbol family across type sizes. Preserve iPhone glass, minimize-on-scroll, Library reselection and the native Search tab. Move long offline status below the source when necessary.'],
['Shelf behavior','Remove Continue reading and its shelves as one area. Restore the selected tab and pane offset. At the top, show the restored shelves immediately. Further down, keep the first visible book by ID and offset. Leave query, filters and order intact. Keep focus on the eye with the next action “Show shelves” or “Hide shelves”. Announce “Shelves hidden” or “Shelves shown”. Omit the command without home shelves. Keep selection and Adding to list bars.'],
['Menu geometry and focus','Align the trailing edge 8 units under •••. Prefer 272 wide and 12 minimum safe gutters. Grow for text, wrap summaries, then scroll inside the safe area. Flip above only when that gives more room. For extreme heights use a scrollable accessible dialog. Focus the first enabled action, contain keyboard focus, dismiss on outside tap, Back, Escape or accessibility escape and return to •••. Close before opening another surface.'],
['Action availability','Mirror shelf visibility. Include Sort and display with current key and cover size only while its controller is registered. Android Select needs selectable items. Keep the server long-press tip until first selection. iPhone currently supplies Select unconditionally. Keep Import a file. Omit refresh when absent, disable when unavailable. During refresh retain the ring, say “More options, refreshing the library” and disable “Refreshing library”.'],
['Filters and Sort','Use a 12-unit gap, separate focus stops and 48 dp or 44 pt minimum targets. Announce “Filters, 2 applied” and “Sort and display, Date added, newest first”. Count values, omit zero, keep edit and remove separate. Keep docked Close filters and disabled states. Wrap the heading first, then stack whole buttons. Preserve size, fade, cover proportions and view modes.'],
['Order, motion and contrast','Date added and Last read descend by time. Number of issues descends by count. Pages starts with the shortest. Author, Title and Series ascend. Keep source choices, relevance and the alphabet rail. Locked sequences show Order and a lock with the supplied label. Display-only uses View. Avoid moving the eye. Reduce Motion skips transitions and ambient drift. Reduce Transparency and High Contrast use solid controls and explicit focus outlines.']])
const shot=(os,file)=>gallery+os+'/'+file+'.png'
$('#auditphotos').innerHTML=[
 ['android','walk106-filters-docked','Android · docked Filters','The pale button and range accents are inside the app. The capture cannot identify the active palette. The Android count explicitly uses Material primary.'],
 ['android','home-wide','Android · rail','The rail uses an active source indicator. Retain action for active navigation. Keep jacket art and the reading field.'],
 ['iphone','walk83-iphone2-list-draft','iPhone · New list','An earlier pale Create button next to a lilac add action. Check shared controls separately from the system keyboard.'],
 ['iphone','walk112-2-journal-scrub','iPhone · Journal','The cyan hourly bars and yellow peak belong to Aurora. Keep the scale and time readout. Use action for choosing the period.']
].map(([os,file,name,desc])=>`<article class="photo"><a href="${shot(os,file)}"><img src="${shot(os,file)}" alt="${name}"></a><h3>${name}</h3><p>${desc}</p></article>`).join('')
const palette=k=>palettes.find(t=>t.key===k),css=t=>['background','onBackground','raised','action','onAction','positive','danger','muted','alert','primary'].map(k=>'--'+({background:'bg',onBackground:'ink'}[k]||k)+':'+t[k]).join(';')
const sample=(t,body)=>`<div class="sample ${t.key==='high_contrast'?'hc':''}" style="${css(t)}">${body}</div>`
const controlExample=`<div class="actions"><button tabindex="-1" disabled class="filters">${icon('filter',18)} Filters <b>2</b></button><button tabindex="-1" disabled class="sorting"><span>Sort</span> <strong>Date added</strong>${icon('desc',17)}</button></div>`
const switchRow=`<div class="line"><b>Hide finished</b><span class="switch">${icon('select',16)}</span></div>`
const slider=`<div class="line"><b>Line height</b><strong>1.5</strong></div><div class="slider"></div>`
const failed=`<div class="line"><img alt="" src="${doc}screens/base/covers/3.jpg"><div><b>The Salt Orchard</b><br><small class="bad">! &nbsp;Connection interrupted</small></div><strong>Retry</strong></div>`
$('#examples').innerHTML=['paper','graphite','high_contrast'].map(k=>{const t=palette(k);return sample(t,`<h3>${t.name}</h3>${controlExample}<hr>${switchRow}<hr>${failed}<hr>${slider}<div class="cta">Apply changes</div>`)}).join('')
let active='graphite',paper='Sepia',system='dark'
function paint(){
 const t=palette(active==='system'?system==='dark'?'graphite':'paper':active)
 $('#themes').innerHTML=[{name:'System',key:'system'},...palettes].map(p=>`<button data-theme="${p.key}" aria-pressed="${active===p.key}">${p.name}<span class="tokens">${p.key==='system'?'Device appearance':['primary','action','positive','danger'].map(k=>`<i style="background:${p[k]}" title="${k} ${p[k]}"></i>`).join('')}</span></button>`).join('')
 $('#papers').innerHTML=Object.keys(papers).map(k=>`<button data-paper="${k}" aria-pressed="${paper===k}">${k}</button>`).join('')
 $('#live').innerHTML=sample(t,`<h3>${active==='system'?'System · ':''}${t.name}<span style="color:var(--action)">Aa</span></h3>
 <div class="paper" style="background:${papers[paper][0]};color:${papers[paper][1]}"><span>Chapter three</span>The rain had softened the edges of the harbor. From the steps she could just make out the last ferry.</div>
 <div class="line"><b>Reading settings</b>${icon('close')}</div>${slider}<hr>
 <div class="line"><span>App action</span><strong>${t.action.toUpperCase()}</strong></div>
 <div class="line"><span>Library primary</span><b style="color:var(--primary)">${t.primary}</b></div>
 <div class="cta">Done</div>`)
 $('#paperinfo').innerHTML=`${paper} page ${papers[paper][0]} · ink ${papers[paper][1]}<br>Page and app settings remain independent.`
 if(active==='system')$('#paperinfo').innerHTML+=' <button id="sys" style="text-decoration:underline">Switch day / night</button><br>Preview uses the iPhone pair. Android uses its device palette when available.'
}
$('#lab').onclick=e=>{let b=e.target.closest('button');if(!b)return
 if(b.dataset.theme)active=b.dataset.theme;else if(b.dataset.paper)paper=b.dataset.paper;else if(b.id==='sys')system=system==='dark'?'light':'dark';else return
 paint();$(b.id==='sys'?'#sys':b.dataset.theme?'#themes [aria-pressed=true]':'#papers [aria-pressed=true]').focus({preventScroll:true})}
paint()
$('#plan').innerHTML=[
 ['P0 · Library','Fix the disappearing or changing shelf control, split the commands and replace the quick-action sheet. Test both source types, offline retry, selection, the filter dock and large text first.'],
 ['P1 · Shared controls','Use action and onAction for interaction. Keep primary and onPrimary for identity. Align button, badge, switch, check, range, slider, text field, progress and menu defaults. Preserve native semantics, keyboard input, haptics and gestures.'],
 ['P1 · Reader and lists','Contain jacket-derived light within Continue reading. Decouple reader chrome and preferences from jacket tint, including completion. Check all five papers, both document orientations, list selection, deletion, retry, and translation over selected text.'],
 ['P2 · Secondary screens','Align status, empty and error states across downloads, server sync, Journal and Android updates. Review custom theme patterns and accessibility on hardware. Preserve signed-out recovery, pending edits, reading location, and native OS prompts.']
].map(([a,b])=>`<div><b>${a}</b><p>${b}</p></div>`).join('')
