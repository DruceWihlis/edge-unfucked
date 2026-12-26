"""Server-rendered pages (no framework, fonts self-hosted). All user text goes through esc()."""
import json
from html import escape as esc

VERSION = "0.8.0"
FONTS = {"Barlow-Bold.woff2": "font/woff2", "BarlowCondensed-Bold.woff2": "font/woff2", "OFL.txt": "text/plain; charset=utf-8"}

CSS = """
@font-face{font-family:B;src:url(/fonts/Barlow-Bold.woff2) format("woff2");font-display:swap}
@font-face{font-family:C;src:url(/fonts/BarlowCondensed-Bold.woff2) format("woff2");font-display:swap}
*{box-sizing:border-box;margin:0}
html{background:#000;color:#fff;font:18px/1.3 B,system-ui,-apple-system,"Segoe UI",Roboto,Arial,sans-serif;-webkit-text-size-adjust:100%}
html.over{box-shadow:inset 0 0 0 3px #33ccff}
body{max-width:26rem;min-height:100dvh;margin:0 auto;display:flex;flex-direction:column;align-items:center;text-align:center;
padding:max(34px,env(safe-area-inset-top)) max(24px,env(safe-area-inset-right)) max(14px,env(safe-area-inset-bottom)) max(24px,env(safe-area-inset-left))}
main{flex:1;width:100%;display:flex;flex-direction:column;align-items:center}
section{flex:1;width:100%;display:flex;flex-direction:column;align-items:center}
.mid{position:relative;margin:auto 0;width:100%;display:flex;flex-direction:column;align-items:center}
h1{font:27px/1 C;letter-spacing:.09em;margin-bottom:34px}
h1 i{font-style:normal;color:#33ccff}
a{color:inherit}
:focus-visible{outline:3px solid #fff;outline-offset:3px}
.l{font-size:21px;color:#e6e6e6}
.t{font-size:30px;color:#e6e6e6;margin-bottom:12px}
.s{font-size:17px;color:#8c8c8c;line-height:1.42}
.err,.act.z #msg{position:absolute;top:100%;left:0;right:0;margin:18px 0 0;font-size:17px;color:#ff5a50;line-height:1.35;text-wrap:balance}   /* under the button, out of the flow: nothing moves */
.bad .note{visibility:hidden}
.code{font:min(104px,26vw)/1 C;letter-spacing:.03em;margin:14px 0 30px}
.btn,button.btn{display:flex;align-items:center;justify-content:center;width:100%;min-height:68px;border:0;border-radius:16px;
background:#33ccff;color:#000;font:25px/1 B;text-decoration:none;cursor:pointer}
.btn.g{background:#262626;color:#fff}.btn.r{background:#ff3b30}.btn.off{background:#262626;color:#777}
form{width:100%}
.gap{height:14px}
.cb{position:relative;width:100%;margin-bottom:26px}
.cb input{display:block;width:100%;height:82px;border:2px solid #333;border-radius:12px;background:#141414;color:#fff;
font:54px/78px C;letter-spacing:.2em;text-indent:.2em;text-align:center;text-transform:uppercase}
.bx{display:none;gap:8px}
.bx div{flex:1;height:82px;border-radius:12px;background:#141414;border:2px solid #333;font:min(54px,14vw)/78px C}
.bx div.on{border-color:#33ccff}
.js .bx{display:flex}
.js .cb input{position:absolute;inset:0;opacity:0;caret-color:transparent}
.li{width:100%;text-align:left;margin-top:18px}
.li>div{display:flex;align-items:center;min-height:92px;border-bottom:2px solid #1c1c1c}
.li p{flex:1;min-width:0}
.li b{display:block;font-size:24px;line-height:1.15;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.li span{display:block;margin-top:6px;font-size:18px;color:#8c8c8c}
.li span i{font-style:normal;margin-left:16px}
.li form{width:auto}
.li button{width:48px;height:60px;border:0;background:none;color:#8c8c8c;font:34px/1 B;text-align:right;cursor:pointer}
.act{margin-top:auto;width:100%;padding-top:24px}
.act .s{min-height:1.4rem;margin-bottom:8px}
.act #msg{color:#ff5a50}.act.z #msg{min-height:0}
.after{margin-top:34px}.after .s{margin-top:8px}
.f{display:flex;justify-content:center;flex-wrap:wrap;margin-top:12px;font-size:15px}
.f form{width:auto}
.m{margin-bottom:20px}.m2{margin-bottom:22px}.m3{margin-bottom:30px}.m4{margin-bottom:34px}.note{margin-bottom:26px}
.act.z{position:relative;margin:0;padding:0}
.f a,.f button{display:flex;align-items:center;min-height:44px;padding:0 10px;border:0;background:none;color:#8c8c8c;font:inherit;
text-decoration:none;cursor:pointer}
.vh{position:absolute;width:1px;height:1px;opacity:0;overflow:hidden}
.vh:focus-visible+label{outline:3px solid #fff;outline-offset:3px}
.doc{text-align:left;width:100%}
.doc h2{font-size:30px;color:#e6e6e6;margin-bottom:14px;text-align:center}
.doc p{font-size:17px;line-height:1.5;color:#c4c4c4;margin-bottom:14px}
.doc .s{text-align:center}
@media (max-width:340px){.s,.err{font-size:15px}}
[hidden]{display:none!important}
#busy{position:fixed;inset:0;z-index:10;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:22px;
background:rgba(0,0,0,.85);touch-action:none}
#busy div{width:72px;height:72px;border-radius:50%;border:8px solid #262626;border-top-color:#33ccff;animation:spin .9s linear infinite}
#busy p{font-size:22px}
@keyframes spin{to{transform:rotate(360deg)}}
@media (prefers-reduced-motion:reduce){#busy div{animation-duration:2.4s}}
"""

USED_MSG = ("This code has already been used, so your Edge is connected. It updates by itself within 5 minutes. "
            "To manage routes, open this site in the browser you used before.")
BAD_MSG = "That code is not valid or has expired. Check your Edge for a current one."

JS_CODE = """
const $=id=>document.getElementById(id);
function frag(){
  const H=location.hash.slice(1).toUpperCase();
  if(!H)return;
  history.replaceState(null,'',location.pathname+location.search);
  if(/^[2-9A-HJKMNP-Z]{6}$/.test(H)&&!OWN.includes(H)){
    $('edge').hidden=false;$('edgecode').textContent=H;$('code2').value=H;
    $('other').hidden=true;
  }
}
frag();addEventListener('hashchange',frag);
if($('cancel'))$('cancel').addEventListener('click',()=>{$('edge').hidden=true;$('other').hidden=false});
"""

JS_PAIR = """
const cb=$('cb'),c=$('code'),bx=[...cb.querySelectorAll('.bx div')],go=$('go');
document.documentElement.classList.add('js');
function upd(){
  const v=c.value=c.value.toUpperCase().replace(/[^2-9A-HJKMNP-Z]/g,'').slice(0,6),f=document.activeElement===c;
  bx.forEach((b,i)=>{b.textContent=v[i]||'';b.classList.toggle('on',f&&i===Math.min(v.length,5))});
  go.classList.toggle('off',v.length<6);
}
['input','focus','blur'].forEach(e=>c.addEventListener(e,upd));upd();
"""

JS_UPLOAD = """
const f=$('file'),m=$('msg'),busy=$('busy'),de=document.documentElement;
async function up(file){
  if(!file||!busy.hidden)return;
  m.textContent='';busy.hidden=false;document.body.style.overflow='hidden';
  let ok=false;
  try{ok=await send(file)}finally{if(!ok){busy.hidden=true;document.body.style.overflow='';f.value=''}}   // on success the page navigates: keep the overlay
}
async function send(file){
  const name=file.name.replace(/\\.gpx$/i,'');
  try{
    const r=await fetch('/routes?name='+encodeURIComponent(name),{method:'POST',body:file,credentials:'same-origin',
      headers:{'Content-Type':'application/octet-stream'}});
    if(r.ok){location.href='/?uploaded=1';return true}
    const t=await r.text();m.textContent=r.status===413?'That file is too large (5 MB max).':t||'Upload failed.';
  }catch(e){m.textContent='Upload failed. Check your connection.'}
}
f.addEventListener('change',()=>up(f.files[0]));
['dragenter','dragover'].forEach(e=>addEventListener(e,ev=>{ev.preventDefault();de.classList.add('over')}));
['dragleave','drop'].forEach(e=>addEventListener(e,ev=>{ev.preventDefault();de.classList.remove('over')}));
addEventListener('drop',ev=>up(ev.dataTransfer.files[0]));
"""


def page(nonce, body, script="", title="Edge Unfucked"):
    js = '<script nonce="%s">%s</script>' % (nonce, script) if script else ""
    pre = "".join('<link rel="preload" href="/fonts/%s" as="font" type="font/woff2" crossorigin>' % f
                  for f in ("Barlow-Bold.woff2", "BarlowCondensed-Bold.woff2"))
    return ('<!doctype html><html lang="en"><head><meta charset="utf-8">'
            '<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">'
            '<meta name="color-scheme" content="dark"><meta name="theme-color" content="#000000">%s'
            '<title>%s</title><style nonce="%s">%s</style></head><body>%s%s</body></html>'
            % (pre, esc(title), nonce, CSS, body, js))


HEAD = '<h1>EDGE <i>UNFUCKED</i></h1>'


def foot(disconnect=False, delete_all=False):
    return ('<nav class="f"><a href="/privacy">Privacy</a>%s%s</nav>' % (
        '<form method="post" action="/logout"><button type="submit">Disconnect</button></form>' if disconnect else "",
        '<a href="/delete-all">Delete all</a>' if delete_all else ""))


def edge_screen(extra, button, tail=""):
    """The "same code on your Edge?" screen; the code is filled in by the hash script."""
    return ('<section id="edge" hidden><div class="mid">%s<div class="l">Same code on your Edge?</div>'
            '<div class="code" id="edgecode"></div><form method="post" action="/pair"><input type="hidden" name="code" id="code2">'
            '<button class="btn" type="submit">%s</button></form>%s</div></section>' % (extra, button, tail))


def pair_page(nonce, error=""):
    err = '<div class="err" role="alert">%s</div>' % esc(error) if error else ""
    body = (HEAD + ("<main class=\"bad\">" if error else "<main>") + edge_screen("", "Connect") +
            '<section id="other"><div class="mid"><div class="l m">Enter the code from your Edge</div>'
            '<form method="post" action="/pair"><div class="cb" id="cb"><div class="bx" aria-hidden="true">%s</div>'
            '<input type="text" id="code" name="code" maxlength="6" minlength="6" required autofocus autocomplete="off" '
            'autocapitalize="characters" autocorrect="off" spellcheck="false" inputmode="text" placeholder="ABC234" '
            'aria-label="Pairing code"></div><button class="btn" id="go" type="submit">Connect</button></form>%s</div></section>'
            % ("<div></div>" * 6, err) +
            '<p class="s note">Your route&rsquo;s elevation, climbs and surface<br>on your Edge. No account.</p></main>' + foot())
    return page(nonce, body, script="const OWN=[];" + JS_CODE + JS_PAIR)


def routes_page(nonce, routes, uploaded=False, own=()):
    other = ""
    act = ('<div class="act"><p class="s" id="msg" role="status"></p><input class="vh" type="file" id="file" '
           'accept=".gpx,application/gpx+xml,application/octet-stream,text/xml"><label class="btn" for="file">%s</label></div>')
    if routes:
        items = "".join(
            '<div><p><b>%s</b><span>%.1f km<i>%d m</i></span></p><form method="post" action="/routes/%s/delete">'
            '<button type="submit" aria-label="Delete %s">&times;</button></form></div>'
            % (esc(r["name"]), r["len"] / 1000.0, r["asc"], esc(r["id"]), esc(r["name"])) for r in routes)
        after = ('<div class="after"><div class="l">Now start it on your Edge</div><p class="s">It shows up within 5 minutes.<br>'
                 'Keep your phone nearby.</p></div>') if uploaded else ""
        other = '<div class="li">%s</div>%s%s' % (items, after, act % "Add GPX")
        f = foot(True, True)
    else:
        other = ('<div class="mid"><div class="t">Add your GPX</div><p class="s m3">The same route you ride on the Edge</p>%s</div>'
                 % (act % "Choose file").replace('class="act"', 'class="act z"'))
        f = foot(True)
    switch = edge_screen('<p class="s m2">This browser is connected to another Edge.</p>', "Switch to this Edge",
                         '<div class="gap"></div><button class="btn g" type="button" id="cancel">Cancel</button>')
    body = (HEAD + "<main>" + switch + '<section id="other">%s</section></main>' % other +
            '<div id="busy" hidden role="alertdialog" aria-modal="true" aria-live="assertive" aria-label="Uploading route">'
            '<div></div><p>Uploading route&hellip;</p></div>' + f)
    return page(nonce, body, script="const OWN=%s;" % json.dumps(sorted(own)) + JS_CODE + JS_UPLOAD)


def delete_page(nonce, n):
    what = ("%d route%s will be gone and this" % (n, "" if n == 1 else "s")) if n else "This"
    body = (HEAD + '<main><section><div class="mid"><div class="t">Delete everything?</div><p class="s m4">'
            '%s Edge<br>will be disconnected. No undo.</p><a class="btn g" href="/">Keep</a><div class="gap"></div>'
            '<form method="post" action="/delete-all"><button class="btn r" type="submit">Delete</button></form></div></section></main>'
            % what + foot(True))
    return page(nonce, body, title="Delete everything - Edge Unfucked")


def privacy_page(nonce):
    body = (HEAD + '<main><div class="doc"><h2>Privacy</h2>'
            "<p>This service stores only what is needed to show your routes on your Edge: the name you give a route (or its "
            "file name), and a computed summary of it (length, climbing, elevation shape, climbs, and a rough 49-point outline of "
            "the path). The GPX file itself is never stored.</p>"
            "<p>Your Edge and your browser are tied together by a pairing code, with no account, e-mail or password. "
            "Tokens are stored only as hashes. Anyone with the token on your Edge or the cookie in your browser can see "
            "your routes.</p>"
            "<p>Routes are deleted after 30 days, and a device not seen for 90 days is removed. You can delete everything "
            "yourself at any time with Delete all, under your route list.</p>"
            "<p>There are no accounts, no analytics, no ads and no third-party requests from your browser. This app uses IP addresses only in "
            "memory, for rate limiting; the hosting provider (Railway) may keep its own request logs. Route outlines can reveal where you live: do not upload routes you "
            "would not want a server operator to see.</p>"
            "<p>To show the road surface of a route, the coordinates of its outline (nothing else: no name, no elevation, "
            "no account data) are sent to public OpenStreetMap services run by FOSSGIS (the Valhalla map-matching server, "
            "and the Overpass API as a fallback), which may keep their own request logs.</p>"
            "<p>For the rain forecast the Edge fields send your approximate position (about 1 km) through your phone to "
            "Open-Meteo (open-meteo.com), not to this server. Weather data by Open-Meteo.com (CC BY 4.0).</p>"
            '<p class="s">Version %s</p></div></main><div class="act"><a class="btn g" href="/">Back</a></div>' % VERSION)
    return page(nonce, body, title="Privacy - Edge Unfucked")
