"""Reference photos from Wikimedia Commons, slowly and politely. Photos go to a scratch folder and are never committed.
python refs.py list "<Category>" ...            file names and sub-categories
python refs.py get <folder> <width> "<File name.jpg>" ...   downloads, prints focal length in pixels at that width when the EXIF data has it
python refs.py photo <folder> <width> "<File name.jpg>" ...   the picture only: one request instead of two when the site limits us
"""
import fcntl, hashlib, html, os, re, sys, tempfile, time, urllib.error, urllib.parse, urllib.request

SENSOR = {'Canon EOS': 22.3, 'NIKON D': 23.5, 'ILCE-6': 23.5, 'PENTAX K': 23.5}   # crop-sensor width in mm; full frame: check the model yourself


# Wikimedia asks automated clients to name a contact (https://foundation.wikimedia.org/wiki/Policy:User-Agent_policy).
# The owner agreed to the public project page (23 Dec 2026): this address only, no mail address or name.
AGENT = 'carkit-reference-fetch/1.1 (https://github.com/joeygd2-hue/patrol-rider)'
GAP = 6   # seconds between two requests, shared by every copy of this script on the machine
QUEUE = os.path.join(tempfile.gettempdir(), 'carkit-refs.lock')


def fetch(url, tries=8):
    """One request at a time for the whole machine; after a 'too many requests' answer everybody waits."""
    for k in range(tries):
        with open(QUEUE, 'a+') as q:
            fcntl.flock(q, fcntl.LOCK_EX); time.sleep(max(0., min(GAP, os.path.getmtime(QUEUE) + GAP - time.time())))
            try: return urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': AGENT}), timeout=40).read()
            except urllib.error.HTTPError as e:
                if e.code != 429: raise
                time.sleep(max(int(e.headers.get('retry-after') or 0), 20 * (k + 1)))
            finally: os.utime(QUEUE)
    raise SystemExit('still rate limited: ' + url)


def listing(name):
    h = fetch('https://commons.wikimedia.org/wiki/Category:' + urllib.parse.quote(name.replace(' ', '_'))).decode(); u = lambda t: urllib.parse.unquote(html.unescape(t))
    files = [u(t) for t in dict.fromkeys(re.findall(r'href="/wiki/File:([^"]+\.(?:jpe?g|JPE?G))"', h))]; subs = [u(t) for t in dict.fromkeys(re.findall(r'href="/wiki/Category:([^"#]+)"', h))]
    print('##', name, len(files), '\n  ', ' ; '.join(files[:120]), '\n   sub:', ' ; '.join(subs[:30]))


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
    if sys.argv[1] == 'list':
        for n in sys.argv[2:]:
            try: listing(n)
            except urllib.error.HTTPError as e: print('##', n, e.code)
            time.sleep(2)
    else:
        for n in sys.argv[4:]:
            try: get(sys.argv[2], int(sys.argv[3]), n, sys.argv[1] != 'photo')
            except urllib.error.HTTPError as e: print('FAILED', n, e.code)
