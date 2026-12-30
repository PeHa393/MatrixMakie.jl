"""Exercise only the locally built site, in a temporary headless Edge profile."""
from pathlib import Path
from urllib.request import urlopen
from urllib.parse import unquote
from tempfile import TemporaryDirectory
import base64, json, subprocess, sys, time
import websocket

run = Path(__file__).resolve().parent
out = run.parent/'figure'/run.name/'review'/sys.argv[1]
out.mkdir(exist_ok=False)
base = 'http://127.0.0.1:4173'
exe = r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
def wait(f, seconds=7):
    end=time.monotonic()+seconds
    while time.monotonic()<end:
        v=f()
        if v: return v
        time.sleep(.08)
    raise TimeoutError(str(f))
seq=0
def call(method,**params):
    global seq
    seq+=1
    ws.send(json.dumps(dict(id=seq,method=method,params=params)))
    while True:
        m=json.loads(ws.recv())
        if m.get('id')==seq:
            if 'error' in m: raise ValueError(m)
            return m['result']
def js(expr):
    r=call('Runtime.evaluate',expression=expr,returnByValue=True,awaitPromise=True)
    if 'exceptionDetails' in r: raise ValueError(r.get('result'))
    return r['result'].get('value')
def ready(path):
    wait(lambda: js('location.pathname')==path and js('document.readyState==="complete" && !!document.querySelector(".VPContent")'))
    time.sleep(.18)
    js("document.fonts.ready.then(()=>true)")
def goto(path):
    call('Page.navigate',url=base+path)
    ready(path)
def click(selector,path):
    wait(lambda: js(f'!!document.querySelector({json.dumps(selector)})'))
    js(f'document.querySelector({json.dumps(selector)}).click()')
    ready(path)
    print('click',selector,unquote(js('location.pathname+location.hash')))
def shot(label,selector=None):
    if selector:
        key=json.dumps(selector)
        wait(lambda: js(f'!!document.querySelector({key})'))
        js(f'document.querySelector({key}).scrollIntoView({{block:"center",behavior:"instant"}})')
        time.sleep(.35)
        js(f'document.querySelector({key}).scrollIntoView({{block:"center",behavior:"instant"}})')
    time.sleep(.15)
    state=js('''[location.pathname, innerWidth,innerHeight,document.documentElement.scrollWidth,
        [...document.querySelectorAll(".start-plots a, .gallery a")].filter(x=>x.getBoundingClientRect().right>innerWidth+1 || x.getBoundingClientRect().left < -1).length,
        [...document.images].filter(x=>x.complete && !x.naturalWidth).length]''')
    print(label,state)
    if state[1]!=width or state[3]>width+1 or state[4] or state[5]: failures.append((label,state))
    data=call('Page.captureScreenshot',format='png')['data']
    (out/f'{locale}-{width}-{label}.png').write_bytes(base64.b64decode(data))
def img(name): return f'main img[src*="/{name}."]'
def search(query):
    goto(lang)
    js("document.querySelector('.VPNavBarSearch button').click()")
    wait(lambda:js("!!document.querySelector('#localsearch-input')"))
    js("document.querySelector('#localsearch-input').focus()")
    call('Input.insertText',text=query)
    time.sleep(.65)
    results=js("[...document.querySelectorAll('a.result')].map(x=>[x.pathname,x.hash,x.querySelector('.titles').innerText])")
    print('results',query,unquote(json.dumps(results,ensure_ascii=False))[:1500])
    shot('search-'+query)
    target='blocks' if query in ('blockmask','分块','blocks') else 'gaps'
    idx=next((i for i,r in enumerate(results) if '/axes/'+target+'.html' in r[0]),None)
    if idx is None: idx=next((i for i,r in enumerate(results) if r[0]==lang+'api.html'),None)
    if idx is None:
        failures.append(('search',locale,query))
        return
    js(f"document.querySelectorAll('a.result')[{idx}].click()")
    ready(results[idx][0])
    wait(lambda:js('!location.hash || !!document.getElementById(decodeURIComponent(location.hash.slice(1)))'))
    print('landed',query,unquote(js('location.pathname+location.hash')))
    assert results[idx][0].startswith(lang)
    if results[idx][0]==lang+'generated/guide/axes/'+target+'.html':
        example='blocks' if target=='blocks' else 'trees'
        click('main a[href*="layout/'+example+'.html"]',lang+'generated/cases/layout/'+example+'.html')
failures=[]
with TemporaryDirectory(ignore_cleanup_errors=True) as profile:
    proc=subprocess.Popen([exe,'--headless=new','--no-first-run','--no-default-browser-check','--disable-background-networking',
        '--disable-sync','--disable-extensions','--remote-debugging-port=0','--user-data-dir='+profile,'about:blank'],
        stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,creationflags=subprocess.CREATE_NO_WINDOW)
    try:
        portfile=Path(profile)/'DevToolsActivePort'
        wait(portfile.exists,15)
        port=int(portfile.read_text().splitlines()[0])
        tabs=json.load(urlopen(f'http://127.0.0.1:{port}/json/list'))
        ws=websocket.create_connection(next(t['webSocketDebuggerUrl'] for t in tabs if t['type']=='page'),suppress_origin=True,timeout=20)
        print(call('Browser.getVersion')['product'])
        for width,height in [(1440,1000),(390,844)]:
            call('Emulation.setDeviceMetricsOverride',width=width,height=height,deviceScaleFactor=1,mobile=False)
            for locale,lang in [('zh','/'),('en','/en/')]:
                guide=lang+'generated/guide'
                axes=guide+'/axes'
                cases=lang+'generated/cases/layout/'
                goto(lang)
                shot('home-tree','.gallery a[href*="trees.html"]')
                click('.gallery a[href*="trees.html"]',cases+'trees.html')
                wait(lambda:js('!!location.hash && !!document.getElementById(decodeURIComponent(location.hash.slice(1)))'))
                shot('tree-detail',img('tree-blocks'))
                click('main a[href*="axes/gaps.html"]',axes+'/gaps.html')
                shot('gaps',img('gap-levels'))
                click('.VPNavBarTranslations a',('/en/' if locale=='zh' else '/')+'generated/guide/axes/gaps.html')
                goto(lang)
                click('.VPHero a[href*="/generated/guide"]',guide+'.html')
                shot('guide-index','.start-plots')
                click('.start-plots a[href*="/axes.html"]',axes+'.html')
                shot('axes-cards','.start-plots a[href*="/blocks.html"]')
                click('.start-plots a[href*="/blocks.html"]',axes+'/blocks.html')
                shot('blocks',img('block-indices'))
                shot('block-groups',img('block-groups'))
                click('main a[href*="layout/blocks.html"]',cases+'blocks.html')
                shot('family',img('within'))
                click('main a[href*="annotations.html"]',cases+'annotations.html')
                shot('road-counts',img('road-counts'))
                goto(axes+'.html')
                click('.start-plots a[href*="/gaps.html"]',axes+'/gaps.html')
                shot('gap-update',img('gap-campus'))
                click('main a[href*="marginals.html"]',axes+'/marginals.html')
                shot('marginals',img('marginals-gaps'))
                click('a.pager-link.next',axes+'/updates.html')
                shot('updates','main table')
                click('main a[href*="api.html#MatrixMakie.updatemeta"]',lang+'api.html')
                shot('api-links','main table')
                click('main table a[href*="axes/layout.html"]',axes+'/layout.html')
                shot('weights',img('layout-equal'))
                if width==1440:
                    for query in ['blockmask','LevelGaps','gapat','gapvars']+(['分块','间隙'] if locale=='zh' else ['blocks','gaps']):
                        search(query)
    finally:
        if 'ws' in globals():
            ws.send(json.dumps(dict(id=seq+1,method='Browser.close')))
            ws.close()
        try: proc.wait(timeout=6)
        except subprocess.TimeoutExpired: proc.terminate()
print('failures',failures)
assert not failures
print('PASS')
