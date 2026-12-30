"""Run from the repository root after both builds. Read only the static site."""
from pathlib import Path
from urllib.parse import urljoin, urlsplit, unquote
from hashlib import sha256
from collections import defaultdict
import json, re
from bs4 import BeautifulSoup
from PIL import Image

run = Path(__file__).resolve().parent
root = Path('docs/build/1')
doc = root.parent/'.documenter'
src = Path('docs/tutorials')
read = lambda p: p.read_text(encoding='utf8')
digest = lambda p: sha256(p.read_bytes()).hexdigest()
def save(name, rows):
    (run/name).write_text(''.join('\t'.join(map(str,row))+'\n' for row in rows),encoding='utf8')

nav = re.findall(r'"([^"]+)" => "([^"]+)"', read(Path('docs/make.jl')).split('devbranch =')[0])
titles = {k: (z,read(src/(k+'.jl')).splitlines()[1][6:]) for z,k in nav}
assert len(titles)==len(nav)==59
assert set(titles)=={f.relative_to(src).with_suffix('').as_posix() for f in src.rglob('*.jl')}
assert all(read(src/(k+'.jl')).startswith('# # '+z+'\n#en # ') for z,k in nav)
old = json.loads(read(run/'pages-before.json'))
pages = {}
errors = []
def check(ok, *context):
    if not ok: errors.append(context)
order = ['generated/'+k+'.html' for k in titles]
for lang in ('','en/'):
    prior = {k[len(lang):] for k in old if k.startswith(lang+'generated/')}
    assert len(prior)==57 and set(order)-prior=={'generated/guide/axes/blocks.html','generated/guide/axes/gaps.html'}
    for folder,ext in [(root,'html'),(doc,'md')]:
        paths = {f.relative_to(folder/lang).with_suffix('.html').as_posix() for f in (folder/lang/'generated').rglob('*.'+ext)}
        assert paths==set(order), paths.symmetric_difference(order)
    for k in ['index.html',*order,'api.html']:
        pages[lang+k] = BeautifulSoup(read(root/(lang+k)),'lxml')
print('57 retained + 2 new per language, 122 pages including both home and reference pages')
ids = {k:{t['id'] for t in h.select('[id]')} for k,h in pages.items()}
assets=defaultdict(list)
for f in (doc/'generated').rglob('*'):
    if f.suffix in ('.png','.svg'):
        assets[digest(f)].append(f.relative_to(doc).as_posix())
        if f.suffix=='.png':
            with Image.open(f) as im:
                im.load()
                assert min(im.size)>0
links=[('page','element','url','resolved','result')]
pictures=[('page','src','alt','sha256','Documenter')]
api=[]
images={}
used=set()
pagers=[]
def resolve(k, url):
    u=urlsplit(urljoin('http://localhost/'+k,url))
    path=unquote(u.path).lstrip('/')
    if path.endswith('/') or not path: path+='index.html'
    if not Path(path).suffix: path+='.html'
    return path,unquote(u.fragment)
for k,h in pages.items():
    en=k.startswith('en/')
    lang='en/' if en else ''
    local=k[len(lang):]
    article=h.select_one('main') or h.select_one('.VPHome') or h
    images[k]=[]
    for a in h.select('a[href]'):
        url=a['href']
        if url.startswith(('http:', 'https:', 'mailto:', 'tel:', '//','data:')): continue
        path,frag=resolve(k,url)
        ok=(root/path).is_file() and (not frag or frag in ids.get(path,set()))
        if a.find_parent(['main']) or a.find_parent(class_=['gallery','home-example','start-plots']):
            ok=ok and en==path.startswith('en/')
        links.append((k,'a',url,path,'PASS' if ok else 'FAIL'))
        check(ok,'link',k,url,path)
    for img in article.select('img[src]'):
        url=img['src']
        alt=img.get('alt','').strip()
        path,_=resolve(k,url)
        f=root/path
        if not f.is_file():
            check(False,'image',k,url[:100]);continue
        sha=digest(f)
        ok=bool(alt) and (sha in assets or f.name=='logo.png')
        links.append((k,'img',url,path,'PASS' if ok else 'FAIL'))
        check(ok,'alt or resource',k,url,alt)
        if sha in assets: used.add(sha)
        pictures.append((k,url,alt,sha,' '.join(assets.get(sha,[]))))
        images[k].append(sha)
    if local in order:
        n=order.index(local)
        expected = [lang+(['index.html']+order)[n],lang+(order+['api.html'])[n+1]]
        actual = [resolve(k,t['href'])[0] for t in h.select('a.pager-link')]
        pagers.append((k,*actual))
        check(actual==expected,'pager',k,actual,expected)
        key=local[10:-5]
        title=titles[key][int(en)]
        check(h.title.text.split(' | ')[0]==title,'title',k,h.title.text,title)
        side=[resolve(k,t['href'])[0] for t in h.select('.VPSidebar a[href]')]
        check(side==[lang+v for v in ['index.html',*order,'api.html']],'sidebar',k,len(side))
        check(not re.search(r'#(?:en | hide|md )',article.get_text()),'unprocessed marker',k)
    if local=='api.html':
        links_here=[resolve(k,t['href']) for t in article.select('table a[href]')]
        for name in 'rowblocks colblocks matrixblocks blockanchor LevelGaps rowgaps colgaps gapat gapvars MatrixLayout matrixplot matrixgrid! Where axisvars updatemeta! notifymeta! cellat'.split():
            anchors=[x for x in ids[k] if x.split('-Tuple')[0]=='MatrixMakie.'+name]
            ok=bool(anchors) and any((k,id_) in links_here for id_ in anchors)
            check(ok,'API',k,name,anchors)
            api.append((k,name,*anchors,ok))
        for name in ('blockmask','blockvisible','rowgap','colgap'):
            check(name in article.select_one('table').text,'keyword',k,name)
    for page,selector,count in [('index.html','.gallery a',6),('generated/guide.html','.start-plots a',4),('generated/guide/axes.html','.start-plots a',10),('generated/cases.html','.start-plots a',6),('generated/cases/layout.html','.start-plots a',4)]:
        if local==page:
            cards=h.select(selector)
            check(len(cards)==count,'cards',k,len(cards))
            if page=='generated/guide/axes.html':
                check([resolve(k,t['href'])[0] for t in cards]==[lang+v for v in order if v.startswith('generated/guide/axes/')],'card order',k)
for k in ['index.html',*order,'api.html']:
    check(images[k]==images['en/'+k],'locale images',k)
save('links.tsv',links)
save('assets.tsv',pictures)
save('pagers.tsv',pagers)
save('api.tsv',api)
save('site-errors.tsv',errors)
print('Links/images',len(links)-1,'image references',len(pictures)-1,'distinct used',len(used),'Documenter resources',sum(map(len,assets.values())))
print('Unreferenced', [x for key in assets.keys()-used for x in assets[key]])
print('Errors',len(errors))
for err in errors[:15]: print(str(err)[:280])
assert not errors
print('PASS')
