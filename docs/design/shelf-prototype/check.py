"""Offline smoke checks for generated pages. Run with python3 -I check.py out."""
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import urlsplit
import re
import sys

sys.path.insert(0,str(Path(__file__).resolve().parent))
from bold import ACTIVE, BOOKS, DAYS, FIN, HOURS, NOW, PEAK, TIME, TOTAL

class Audit(HTMLParser):
    def __init__(self, path):
        super().__init__()
        self.ids, self.stack, self.links, self.menu = set(), [], [], set()
        self.path=path
        source=path.read_text(encoding='utf-8')
        self.feed(source)
        self.close()
        assert not self.stack, (path,self.stack)
        for css in re.findall(r'<style>(.*?)</style>',source,re.S):
            assert css.count('{')==css.count('}') and css.count('(')==css.count(')')
            assert '@import' not in css
        self.links.extend(re.findall(r'url\(([^)]+)\)',source))

    def handle_starttag(self, tag, attrs):
        assert tag!='script', self.path
        a=dict(attrs)
        if 'id' in a:
            assert a['id'] not in self.ids,(self.path,a['id'])
            self.ids.add(a['id'])
        for key in ('for','popovertarget'):
            if key in a:
                self.links.append('#'+a[key])
        for key in ('href','src'):
            if key in a:
                self.links.append(a[key])
                if 'header' in self.stack and tag=='a':
                    self.menu.add(a[key].split('#')[0])
        if tag not in ('meta','link','input','br','hr','img'):
            self.stack.append(tag)

    def handle_endtag(self, tag):
        assert self.stack.pop()==tag,(self.path,self.getpos(),tag)

    def handle_startendtag(self, tag, attrs):
        self.handle_starttag(tag,attrs)
        self.handle_endtag(tag)

def luminance(color):
    channels=[int(color[i:i+2],16)/255 for i in [1,3,5]]
    return sum(k*(v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4) for v,k in zip(channels,[.2126,.7152,.0722]))

def contrast(a,b):
    low,high=sorted(map(luminance,(a,b)))
    return (high+.05)/(low+.05)

def audit(root):
    pages={p.name:Audit(p) for p in root.glob('*.html')}
    assert set(pages)=={f'{d}{n}.html' for d in 'ac' for n in (2,3,4)}|{'preview.html'}
    for name,p in pages.items():
        assert pages.keys()<=p.menu,(name,pages.keys()-p.menu)
        for link in p.links:
            u=urlsplit(link)
            assert not u.netloc and not u.scheme and '/' not in u.path,link
            dest=u.path or name
            assert dest in pages or dest=='manrope.ttf' and (root/dest).is_file(),link
            if u.fragment:
                assert u.fragment in pages[dest].ids,(name,link)
    print(len(pages),'pages,',sum(len(p.links) for p in pages.values()),'local references, balanced tags and full header navigation')
    assert set(FIN)=={i for i,b in enumerate(BOOKS) if b[5]==100}
    assert set(NOW)=={i for i,b in enumerate(BOOKS) if 0<b[5]<100}
    assert (TOTAL,ACTIVE,PEAK+1,sum(HOURS[19:23]))==(900,22,20,35)
    assert TIME==[240,180,150,120,90,70,50]
    assert all(DAYS[i][1] for i in range(12,17))
    css=(root/'c2.html').read_text(encoding='utf-8')
    colors=dict(re.findall(r'--(dark|amber|mint|violet|blue|coral):(#[0-9a-f]{6})',css))
    pairs=[(b[2],b[3]) for b in BOOKS]+[(b[4],'#171921') for b in BOOKS]
    pairs+=[(colors['dark'],colors[k]) for k in ['amber','mint','violet','blue','coral']]
    pairs+=[('#245448','#f7f8ff'),('#358370','#ffffff'),('#282c36','#babecb')]
    print('Lowest sampled solid contrast',round(min(contrast(a,b) for a,b in pairs),2))
    for a,b in pairs:
        assert contrast(a,b)>=4.5,(a,b,contrast(a,b))

if __name__=='__main__':
    audit(Path(sys.argv[1]))
