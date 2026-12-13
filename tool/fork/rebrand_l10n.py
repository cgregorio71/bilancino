#!/usr/bin/env python3
"""Fork Bilancino: sostituisce il nome dell'app nei testi delle traduzioni.

I file lib/l10n/intl_*.arb arrivano da upstream (e da Weblate) con il nome
"OpenNutriTracker" dentro i messaggi. Invece di modificarli a mano, il fork
rilancia questo script dopo ogni merge da upstream:

    python3 tool/fork/rebrand_l10n.py

- È idempotente: rilanciato non cambia nulla.
- Tocca solo le righe dei messaggi ("chiave": "testo"), non le descrizioni
  per i traduttori (@chiave / description).
- Salta le chiavi che iniziano con "fork": sono le stringhe proprie del fork
  (es. l'attribuzione a OpenNutriTracker, che deve restare).

Se un merge va in conflitto su un .arb: prendere la versione di upstream
(git checkout --theirs <file>) e rilanciare lo script.
"""

import pathlib
import re
import sys

UPSTREAM_NAME = "OpenNutriTracker"
FORK_NAME = "Bilancino"
SKIP_KEY_PREFIX = "fork"

MESSAGE_LINE = re.compile(r'^\s*"(?P<key>[A-Za-z0-9_]+)"\s*:\s*"')


def rebrand(path: pathlib.Path) -> int:
    changed = 0
    lines = path.read_text(encoding="utf-8").splitlines(keepends=True)
    for i, line in enumerate(lines):
        m = MESSAGE_LINE.match(line)
        if not m or UPSTREAM_NAME not in line:
            continue
        key = m.group("key")
        if key == "description" or key.startswith(SKIP_KEY_PREFIX):
            continue
        lines[i] = line.replace(UPSTREAM_NAME, FORK_NAME)
        changed += 1
    if changed:
        path.write_text("".join(lines), encoding="utf-8")
    return changed


def main() -> int:
    root = pathlib.Path(__file__).resolve().parents[2]
    files = sorted((root / "lib" / "l10n").glob("intl_*.arb"))
    if not files:
        print("Nessun file intl_*.arb trovato in lib/l10n", file=sys.stderr)
        return 1
    total = 0
    for f in files:
        n = rebrand(f)
        total += n
        print(f"{f.name}: {n} righe cambiate")
    print(f"Totale: {total}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
