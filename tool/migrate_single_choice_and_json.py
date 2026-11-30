"""Apply to checked-in generated code what the generator now emits, without a
full regeneration (a full regen also undoes hand-fixes; see the regen notes).

Changes, matching lib/src/class_buffer.dart and builder_class_buffer.dart:
  1. Choice shortcuts: `deceasedX = deceasedX ?? deceasedBoolean ?? ...`
     becomes `deceasedX = singleChoice<T>('Patient.deceased[x]', [...])`,
     and a core constructor that has one is no longer `const` (Dart forbids
     throwing in a const constructor). Builder copyWith gets the same check.
  2. `jsonDecode(source)` in fromJsonString becomes `fhirJsonDecode(source)`.
  3. Builder files' `show` list from package:fhir_rN gains fhirJsonDecode
     and singleChoice.

Usage: python3 -I migrate_single_choice_and_json.py <fhir_rN repo root> rN
Prints one line per file changed, then totals. Run `dart format` after.
"""
import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1])
version = sys.argv[2]
core = root / 'packages' / f'fhir_{version}' / 'lib' / 'src'
builders = root / 'packages' / f'fhir_{version}_mapping' / 'lib' / 'src' / 'builders'

CHAIN = re.compile(r'(\w+X)(\s*[=:]\s*)\1((?:\s*\?\?\s*\w+)+)')


def balanced_end(s, start, open_ch='(', close_ch=')'):
    depth = 0
    for i in range(start, len(s)):
        if s[i] == open_ch:
            depth += 1
        elif s[i] == close_ch:
            depth -= 1
            if depth == 0:
                return i
    raise ValueError('unbalanced')


def param_type(params, var):
    m = re.search(r'(\w+)\?\s+' + re.escape(var) + r'\s*,', params)
    if not m:
        raise ValueError(f'no type for {var}')
    return m.group(1)


def rewrite_chain(text, params, owner, builder, copy_with):
    def repl(m):
        var, sep, rest = m.group(1), m.group(2), m.group(3)
        parts = re.findall(r'\?\?\s*(\w+)', rest)
        this_fallback = None
        if copy_with and parts and parts[-1] == 'this':
            raise ValueError('unexpected')
        shortcuts = parts
        base = var[:-1]
        typ = param_type(params, var)
        call = (f"singleChoice<{typ}>('{owner}.{base}[x]', "
                f"[{', '.join([var] + shortcuts)}])")
        return f'{var}{sep}{call}'
    return CHAIN.sub(repl, text)


def migrate_constructors(s, builder):
    out = []
    pos = 0
    changed = 0
    ctor = re.compile(r'(const\s+)?(\w+)\(\{')
    for m in ctor.finditer(s):
        name = m.group(2)
        if m.start() < pos:
            continue
        # Only primary constructors: `Name({` directly inside the class body.
        line_start = s.rfind('\n', 0, m.start()) + 1
        if s[line_start:m.start()].strip() not in ('',):
            continue
        open_paren = m.end() - 2
        close_paren = balanced_end(s, open_paren)
        params = s[open_paren:close_paren]
        after = s[close_paren + 1:]
        im = re.match(r'\s*:', after)
        if not im:
            continue
        init_start = close_paren + 1 + im.end()
        # initializer list ends at the first ';' at paren depth 0
        depth = 0
        i = init_start
        while True:
            ch = s[i]
            if ch == '(' or ch == '[':
                depth += 1
            elif ch == ')' or ch == ']':
                depth -= 1
            elif ch == ';' and depth == 0:
                break
            i += 1
        init = s[init_start:i]
        if not CHAIN.search(init):
            continue
        new_init = rewrite_chain(init, params, name, builder, False)
        head = s[m.start():m.end()]
        if m.group(1):
            head = head[len(m.group(1)):]
        out.append(s[pos:m.start()])
        out.append(head)
        out.append(s[m.end():init_start])
        out.append(new_init)
        pos = i
        changed += 1
    out.append(s[pos:])
    return ''.join(out), changed


def migrate_builder_copy_with(s, owner_of):
    """Builder copyWith: `deceasedX: deceasedX ?? deceasedBoolean ?? ... ??
    this.deceasedX,` -> `deceasedX: singleChoice<T>(...) ?? this.deceasedX,`
    """
    changed = 0
    pat = re.compile(
        r'(\w+X):\s*\1((?:\s*\?\?\s*\w+)+)\s*\?\?\s*this\.\1,')

    def repl(m):
        nonlocal changed
        var = m.group(1)
        shortcuts = re.findall(r'\?\?\s*(\w+)', m.group(2))
        owner, typ = owner_of(m.start(), var)
        changed += 1
        return (f"{var}: singleChoice<{typ}>('{owner}.{var[:-1]}[x]', "
                f"[{', '.join([var] + shortcuts)}]) ?? this.{var},")
    return pat.sub(repl, s), changed


def owner_and_type(s):
    classes = [(m.start(), m.group(1)) for m in re.finditer(r'^class (\w+)\b', s, re.M)]

    def lookup(offset, var):
        owner = [c for c in classes if c[0] < offset][-1][1]
        cls_start = [c for c in classes if c[1] == owner][0][0]
        typ = param_type(s[cls_start:offset], var)
        return owner, typ
    return lookup


def add_show(s):
    m = re.search(r"import 'package:fhir_" + version + r"/fhir_" + version +
                  r"\.dart'\s*show\s*(.*?);", s, re.S)
    if not m:
        return s, 0
    names = [n.strip() for n in m.group(1).split(',') if n.strip()]
    if 'singleChoice' in names:
        return s, 0
    names = sorted(set(names) | {'fhirJsonDecode', 'singleChoice'})
    new = (f"import 'package:fhir_{version}/fhir_{version}.dart' show "
           + ', '.join(names) + ';')
    return s[:m.start()] + new + s[m.end():], 1


totals = {'ctor': 0, 'copyWith': 0, 'decode': 0, 'show': 0, 'files': 0}
targets = []
for d in ('resource_types', 'data_types'):
    targets += [(p, False) for p in sorted((core / d).glob('*.dart'))]
    targets += [(p, True) for p in sorted((builders / d).glob('*.dart'))]
for path, builder in targets:
    if path.name.endswith('.g.dart'):
        continue
    s = path.read_text()
    orig = s
    s, n_ctor = migrate_constructors(s, builder)
    n_cw = 0
    if builder:
        s, n_cw = migrate_builder_copy_with(s, owner_and_type(s))
    n_dec = len(re.findall(r'(?<!fhir)jsonDecode\(source\)', s))
    s = re.sub(r'(?<!fhir)jsonDecode\(source\)', 'fhirJsonDecode(source)', s)
    n_show = 0
    if builder and 'fhirJsonDecode(source)' in s:
        s, n_show = add_show(s)
    if s != orig:
        path.write_text(s)
        totals['files'] += 1
        print(f'{path.relative_to(root)} ctor={n_ctor} copyWith={n_cw} '
              f'decode={n_dec} show={n_show}', flush=True)
    totals['ctor'] += n_ctor
    totals['copyWith'] += n_cw
    totals['decode'] += n_dec
    totals['show'] += n_show
print('TOTAL', totals, flush=True)
