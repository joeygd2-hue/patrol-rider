"""Reference photos from Wikimedia Commons, slowly and politely. Photos go to a scratch folder and are never committed.
python refs.py find "<words>" ...               file names from the site's search interface (limited harder than the pages: prefer list)
python refs.py list "<Category>" ...            file names and sub-categories
python refs.py get <folder> <width> "<File name.jpg>" ...   downloads, prints focal length in pixels at that width when the EXIF data has it
python refs.py photo <folder> <width> "<File name.jpg>" ...   the picture only: one request instead of two when the site limits us
"""
import fcntl, gzip, hashlib, html, json, os, re, sys, tempfile, time, urllib.error, urllib.parse, urllib.request

SENSOR = {'Canon EOS': 22.3, 'NIKON D': 23.5, 'ILCE-6': 23.5, 'PENTAX K': 23.5}   # crop-sensor width in mm; full frame: check the model yourself


# Rules: https://wikitech.wikimedia.org/wiki/Robot_policy (one request at a time, standard widths 330 500 960 1280 1920, wait as long as a 429 says).
# Wikimedia asks automated clients to name a contact (https://foundation.wikimedia.org/wiki/Policy:User-Agent_policy).
# The owner agreed to the public project page (23 Dec 2026): this address only, no mail address or name.
AGENT = 'carkit-reference-bot/1.1 (https://github.com/joeygd2-hue/patrol-rider)'
GAP = 10   # seconds between two requests, shared by every copy of this script on the machine
QUEUE = os.path.join(tempfile.gettempdir(), 'carkit-refs.lock')


def fetch(url, tries=8):
    """One request at a time for the whole machine; after a 'too many requests' answer everybody waits."""
    for k in range(tries):
        with open(QUEUE, 'a+') as q:
            fcntl.flock(q, fcntl.LOCK_EX); time.sleep(max(0., min(GAP, os.path.getmtime(QUEUE) + GAP - time.time())))
            try:
                with urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': AGENT, 'Accept-Encoding': 'gzip'}), timeout=40) as r:
                    data = r.read(); return gzip.decompress(data) if r.headers.get('content-encoding') == 'gzip' else data
            except urllib.error.HTTPError as e:
                if e.code != 429: raise
                wait = max(int(e.headers.get('retry-after') or 0), 20 * (k + 1)); why = re.sub(r'<[^>]+>|\s+', ' ', e.read(3000).decode(errors='replace'))[-300:]; print(f'waiting {wait} s, the site says {e.headers.get("retry-after")}: {why}', file=sys.stderr, flush=True); time.sleep(wait)
            finally: os.utime(QUEUE)
    raise SystemExit('still rate limited: ' + url)


def listing(name):
    h = fetch('https://commons.wikimedia.org/wiki/Category:' + urllib.parse.quote(name.replace(' ', '_'))).decode(); u = lambda t: urllib.parse.unquote(html.unescape(t))
    files = [u(t) for t in dict.fromkeys(re.findall(r'href="/wiki/File:([^"]+\.(?:jpe?g|JPE?G))"', h))]; subs = [u(t) for t in dict.fromkeys(re.findall(r'href="/wiki/Category:([^"#]+)"', h))]
    print('##', name, len(files), '\n  ', ' ; '.join(files[:120]), '\n   sub:', ' ; '.join(subs[:30]))


def find(words):
    q = urllib.parse.urlencode(dict(action='query', list='search', srnamespace=6, srlimit=40, srsearch=words + ' filetype:bitmap', format='json'))
    a = json.loads(fetch('https://commons.wikimedia.org/w/api.php?' + q))
    print('##', words, '\n  ', ' ; '.join(h['title'][5:].replace(' ', '_') for h in a['query']['search']) if 'query' in a else a)


def get(folder, width, name, info=True):
    t = name.replace(' ', '_'); m = hashlib.md5(t.encode()).hexdigest(); q = urllib.parse.quote(t); p = os.path.join(folder, m[:6] + '.jpg'); os.makedirs(folder, exist_ok=True)
    if not os.path.exists(p) or not os.path.getsize(p): data = fetch(f'https://upload.wikimedia.org/wikipedia/commons/thumb/{m[0]}/{m[:2]}/{q}/{width}px-{q}'); open(p, 'wb').write(data); time.sleep(2)
    if not info: print(p, t, flush=True); return
    x = re.sub(r'\s+', ' ', html.unescape(re.sub(r'<[^>]+>', ' ', fetch('https://commons.wikimedia.org/wiki/File:' + q).decode()))); f = re.search(r'Lens focal length ([\d.,]+) mm', x); c = re.search(r'Camera model (.{0,30})', x); o = re.search(r'([\d,]{4,6}) × ([\d,]{4,6}) pixels', x)
    info = f'{p} {t} | {c.group(1) if c else "?"} | {f.group(1) if f else "?"} mm | original {o.group(0) if o else "?"}'
    s = next((v for k, v in SENSOR.items() if c and k in c.group(1)), None)
    if s and f and o: info += f' | focal about {float(f.group(1).replace(",", ".")) / s * 6000 * width / int(o.group(1).replace(",", "")):.0f} px if the sensor is 6000 px wide'
    print(info, flush=True)


if __name__ == '__main__':
    if sys.argv[1] == 'find':
        for n in sys.argv[2:]: find(n)
    elif sys.argv[1] == 'list':
        for n in sys.argv[2:]:
            try: listing(n)
            except urllib.error.HTTPError as e: print('##', n, e.code)
            time.sleep(2)
    else:
        for n in sys.argv[4:]:
            try: get(sys.argv[2], int(sys.argv[3]), n, sys.argv[1] != 'photo')
            except urllib.error.HTTPError as e: print('FAILED', n, e.code)
