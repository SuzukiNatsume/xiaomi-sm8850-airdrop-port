"""Compare offsets and arm64 KCFI prefixes of mac80211/cfg80211 callbacks."""
import argparse
from pathlib import Path
from elftools.elf.elffile import ELFFile


def callbacks(path, name):
    with path.open('rb') as f:
        elf = ELFFile(f)
        syms = elf.get_section_by_name('.symtab')
        table, = syms.get_symbol_by_name(name)
        base, size = table['st_value'], table['st_size']
        functions = {(s['st_shndx'], s['st_value']): s.name for s in syms.iter_symbols()
                     if s['st_info']['type'] == 'STT_FUNC'}
        result = {}
        code = {}
        for rels in elf.iter_sections():
            if rels['sh_type'] != 'SHT_RELA' or rels['sh_info'] != table['st_shndx']:
                continue
            for rel in rels.iter_relocations():
                slot = rel['r_offset'] - base
                if not 0 <= slot < size:
                    continue
                target = syms.get_symbol(rel['r_info_sym'])
                idx = target['st_shndx']
                offset = rel['r_addend'] + target['st_value']
                if idx == "SHN_UNDEF":
                    result[slot] = (target.name, "external")
                    continue
                if idx not in code:
                    code[idx] = elf.get_section(idx).data()
                if (idx, offset) not in functions and name == 'pld_pcie_ops' and slot in (0, 120, 128):
                    continue  # name, runtime ops pointer and PCI IDs
                fn = functions[idx, offset]
                prefix = code[idx][offset-4:offset]
                if len(prefix) != 4:
                    raise ValueError(f'no prefix: {fn}')
                result[slot] = (fn, prefix.hex())
        if not result:
            raise ValueError(f'empty table: {path} {name}')
        return size, result


def compare(old, new, table):
    a, x = callbacks(old, table)
    b, y = callbacks(new, table)
    print(table, a, b, 'bytes,', len(x), len(y), 'callbacks')
    ok = a == b
    for slot in sorted(x.keys() | y.keys()):
        if table == 'wonder_mac80211_ops' and slot not in x and y[slot][0] in (
                'wonder_set_rts_threshold', 'wonder_sta_rc_update'):
            print('additional callback', slot, y[slot])
            continue
        if x.get(slot) != y.get(slot):
            print(slot, x.get(slot), y.get(slot))
            ok = False
    return ok


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('stock', type=Path)
    p.add_argument('candidate', type=Path)
    args = p.parse_args()
    results = [compare(args.stock / n, args.candidate / n, t) for n, t in
               [('wonder.ko', 'wonder_mac80211_ops'), ('qca_cld3_peach_v2.ko', 'wlan_hdd_cfg80211_ops'),
                ('qca_cld3_peach_v2.ko', 'pld_pcie_ops'), ('qca_cld3_peach_v2.ko', 'runtime_pm_ops')]]
    raise SystemExit(int(not all(results)))
