"""Small, self-contained book jackets. The same artwork is used at every size."""
from html import escape
from random import Random

# Title lines, byline, cloth, foil, chart ink, progress, format, genre
BOOKS = [
    (['The Lantern','Keepers'], 'Oona Fitch', '#132954','#ffebbc','#88b5ff',100,'EPUB','Fantasy'),
    (['Moths of','Lisbon'], 'Paulo Serra','#282025','#ffdb95','#f8c662',100,'EPUB','Mystery'),
    (['The Salt','Orchard'], 'Ines Marlow','#154637','#fcf1c0','#71dcac',100,'EPUB','Literary'),
    (['Дом у','реки'], 'Илья Горский','#802930','#ffead6','#ff8276',62,'EPUB','Literary'),
    (['Glass','Meridian'], 'J. R. Okafor','#37215d','#ffe2d4','#bf9cff',33,'EPUB','Fantasy'),
    (['Star','Courier #2'], 'M. Aster','#0b3e50','#ffedb6','#58d9ee',100,'CBZ','Comics'),
    (['Paper','Cranes'], 'Hana Moriya','#f5e5ce','#8a2528','#ffab89',8,'PDF','Art'),
    (['Quiet','Engines'], 'Neil Voss','#e5b343','#202032','#ffe184',0,'PDF','Science'),
    (['A Field Guide','to Fog'], 'Mae Blake','#b6c4ca','#132a40','#b5d8f6',0,'EPUB','Nature'),
    (['Северный','ветер'], 'Елена Мир','#182851','#dbf3ee','#a7d6ef',0,'EPUB','Fiction'),
    (['The Glass','Hours'], 'Jacinta Hill','#a34b29','#fff1ce','#ffbd77',0,'EPUB','Mystery'),
    (['Night','Ferry'], 'Ken Lowe','#111a2e','#ffd9a8','#fead66',0,'CBZ','Comics'),
    (['Saltwater','Psalms'], 'Rae Moore','#215664','#fff0e2','#87e7ed',0,'EPUB','Poetry'),
    (['Orchard','of Bones'], 'Liv Reed','#421931','#ffe1b9','#ffaac1',0,'EPUB','Horror'),
]
def title(i):
    return ' '.join(BOOKS[i][0])

def art(i):
    lines, author, bg, fg, accent, *_ = BOOKS[i]
    r = Random(i)
    stars = ''.join(f'<circle cx="{r.randrange(14,230)}" cy="{r.randrange(12,303)}" r="{r.choice([.6,.9,1.4])}"/>' for _ in range(90))
    shapes = f'<g opacity=".55">{stars}</g>'
    if i in (0,3,8,9,11,12):
        # Night sky, headlands and reflections
        shapes += f'<circle cx="{163 if i==0 else 96}" cy="163" r="{36 if i==0 else 58}" fill="{fg}"/>'
        for j in range(4):
            y = 200 + j*14
            shapes += f'<path fill="url(#ink{i})" d="M0 {y} '+ ' '.join(f'L{x} {y+r.randint(-28,14)}' for x in range(0,261,20))+' V360H0Z" opacity=".8"/>'
        shapes += f'<path fill="{bg}" d="M0 235h240v125H0z"/>'
        shapes += ''.join(f'<rect x="{r.randrange(-12,236)}" y="{r.randrange(240,302)}" width="{r.randrange(4,38)}" height="1.4" opacity="{r.random()*.7:.2f}"/>' for _ in range(65))
        if i==0:
            shapes += '''<path fill="#ffe698" opacity=".55" d="M87 169 0 147v44zM104 169l136-25v51z"/>
            <path fill="#091632" d="M0 239l31-11 20 2 36-19 31 16 20 1 25 19H0z"/>
            <path d="M78 228l9-52h16l8 52z"/><path fill="#17264b" d="M79 159l16-13 16 13zM79 177h32v5H79zM92 186h5v9h-5z"/>
            <path fill="#ffcf73" stroke="#14203a" stroke-width="3" d="M85 160h20v16H85z"/>'''
        elif i==3:
            shapes += '<path d="M60 221v-38l28-22 28 22v38z" fill="#331827"/><path d="M85 201h10v13H85z"/>'
        elif i==11:
            shapes += '<path d="M33 223h154l-18 17H50zM62 205h83v14H62zM77 186h20v16H77z"/>'
    elif i in (1,2,13):
        shapes += '<g fill="none" stroke="currentColor"><circle cx="120" cy="202" r="89"/><circle cx="120" cy="202" r="83" stroke-dasharray="2 6" stroke-width="3"/></g>'
        for flip in (1,-1):
            shapes += f'<g transform="translate(120 203) scale({flip} 1)">'
            if i==1:
                shapes += '''<path d="M0-15Q40-75 102-63Q93-3 42 1Q85 22 40 77Q2 53 0 7Z" fill="url(#ink1)"/>
                <path d="M4-4L83-51 49-9ZM5 8L44 14 36 58Z" fill="#3a2925"/>
                <circle cx="50" cy="-27" r="9"/><circle cx="25" cy="23" r="7"/>
                <path stroke="currentColor" fill="none" stroke-width="2" d="M0-5Q3-39 24-47"/>'''
            else:
                shapes += '<path stroke="currentColor" stroke-width="3" fill="none" d="M0 71Q4-8 66-44M0 25Q39 34 71 3M0 15L0-69"/>'
                for x,y,a in [(6,-14,0),(33,-31,30),(48,7,67),(21,30,129),(68,-34,73),(60,14,124),(10,-52,42)]:
                    shapes+=f'<path fill="url(#ink{i})" transform="translate({x} {y}) rotate({a})" d="M0 0Q-16-30 0-43Q22-24 0 0"/>'
                shapes+='<circle cx="36" cy="-4" r="13" fill="#f3a452"/><circle cx="17" cy="-42" r="8"/>'
            shapes+='</g>'
        if i==1:
            shapes+='<ellipse cx="120" cy="200" rx="6" ry="37"/>'
    elif i==6:
        shapes+='<path d="M10 158l87 24 96-76-40 95 71-36-14 40-4-22-75 78z"/><path fill="#e55642" d="M25 285l77-103 40 36z"/>'
    elif i==5:
        shapes+='<circle cx="110" cy="204" r="72" fill="#ff754d"/><path d="M-5 300L181 141l-23 74-23-18zM41 280l80-76-17 26z"/><path fill="#143244" d="M132 190l39-38-22 44z"/>'
    else:
        shapes+=f'<circle cx="120" cy="208" r="70" fill="url(#ink{i})"/>'
        shapes+='<g stroke="currentColor" fill="none" stroke-width="1.6">'+''.join(f'<ellipse cx="120" cy="208" rx="{26 if i==4 else 60}" ry="103" transform="rotate({a} 120 208)"/>' for a in range(0,180,12))+'</g>'
        shapes+='<path d="M120 144l7 54 37 10-37 7-7 56-7-56-37-7 37-10z"/>'
    font = "Manrope, sans-serif" if i in (4,5,7,9) else "Georgia, serif"
    words = ''.join(f'<text x="122" y="{54+j*39}" font-size="{min(40,345//len(line))}" font-weight="{800 if i in (5,7,9) else 500}">{escape(line)}</text>' for j,line in enumerate(lines))
    return f'''<linearGradient id="ink{i}" x2=".32" y2="1"><stop stop-color="{accent}"/><stop offset="1" stop-color="{bg}"/></linearGradient>
    <symbol id="j{i}" viewBox="0 0 240 360"><rect width="240" height="360" fill="{bg}"/>
    <g fill="{fg}" color="{fg}">{shapes}
      <g text-anchor="middle" font-family="{font}">{words}
        <text x="122" y="334" font-family="Manrope,sans-serif" letter-spacing="2" font-size="14" font-weight="700">{escape(author.upper())}</text>
      </g>
    </g><rect width="240" height="360" fill="url(#binding)"/></symbol>'''

DEFS = '''<svg width="0" height="0" aria-hidden="true" style="position:absolute"><defs>
<linearGradient id="binding"><stop stop-opacity=".42"/><stop offset=".025" stop-color="white" stop-opacity=".18"/><stop offset=".05" stop-opacity=".2"/><stop offset=".09" stop-opacity="0"/><stop offset=".98" stop-color="white" stop-opacity=".04"/><stop offset="1" stop-opacity=".3"/></linearGradient>
''' + ''.join(art(i) for i in range(len(BOOKS))) + '</defs></svg>'

def cover(i, decorative=True):
    label = 'aria-hidden="true"' if decorative else f'role="img" aria-label="{escape(title(i))}"'
    return f'<svg class="cover" {label} viewBox="0 0 240 360"><use href="#j{i}"/></svg>'
