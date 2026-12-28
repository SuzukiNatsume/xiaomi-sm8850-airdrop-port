"""Offline checks for the myron 6.12 WLAN pair. Requires pyelftools.

This does not modify modules or infer CRCs. A clean result cannot establish
private structure compatibility, firmware support or safe load order.
"""
import argparse
import struct
import re
from pathlib import Path

from elftools.elf.elffile import ELFFile


def inspect(path):
    with path.open("rb") as stream:
        elf = ELFFile(stream)
        if elf["e_machine"] != "EM_AARCH64" or elf["e_type"] != "ET_REL":
            raise ValueError(f"{path}: expected an ARM64 relocatable object")
        section = elf.get_section_by_name
        info = dict(item.split(b"=", 1) for item in section(".modinfo").data().split(b"\0") if b"=" in item)
        versions = section("__versions")
        if not versions:
            raise ValueError(f"{path}: missing __versions")
        imports = {name.rstrip(b"\0").decode(): crc for crc, name in
                   struct.iter_unpack("<Q56s", versions.data())}
        extnames = section("__version_ext_names")
        if extnames:
            names = extnames.data().rstrip(b"\0").split(b"\0")
            crcs = struct.iter_unpack("<I", section("__version_ext_crcs").data())
            for name, (crc,) in zip(names, crcs, strict=True):
                key = name.decode()
                if imports.setdefault(key, crc) != crc:
                    raise ValueError(f"{path}: conflicting CRC for {key}")
        syms = {s.name for s in section(".symtab").iter_symbols() if s["st_shndx"] != "SHN_UNDEF"}
        return (info[b"name"], info[b"vermagic"],
                section(".gnu.linkonce.this_module").data_size), imports, syms


REQUIRED = {
    "wonder": {"wonder_vendor_cmd_set_station_info", "wonder_vendor_cmd_set_features",
               "wondertap_set_station_info"},
    "qca_cld3_peach_v2": {"wlan_hdd_wondertap_set_station_info",
                         "wlan_hdd_wondertap_get_capabilities",
                         "wlan_hdd_wondertap_peer_setup", "wlan_hdd_wondertap_peer_assoc",
                         "wlan_hdd_wondertap_peer_del", "wlan_hdd_wondertap_set_tx_rate_mask"},
}


def check(stock, candidate, abi=None):
    errors = []
    known = {}
    baseline = {}
    for name in REQUIRED:
        metadata, imports, _ = inspect(stock / (name + ".ko"))
        baseline[name] = metadata
        for symbol, crc in imports.items():
            if known.setdefault(symbol, crc) != crc:
                errors.append(f"baseline CRC mismatch: {symbol}")
    if abi:
        for name, crc in re.findall(r'elf_symbol \{[^}]*?\bname: "([^"]+)"[^}]*?crc: (0x\w+)', abi.read_text()):
            if known.setdefault(name, int(crc, 16)) != int(crc, 16):
                errors.append(f"device differs from GKI: {name}")
    for name, required in REQUIRED.items():
        metadata, imports, symbols = inspect(candidate / (name + ".ko"))
        print(name, metadata, len(imports), "versioned imports")
        if metadata != baseline[name]:
            errors.append(f"{name}: name, vermagic or struct module size differs")
        for symbol in sorted(required - symbols):
            errors.append(f"{name}: missing implementation {symbol}")
        if "module_layout" not in imports:
            errors.append(f"{name}: no module_layout CRC")
        for symbol, crc in imports.items():
            if symbol not in known:
                errors.append(f"{name}: unverified import {symbol}")
            elif crc != known[symbol]:
                errors.append(f"{name}: incompatible CRC for {symbol}")
    return errors


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("stock", type=Path)
    parser.add_argument("candidate", type=Path)
    parser.add_argument("--abi", type=Path, help="ACK gki/aarch64/abi.stg")
    args = parser.parse_args()
    failures = check(args.stock, args.candidate, args.abi)
    for failure in failures:
        print(failure)
    raise SystemExit(int(bool(failures)))
