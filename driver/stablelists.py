"""Prepare ACK's KMI allowlist and protected module list for arm64 modpost."""
import re
import runpy
from pathlib import Path

out = Path('out_stable')
modules = runpy.run_path('ack/modules.bzl')
names = modules['get_gki_protected_modules_list']('arm64')
(out / 'protected_module_names_list').write_text(
    ''.join(str(Path(n).with_suffix('')) + '\n' for n in names)
)
symbols = set()
for path in Path('ack/gki/aarch64/symbols').glob('*'):
    if path.is_file():
        symbols.update(re.findall(r'^\s*(\w+)\s*$', path.read_text(), re.M))
if 'module_layout' not in symbols:
    raise ValueError('ACK symbol list incomplete')
(out / 'abi_symbollist.raw').write_text(''.join(k + '\n' for k in sorted(symbols)))
