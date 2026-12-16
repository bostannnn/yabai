Object.assign(icons,{
 minusY:'M5 12H19',
 pauseY:'M8 6v12M16 6v12',
 stopY:'M7 7h10v10H7Z',
 restartY:'M4 10a8 8 0 1 1 1 7M4 4v6h6',
 eyeY:'M2 12Q12 -3 22 12Q12 27 2 12ZM15 12a3 3 0 1 1-6 0 3 3 0 0 1 6 0',
 hiddenY:'M3 3l18 18M5 8l-3 4q6 9 14 6M9 5Q17 2 22 12l-3 4',
 serverY:'M4 4h16v6H4zM4 14h16v6H4zM7 7h.5M7 17h.5',
 importY:'M5 10v10h14V10M12 2v13M8 11l4 4 4-4',
 syncY:'M3 10a9 9 0 0 1 16-4l2 3M21 4v5h-5M21 14a9 9 0 0 1-16 4l-2-3M3 20v-5h5',
 quoteY:'M5 9h5v5H5V9q0-4 4-4M14 9h5v5h-5V9q0-4 4-4',
 exitY:'M8 4h12v16H8M3 12h11m-4-4 4 4-4 4'
})
function bookLabel(i,caption){
 return '<div class="bookLabel">'+cover(i)+'<div><b>'+esc(B(i).title)+'</b><small>'+esc(caption)+'</small></div></div>'
}
function smallSource(s){return s==='Local'?'localY':s==='Kavita'?'layerY':'stacksY'}
function sourceMark(s){return '<span aria-hidden="true" class="sourceMark" data-source="'+s+'">'+I(smallSource(s),25)+'</span>'}
function menuLink(symbol,t,fn,sub='',end=I('right',16),cls=''){
 return row(t,fn,sub,end,'<span class="menuIcon">'+I(symbol,20)+'</span>','menuLink '+cls)
}
