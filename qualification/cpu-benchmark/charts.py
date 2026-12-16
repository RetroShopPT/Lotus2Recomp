"""Offline, JavaScript-free visual CPU comparison for Benchmark Studio."""
from html import escape

ORDER = ("t3", "rc1", "musashi", "moira")
TITLES = {"t3": "NEO68K Timing T3", "rc1": "NEO68K Classic RC1", "musashi": "Musashi 68000", "moira": "Moira 68000"}
COLORS = {"t3": "#7AA7FC", "rc1": "#5ED1B5", "musashi": "#D6A4F5", "moira": "#F4BA78"}


def chart(rows, mode, metric, headline, suffix, max_value=None):
    selected = {row["cpu"]: row for row in rows if row["mode"] == mode and row["passed"]}
    values = {cpu: float(row[metric]) for cpu, row in selected.items() if isinstance(row.get(metric), (int, float))}
    high = max_value or max(values.values(), default=1)
    width, height = 750, 64 + 49 * len(ORDER)
    art = [f'<svg xmlns="http://www.w3.org/2000/svg" role="img" aria-label="{escape(headline)} {escape(mode)}" viewBox="0 0 {width} {height}">',
           f'<text x="12" y="29" fill="#E5ECF8" font-size="20" font-weight="600">{escape(headline)} · {escape(mode.upper())}</text>']
    for i, cpu in enumerate(ORDER):
        y = 55 + i * 49
        art.append(f'<text x="12" y="{y+14}" font-size="13" fill="#DAE4F6">{escape(TITLES[cpu])}</text>')
        art.append(f'<rect x="207" y="{y}" width="436" height="22" rx="4" fill="#303747"/>')
        if cpu in values:
            value = values[cpu]
            bar = max(1, round(436 * value / high))
            art.append(f'<rect x="207" y="{y}" width="{bar}" height="22" rx="4" fill="{COLORS[cpu]}"/>')
            art.append(f'<text x="654" y="{y+16}" font-size="13" fill="#FFFFFF">{value:.1f}{escape(suffix)}</text>')
        else:
            art.append(f'<text x="654" y="{y+16}" font-size="13" fill="#A2ADC1">Pending</text>')
    art.append('</svg>')
    return '\n'.join(art)


def render_report(rows, *, revision="experimental", game_mode="not measured"):
    data = [dict(row) for row in rows]
    for mode in ('pal', 'ntsc-force'):
        baseline = next((r.get('elapsed_s') for r in data if r.get('cpu') == 'musashi' and r.get('mode') == mode and r.get('passed')), None)
        for row in data:
            if row.get('mode') == mode and row.get('passed') and baseline and row.get('elapsed_s', 0) > 0:
                row['relative_speed'] = round(100 * baseline / row['elapsed_s'], 1)
    keys = ('cpu', 'mode', 'passed', 'elapsed_s', 'relative_speed', 'cpu_percent', 'fields', 'render_errors', 'pcm_drops', 'pcm_hash')
    def cell(row, key):
        value = row.get(key)
        if key == 'relative_speed':
            value = '—' if value is None else f'{value:.1f}%'
        elif key == 'passed':
            value = 'PASS' if value else 'FAIL'
        return escape('—' if value is None else str(value))
    body = ''.join('<tr>' + ''.join('<td>' + cell(r, k) + '</td>' for k in keys) + '</tr>' for r in data)
    graphs = []
    for mode in ('pal', 'ntsc-force'):
        graphs.append('<div class="charts">' + chart(data, mode, 'elapsed_s', 'Elapsed wall time', ' s') +
                      chart(data, mode, 'relative_speed', 'Relative throughput (Musashi = 100%)', '%') + '</div>')
    return ('<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">'
            '<title>Lotus CPU Benchmark</title><style>body{font:15px system-ui,-apple-system,sans-serif;background:#141923;color:#DCE5F2;margin:26px auto;max-width:940px;padding:0 18px}'
            'h1{font-size:27px}h2{font-size:20px;margin-top:30px}.charts{border:1px solid #3B4454;border-radius:12px;padding:10px;margin:20px 0}'
            'svg{max-width:100%;height:auto;display:block;margin:6px auto}table{border-collapse:collapse;min-width:880px}td,th{padding:9px 10px;border-bottom:1px solid #343C4A;text-align:left;white-space:nowrap}th{color:#A9C9FF}'
            '.scroll{overflow-x:auto}.fine{color:#BBC7D9;line-height:1.55}.stats{font-variant-numeric:tabular-nums}</style>'
            '<h1>Ultimate Lotus 2 — CPU Benchmark Studio</h1><p class="fine">Offline report · revision ' + escape(str(revision)) +
            ' · macOS Game Mode: ' + escape(str(game_mode)) +
            '. Accelerated full-race workload; not a real-time frame-pacing, sound-quality or instruction-accuracy qualification. Lower wall time is faster. Relative throughput equals Musashi elapsed time divided by engine elapsed time, for the same video mode and test build.</p>' +
            '<h2>Engine comparisons</h2>' + ''.join(graphs) + '<h2>Measured runs</h2><div class="scroll"><table class="stats"><thead><tr>' +
            ''.join('<th>' + escape(k) + '</th>' for k in keys) + '</tr></thead><tbody>' + body +
            '</tbody></table></div><p class="fine">Process CPU utilisation = process CPU seconds / wall seconds; 100% is approximately one CPU core. GPU work, timing accuracy, DMA fidelity and audible discontinuities are not measured by this smoke test. An uninstrumented retired-instruction counter must not be interpreted as zero instructions. Failed or missing runs are not assigned performance scores. No JavaScript or network resources are required.</p></html>')
