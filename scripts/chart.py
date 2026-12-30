import csv
from statistics import median
from collections import defaultdict

samples = defaultdict(list)
with open('docs/raw.csv') as file:
    for row in csv.DictReader(file):
        samples[row['workload'], row['stage']].append(float(row['cpu_us']))
svg = ['<svg xmlns="http://www.w3.org/2000/svg" width="790" height="470">',
       '<rect width="100%" height="100%" fill="#101923"/>',
       '<g font-family="monospace" font-size="15" fill="#deeefa">',
       '<text x="24" y="32">Median CPU µs per program · independent scale per workload</text>']
for i, work in enumerate(['arithmetic', 'branch', 'recursion']):
    timings = {stage: median(values) for (name, stage), values in samples.items() if work == name}
    print(work, timings)
    y = i * 138 + 64
    svg.append(f'<text x="24" y="{y}" fill="#9caec0">{work.upper()}</text>')
    for j, stage in enumerate(['tree', 'vm', 'tree_total', 'vm_total']):
        v = timings[stage]
        width = 500 * v / max(timings.values())
        color = ['#ff957f', '#60e2c5'][j % 2]
        y += 24
        svg.append(f'<text x="24" y="{y}">{stage}</text>'
                   f'<rect x="155" y="{y-13}" width="{width}" height="14" fill="{color}"/>'
                   f'<text x="680" y="{y}">{v:.3f}</text>')
with open('docs/timing.svg', 'w') as file:
    print(*svg, '</g></svg>', sep='\n', file=file)
