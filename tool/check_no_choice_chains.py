"""Fail if any `fooX = fooX ?? ...` / `fooX: fooX ?? ...` choice chain is
left in a package (the form that silently kept the first value), and report
how many singleChoice calls there are.

Usage: python3 -I check_no_choice_chains.py <dir> [<dir> ...]
"""
import pathlib
import re
import sys

chain = re.compile(r'\b(\w+X)\s*[=:]\s*\1\s*\?\?')
left = 0
calls = 0
for d in sys.argv[1:]:
    for p in sorted(pathlib.Path(d).rglob('*.dart')):
        s = p.read_text()
        calls += s.count('singleChoice<')
        for m in chain.finditer(s):
            left += 1
            line = s.count('\n', 0, m.start()) + 1
            print(f'LEFT {p} line {line}: {m.group(0)}', flush=True)
print(f'leftover chains: {left}; singleChoice calls: {calls}', flush=True)
sys.exit(1 if left else 0)
