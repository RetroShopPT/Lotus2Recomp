#!/usr/bin/env python3
"""Deterministic, escaped Markdown subset for the bundled offline manual."""
import hashlib
import html
import pathlib
import re
import sys

INLINE = re.compile(r'(`[^`\n]+`|\*\*[^*\n]+\*\*|https://[^\s<>]+)')
def inline(text):
    out, start = [], 0
    for token in INLINE.finditer(text):
        out.append(html.escape(text[start:token.start()]))
        v = token.group()
        if v.startswith('`'):
            out.append('<code>'+html.escape(v[1:-1])+'</code>')
        elif v.startswith('**'):
            out.append('<strong>'+html.escape(v[2:-2])+'</strong>')
        else:
            url = v.rstrip('.,;)')
            out.append('<a href="'+html.escape(url, quote=True)+'">'+html.escape(url)+'</a>'+html.escape(v[len(url):]))
        start = token.end()
    out.append(html.escape(text[start:]))
    return ''.join(out)

STYLE = '''
:root{color-scheme:light dark;--paper:#f8faf8;--ink:#172b28;--muted:#4e625d;--rule:#d8e2de;--accent:#17513b;--panel:#edf3ef;--gold:#ab7900;--dark:#163d30}
*{box-sizing:border-box}html{scroll-behavior:auto}body{font:16px/1.65 -apple-system,BlinkMacSystemFont,Arial,sans-serif;margin:0;background:var(--paper);color:var(--ink)}
header{background:#163d30;color:#fff;padding:26px 34px;border-bottom:5px solid #e8c43e}header p{margin:0;color:#e8c43e;font-size:12px;letter-spacing:2px;font-weight:700}header strong{display:block;font-size:24px;letter-spacing:1px;margin-top:3px}
.layout{max-width:1220px;margin:auto;display:grid;grid-template-columns:220px minmax(0,1fr);gap:28px;padding:24px 32px 64px}nav{align-self:start;position:sticky;top:14px;max-height:calc(100vh - 28px);overflow:auto;border-right:1px solid var(--rule);padding:4px 15px 16px 0}nav h2{font-size:12px;margin:0 0 14px;text-transform:uppercase;letter-spacing:1.6px;color:var(--muted)}nav a{display:block;text-decoration:none;padding:6px 8px;line-height:1.38;color:var(--accent);border-radius:5px;font-size:13px}nav a:hover,nav a:focus-visible{background:var(--panel)}main{min-width:0}h1{font-size:2rem;line-height:1.18;color:var(--accent);margin:0 0 18px}h2{font-size:1.45rem;color:var(--accent);margin:2rem 0 .75rem;padding-top:.45rem;border-top:1px solid var(--rule)}h3{font-size:1.08rem;margin:1.35rem 0 .45rem}p{margin:.65em 0;overflow-wrap:anywhere}ul,ol{padding-left:1.6em}li{margin:.35em 0}a{color:var(--accent)}code{font:0.87em ui-monospace,SFMono-Regular,Menlo,monospace;background:var(--panel);padding:1px 4px;border-radius:4px;overflow-wrap:anywhere}blockquote{margin:16px 0;padding:12px 16px;border-left:4px solid #dfb92a;background:var(--panel);border-radius:3px}table{border-collapse:collapse;width:100%;margin:16px 0;font-size:14px;overflow-wrap:anywhere}th,td{text-align:left;vertical-align:top;padding:9px 11px;border:1px solid var(--rule)}th{background:var(--panel);font-weight:700}td:first-child{width:37%;font-weight:600}footer{margin-top:38px;border-top:1px solid var(--rule);color:var(--muted);font-size:12px;padding-top:12px}
@media(prefers-color-scheme:dark){:root{--paper:#111c19;--ink:#e7eeea;--muted:#acbdb4;--rule:#33463e;--accent:#dfca70;--panel:#21332b;--gold:#ebcd69}}@media(max-width:750px){.layout{display:block;padding:18px 22px 42px}nav{position:static;border-right:0;border-bottom:1px solid var(--rule);max-height:none;display:grid;grid-template-columns:repeat(2,minmax(0,1fr));margin-bottom:20px}nav h2{grid-column:1/-1}header{padding:18px 22px}h1{font-size:1.6rem}}
'''

def render(raw, language="en", index_title="Contents", footer="User manual | English | Available offline"):
    if not re.fullmatch(r"[a-z]{2}(?:-[A-Z]{2})?",language):raise ValueError("Invalid language tag")
    lines=raw.splitlines(); toc=[]; content=[]; i=0; active=None; count=0
    def close_list():
        nonlocal active
        if active:content.append('</'+active+'>');active=None
    while i<len(lines):
        line=lines[i].strip()
        if not line:
            close_list();i+=1;continue
        h=re.fullmatch(r'(#{1,3})\s+(.+)',line)
        if h:
            close_list();level=len(h[1]);title=h[2];anchor=''
            if level==2:
                count+=1;anchor=f' id="chapter-{count}"';toc.append((count,title))
            content.append(f'<h{level}{anchor}>{inline(title)}</h{level}>');i+=1;continue
        if line.startswith('|') and line.endswith('|'):
            close_list();rows=[]
            while i<len(lines) and lines[i].strip().startswith('|') and lines[i].strip().endswith('|'):
                cells=[x.strip() for x in lines[i].strip()[1:-1].split('|')]
                if not all(re.fullmatch(r':?-+:?',c) for c in cells):rows.append(cells)
                i+=1
            if not rows or any(len(r)!=len(rows[0]) for r in rows):raise ValueError('Malformed manual table')
            content.append('<table><thead><tr>'+''.join('<th scope="col">'+inline(c)+'</th>' for c in rows[0])+'</tr></thead><tbody>')
            content.extend('<tr>'+''.join('<td>'+inline(c)+'</td>' for c in row)+'</tr>' for row in rows[1:]);content.append('</tbody></table>');continue
        item=re.match(r'^(-|\d+\.)\s+(.+)',line)
        if item:
            tag='ul' if item[1]=='-' else 'ol'
            if active!=tag:close_list();active=tag;content.append('<'+tag+'>')
            content.append('<li>'+inline(item[2])+'</li>');i+=1;continue
        close_list()
        if line.startswith('> '):content.append('<blockquote>'+inline(line[2:])+'</blockquote>')
        else:content.append('<p>'+inline(line)+'</p>')
        i+=1
    close_list()
    if len(toc)!=13:raise ValueError('Incomplete manual; expected 13 chapters')
    digest=hashlib.sha256(raw.encode('utf-8')).hexdigest()
    nav=''.join(f'<a href="#chapter-{n}">{inline(title)}</a>' for n,title in toc)
    return ('<!doctype html>\n<html lang="'+html.escape(language,quote=True)+'"><head><meta charset="utf-8">'
            '<meta name="viewport" content="width=device-width,initial-scale=1">'
            '<meta http-equiv="Content-Security-Policy" content="default-src \'none\'; style-src \'unsafe-inline\'; base-uri \'none\'; form-action \'none\'">'
            '<meta name="manual-source-sha256" content="'+digest+'">'
            '<title>Ultimate Lotus 2 — User Manual</title><style>'+STYLE+'</style></head><body>'
            '<header><p>ULTIMATE STUDIO / AMIGARECOMPKIT</p><strong>ULTIMATE LOTUS 2</strong></header>'
            '<div class="layout"><nav aria-label="'+html.escape(index_title,quote=True)+'"><h2>'+html.escape(index_title)+'</h2>'+nav+'</nav><main>'+''.join(content)+
            '<footer>'+html.escape(footer)+'</footer></main></div></body></html>\n')

if __name__=='__main__':
    source,target=map(pathlib.Path,sys.argv[1:]);output=render(source.read_text(encoding='utf-8'));target.parent.mkdir(parents=True,exist_ok=True);target.write_text(output,encoding='utf-8')
