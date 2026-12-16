"""Server-rendered pages (no framework, no external assets). All user text goes through esc()."""
import json
from html import escape as esc

CSS = """
*{box-sizing:border-box}
html{background:#050607;color:#f2f5f7;font:18px/1.45 system-ui,-apple-system,"Segoe UI",Roboto,"Helvetica Neue",Arial,sans-serif;
-webkit-text-size-adjust:100%}
body{margin:0 auto;max-width:34rem;padding:2rem 1.25rem 4rem}
h1{font-size:2.1rem;line-height:1.1;margin:0 0 .4rem;letter-spacing:-.02em}
h1 b{color:#33ccff}
h2{font-size:1.1rem;margin:2.2rem 0 .6rem;color:#8a96a0;text-transform:uppercase;letter-spacing:.08em;font-weight:600}
p{margin:.5rem 0 1rem;color:#c3ccd3}
a{color:#33ccff}
.btn,button{display:block;width:100%;min-height:3.6rem;padding:.9rem 1rem;border:0;border-radius:1rem;background:#33ccff;
color:#031017;font:inherit;font-size:1.25rem;font-weight:700;text-align:center;cursor:pointer;text-decoration:none}
button.alt{background:#14191d;color:#f2f5f7;min-height:2.6rem;font-size:1rem;font-weight:600;padding:.5rem 1rem}
button.danger{background:#ff5a5f;color:#1a0204}
input[type=text]{width:100%;min-height:4.4rem;border:2px solid #25303a;border-radius:1rem;background:#0c1013;color:#fff;
font:700 2.2rem ui-monospace,"SF Mono",Menlo,Consolas,monospace;text-align:center;letter-spacing:.35em;text-transform:uppercase;
margin:1rem 0}
input[type=text]:focus{outline:0;border-color:#33ccff}
input[type=file]{display:none}
#drop{border:2px dashed #2b3943;border-radius:1rem;padding:1rem;margin:1rem 0}
#drop.over{border-color:#33ccff}
.note{background:#0c1a21;border:1px solid #1d4a5c;border-radius:1rem;padding:1rem 1.1rem;margin:1.2rem 0}
.note p{color:#f2f5f7;margin:0}
.note p+p,.note p+form,.note div+p{margin-top:.8rem}
.err{background:#240c0e;border:1px solid #6b2328;border-radius:1rem;padding:.9rem 1.1rem;margin:1rem 0;color:#ffb3b6}
ul{list-style:none;margin:0;padding:0}
li{display:flex;align-items:center;gap:.8rem;padding:.9rem 0;border-bottom:1px solid #1a2229}
li div{flex:1;min-width:0}
li strong{display:block;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
li small{color:#8a96a0}
li form{margin:0}li button{width:auto}
details{margin-top:2.2rem;color:#8a96a0}
summary{cursor:pointer;padding:.6rem 0}
footer{margin-top:3rem;font-size:.9rem;color:#6d7882}
.ok{color:#33ccff;font-weight:700}
[hidden]{display:none!important}
#edgecode{font:700 2.2rem ui-monospace,"SF Mono",Menlo,Consolas,monospace;letter-spacing:.35em;color:#33ccff;margin:.4rem 0 .8rem}
#busy{position:fixed;inset:0;z-index:10;display:flex;flex-direction:column;align-items:center;justify-content:center;
gap:1.4rem;background:rgba(5,6,7,.82);-webkit-backdrop-filter:blur(3px);backdrop-filter:blur(3px);touch-action:none}
#busy .spin{width:4.5rem;height:4.5rem;border-radius:50%;border:.5rem solid #1d2a33;border-top-color:#33ccff;
animation:spin .9s linear infinite}
#busy p{margin:0;font-size:1.3rem;font-weight:700;color:#f2f5f7}
@keyframes spin{to{transform:rotate(360deg)}}
@media (prefers-reduced-motion:reduce){#busy .spin{animation-duration:2.4s}}
#msg{min-height:1.4rem;color:#8a96a0;margin:0}
"""

USED_MSG = ("This code has already been used, so your Edge is connected. It updates by itself within 5 minutes. "
            "To manage routes, open this site in the browser you used before.")

JS_CODE = """
const $=id=>document.getElementById(id);
function frag(){
  const H=location.hash.slice(1).toUpperCase();
  if(!H)return;
  history.replaceState(null,'',location.pathname+location.search);
  if(/^[2-9A-HJKMNP-Z]{6}$/.test(H)&&!OWN.includes(H)){
    $('edge').hidden=false;$('edgecode').textContent=H;
    if($('code')){$('code').value=H;$('code').hidden=$('ask').hidden=true}   // the box above already shows the code
    if($('code2'))$('code2').value=H;
  }
}
frag();addEventListener('hashchange',frag);
"""

JS_UPLOAD = """
const f=$('file'),d=$('drop'),m=$('msg'),busy=$('busy');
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
['dragenter','dragover'].forEach(e=>d.addEventListener(e,ev=>{ev.preventDefault();d.classList.add('over')}));
['dragleave','drop'].forEach(e=>d.addEventListener(e,ev=>{ev.preventDefault();d.classList.remove('over')}));
d.addEventListener('drop',ev=>up(ev.dataTransfer.files[0]));
"""


def page(nonce, body, script="", title="Edge Unfucked"):
    js = '<script nonce="%s">%s</script>' % (nonce, script) if script else ""
    return ('<!doctype html><html lang="en"><head><meta charset="utf-8">'
            '<meta name="viewport" content="width=device-width,initial-scale=1">'
            '<meta name="color-scheme" content="dark"><meta name="theme-color" content="#050607">'
            '<title>%s</title><style nonce="%s">%s</style></head><body>%s%s</body></html>'
            % (esc(title), nonce, CSS, body, js))


HEAD = '<h1>Edge <b>Unfucked</b></h1>'
FOOT = '<footer><a href="/privacy">Privacy</a> &middot; 0.3.0<middot; 0.4.0</footer>'


EDGE_NOTE = ('<div class="note" id="edge" hidden><p><b>Connect this Edge</b></p><div id="edgecode"></div>'
             '<p><small>Check that it matches the code on your Edge.</small></p>%s</div>')


def pair_page(nonce, error=""):
    err = '<div class="err">%s</div>' % esc(error) if error else ""
    body = (HEAD + err + EDGE_NOTE % "" +
            '<p id="ask">Enter the code shown on your Edge.</p>'
            '<form method="post" action="/pair"><input type="text" id="code" name="code" maxlength="6" minlength="6" required '
            'autocomplete="off" autocapitalize="characters" autocorrect="off" spellcheck="false" inputmode="text" '
            'placeholder="ABC234" aria-label="Pairing code"><button type="submit">Connect</button></form>'
            "<h2>Why is this needed?</h2>"
            "<p>Garmin doesn't give apps the elevation profile of your route. Upload the same route here and we'll send the "
            "profile to your Edge. No account needed.</p>" + FOOT)
    return page(nonce, body, script="const OWN=[];" + JS_CODE)


def routes_page(nonce, routes, connected=False, uploaded=False, own=()):
    top = ""
    if connected:
        top = '<p class="ok">Connected. If your Edge still shows the QR code, just tap Done.</p>'
    if uploaded:
        top = ('<div class="note"><p>Your route will usually show up on your Edge within 5 minutes. Keep your phone nearby.</p>'
               '<p><small>Garmin lets apps check for new data only once every 5 minutes.</small></p>'
               '<p>Start the same route on your Edge.</p></div>')
    items = "".join(
        '<li><div><strong>%s</strong><small>%.1f km &middot; %d m up%s</small></div>'
        '<form method="post" action="/routes/%s/delete"><button class="alt" type="submit">Delete</button></form></li>'
        % (esc(r["name"]), r["len"] / 1000.0, r["asc"],
           (" &middot; surface: %s" % esc(r["surface_status"])) if r.get("surface_status") else "", esc(r["id"]))
        for r in routes)
    lst = ("<h2>Your routes</h2><ul>%s</ul>" % items) if routes else "<p>No routes yet. Add a GPX file.</p>"
    switch = EDGE_NOTE % ('<p>This browser is connected to another Edge. Switch to this one?</p>'
                          '<form method="post" action="/pair"><input type="hidden" name="code" id="code2">'
                          '<button type="submit">Switch to this Edge</button></form>')
    body = (HEAD + switch + top +
            '<div id="drop"><label class="btn" for="file">Choose GPX file</label>'
            '<input type="file" id="file" accept=".gpx,application/gpx+xml,application/octet-stream,text/xml">'
            '<p id="msg" role="status"></p></div>' +
            '<div id="busy" hidden role="alertdialog" aria-modal="true" aria-live="assertive" aria-label="Uploading route">'
            '<div class="spin"></div><p>Uploading route&hellip;</p></div>' + lst +
            '<details><summary>Delete everything</summary><p>Removes all your routes and disconnects every browser. '
            'This cannot be undone.</p><form method="post" action="/delete-all"><button class="danger" type="submit">'
            'Yes, delete everything</button></form>'
            '<form method="post" action="/logout"><p></p><button class="alt" type="submit">Disconnect this browser</button>'
            '</form></details>' + FOOT)
    return page(nonce, body, script="const OWN=%s;" % json.dumps(sorted(own)) + JS_CODE + JS_UPLOAD)


def privacy_page(nonce):
    body = (HEAD + "<h2>Privacy</h2>"
            "<p>This service stores only what is needed to show your routes on your Edge: the name you give a route (or its "
            "file name), and a computed summary of it (length, climbing, elevation shape, and a rough 49-point outline of "
            "the path). The GPX file itself is never stored.</p>"
            "<p>Your Edge and your browser are tied together by a pairing code, with no account, e-mail or password. "
            "Tokens are stored only as hashes. Anyone with the token on your Edge or the cookie in your browser can see "
            "your routes.</p>"
            "<p>Routes are deleted after 30 days, and a device not seen for 90 days is removed. You can delete everything "
            "yourself on the start page at any time.</p>"
            "<p>There are no accounts, no analytics, no ads and no third-party requests from your browser. This app uses IP addresses only in "
            "memory, for rate limiting; the hosting provider (Railway) may keep its own request logs. Route outlines can reveal where you live: do not upload routes you "
            "would not want a server operator to see.</p>"
            "<p>To show the road surface of a route, the coordinates of its outline (nothing else: no name, no elevation, "
            "no account data) are sent to public OpenStreetMap services run by FOSSGIS (the Valhalla map-matching server, "
            "and the Overpass API as a fallback), which may keep their own request logs.</p>"
            '<p><a href="/">Back</a></p>' + FOOT)
    return page(nonce, body, title="Privacy - Edge Unfucked")
