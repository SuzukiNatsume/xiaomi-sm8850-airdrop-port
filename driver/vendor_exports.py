"""Read vendor exports from the phone's provider modules for external Kbuild."""
from pathlib import Path
import struct
from elftools.elf.elffile import ELFFile
from verify_pair import inspect

PROVIDERS = 'cfg80211 mac80211 cnss2 cnss_nl cnss_prealloc cnss_utils ipam qcom_iommu_util qmi_helpers'.split()


def exports(path):
    with path.open('rb') as f:
        elf = ELFFile(f)
        symtab = elf.get_section_by_name('.symtab')
        sections = {}
        for sym in symtab.iter_symbols():
            if not sym.name.startswith('__crc_'):
                continue
            idx = sym['st_shndx']
            if idx not in sections:
                section = elf.get_section(idx)
                mode = {'__kcrctab': 'EXPORT_SYMBOL', '__kcrctab_gpl': 'EXPORT_SYMBOL_GPL'}[section.name]
                sections[idx] = mode, section.data()
            mode, data = sections[idx]
            name = sym.name[6:]
            crc, = struct.unpack_from('<I', data, sym['st_value'])
            yield name, crc, mode


if __name__ == '__main__':
    root = Path('stock')
    expected = {}
    for driver in ('wonder', 'qca_cld3_peach_v2'):
        meta, imports, _ = inspect(root / (driver + '.ko'))
        expected.update(imports)
    rows = {}
    for provider in PROVIDERS:
        path = root / (provider + '.ko')
        info, _, _ = inspect(path)
        if info[0].decode() != provider or info[1:] != meta[1:]:
            raise ValueError(f'wrong provider build: {path}')
        for name, crc, mode in exports(path):
            if name in rows or expected.get(name, crc) != crc:
                raise ValueError(f'duplicate or incompatible export: {name}')
            rows[name] = f'0x{crc:08x}\t{name}\t{provider}\t{mode}\t\n'
    Path('vendor.symvers').write_text(''.join(rows[k] for k in sorted(rows)))
