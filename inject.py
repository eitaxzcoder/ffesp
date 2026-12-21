#!/usr/bin/env python3
# language: Python 3, file: inject.py, target: Windows/macOS/Linux
# Insere um LC_LOAD_DYLIB (@executable_path/<dylib>) em um Mach-O arm64
# e remove LC_CODE_SIGNATURE (ESign re-sign afterwards).
# Novo recurso: --camuflar tenta substituir um LC_LOAD_DYLIB já presente no jogo
# (ex: libgamecore.dylib) em vez de adicionar um novo, tornando a inserção
# menos óbvia na lista de imagens carregadas.
# Pure stdlib, idempotente, verifica seu próprio output.
# Substituí o insert_dylib --strip-codesig --inplace.

import struct
import sys
import os
import shutil

LC_LOAD_DYLIB = 0xC
LC_CODE_SIGNATURE = 0x1D
LC_SEGMENT_64 = 0x19


def parse(data, label):
    if len(data) < 32:
        raise SystemExit(f"{label}: too small")
    magic, cputype, cpusub, filetype, ncmds, sizeofcmds, flags, reserved = struct.unpack_from("<IiiIIIII", data, 0)
    if magic != 0xFEEDFACF:
        raise SystemExit(f"{label}: not a 64-bit Mach-O (magic={magic:#x})")
    cmds = []
    off = 32
    for i in range(ncmds):
        if off + 8 > 32 + sizeofcmds:
            raise SystemExit(f"{label}: load command {i} overruns sizeofcmds")
        cmd, cmdsize = struct.unpack_from("<II", data, off)
        if cmdsize < 8 or off + cmdsize > len(data):
            raise SystemExit(f"{label}: bad cmdsize {cmdsize} at {off:#x}")
        cmds.append((cmd, cmdsize, off))
        off += cmdsize
    if off > 32 + sizeofcmds:
        raise SystemExit(f"{label}: load commands overrun sizeofcmds ({off:#x} > {32 + sizeofcmds:#x})")
    return {"ncmds": ncmds, "sizeofcmds": sizeofcmds, "cmds": cmds, "end": off}


def first_section_offset(data, info):
    off = 32
    best = None
    for cmd, cmdsize, _ in info["cmds"]:
        if cmd == LC_SEGMENT_64:
            nsects = struct.unpack_from("<I", data, off + 64)[0]
            so = off + 72
            for _s in range(nsects):
                sect_off = struct.unpack_from("<I", data, so + 48)[0]
                if sect_off > 0 and (best is None or sect_off < best):
                    best = sect_off
                so += 80
        off += cmdsize
    return best


def dylib_command(path):
    p = path.encode("utf-8") + b"\x00"
    body = struct.pack("<IIII", 24, 0, 0x10000, 0x10000) + p
    cmdsize = (8 + 16 + len(p) + 7) & ~7          # alinhamento 8 bytes para load commands 64-bit
    body += b"\x00" * (cmdsize - 8 - len(body))
    out = struct.pack("<II", LC_LOAD_DYLIB, cmdsize) + body
    assert len(out) == cmdsize, (len(out), cmdsize)
    return out


def read_dylib_path(data, off, cmdsize):
    name_off = struct.unpack_from("<I", data, off + 8)[0]
    if name_off >= cmdsize:
        return ""
    return bytes(data[off + name_off: off + cmdsize]).split(b"\x00")[0].decode("utf-8", "replace")


def strip_code_signature(data, info):
    """Remove LC_CODE_SIGNATURE por escrita mesma-comprimento dentro da região do header."""
    for cmd, cmdsize, off in info["cmds"]:
        if cmd != LC_CODE_SIGNATURE:
            continue
        old_end = 32 + info["sizeofcmds"]
        tail = bytes(data[off + cmdsize: old_end])     # comandos após a assinatura
        data[off: off + len(tail)] = tail              # igual-comprimento: nenhum resize
        info["ncmds"] -= 1
        info["sizeofcmds"] -= cmdsize
        struct.pack_into("<I", data, 16, info["ncmds"])
        struct.pack_into("<I", data, 20, info["sizeofcmds"])
        print(f"[*] stripped LC_CODE_SIGNATURE ({cmdsize} bytes)")
        return True
    print("[*] no LC_CODE_SIGNATURE present")
    return False


def inject(path, dylib_name, dry_run=False, camouflage=False):
    data = bytearray(open(path, "rb").read())
    info = parse(bytes(data), path)
    target = f"@executable_path/{dylib_name}"

    # idempotency: já injetado?
    for cmd, cmdsize, off in info["cmds"]:
        if cmd == LC_LOAD_DYLIB:
            existing = read_dylib_path(data, off, cmdsize)
            if existing == target:
                print(f"[ok] already injected: {target}")
                return True

    if camouflage:
        # tenta substituir um LC_LOAD_DYLIB existente do jogo
        replaced = False
        for i, (cmd, cmdsize, off) in enumerate(info["cmds"]):
            if cmd != LC_LOAD_DYLIB:
                continue
            existing = read_dylib_path(data, off, cmdsize)
            # nomes conhecidos do Free Fire que costumamos camuflar
            if existing.startswith("libgame") or existing.startswith("libFF"):
                # substitui o nome pela nossa alvo, mantendo o mesmo cmdsize
                new_path_bytes = target.encode("utf-8") + b"\x00"
                # ajusta body para ter exatamente cmdsize bytes
                new_body = struct.pack("<IIII", 24, 0, 0x10000, 0x10000) + new_path_bytes
                new_body += b"\x00" * (cmdsize - 8 - len(new_body))
                new_cmd_bytes = struct.pack("<II", LC_LOAD_DYLIB, cmdsize) + new_body
                # substitui na mesma posição (mesmo off, mesmo cmdsize)
                data[off: off + cmdsize] = new_cmd_bytes
                print(f"[*] camuflagem: substituiu {existing} -> {target}")
                info["ncmds"] += 0  # mantemos ncmds igual (já era 1 antes, continua 1)
                info["sizeofcmds"] += 0
                replaced = True
                break
        if replaced:
            # reparse para verificar
            info = parse(bytes(data), path)
            total = sum(cs for _, cs, _ in info["cmds"])
            if total != info["sizeofcmds"]:
                raise SystemExit(f"[fail] sizeofcmds mismatch after camouflage: sum={total} header={info['sizeofcmds']}")
            # verifica se o comando está lá
            found = any(cmd == LC_LOAD_DYLIB and read_dylib_path(data, off, cs) == target
                        for cmd, cs, off in info["cmds"])
            if not found:
                raise SystemExit("[fail] camouflage verification failed")
            # backup e grava
            if not os.path.exists(path + ".bak"):
                shutil.copy2(path, path + ".bak")
                print(f"[*] backup: {path}.bak")
            with open(path, "wb") as f:
                f.write(data)
            print(f"[ok] camuflada injecao em {path}")
            return True
        else:
            print("[*] camouflage: nenhum LC_LOAD_DYLIB de jogo conhecido encontrado; fallback para injecao normal")

    # strip LC_CODE_SIGNATURE (sem camuflagem ou se falhou)
    if not os.path.exists(path + ".bak") and not camouflage:
        # só faz backup se não foi camuflado (camuflado já fez backup dentro do bloco)
        shutil.copy2(path, path + ".bak")
        print(f"[*] backup: {path}.bak")
    if not keep_sig_strict:  # we'll handle sig stripping below uniformly
        strip_code_signature(data, info)
        info = parse(bytes(data), path)

    # idempotency check after sig strip
    for cmd, cmdsize, off in info["cmds"]:
        if cmd == LC_LOAD_DYLIB:
            existing = read_dylib_path(data, off, cmdsize)
            if existing == target:
                print(f"[ok] already injected: {target}")
                return True

    new_cmd = dylib_command(target)
    insert_at = 32 + info["sizeofcmds"]          # appended right after last command
    sec0 = first_section_offset(bytes(data), info)
    if sec0 is None or insert_at + len(new_cmd) > sec0:
        raise SystemExit(f"[fail] not enough header slack: write ends {insert_at + len(new_cmd):#x}, "
                         f"first section {sec0 and hex(sec0)}")
    if insert_at + len(new_cmd) > len(data):
        raise SystemExit("[fail] write past end of file")

    data[insert_at: insert_at + len(new_cmd)] = new_cmd  # same-length overwrite of padding, no shift
    struct.pack_into("<I", data, 16, info["ncmds"] + 1)
    struct.pack_into("<I", data, 20, info["sizeofcmds"] + len(new_cmd))

    # self-verify: full reparse must succeed, contain our command, and cmd sizes must
    # exactly fill sizeofcmds (dyld is strict about this)
    info2 = parse(bytes(data), path)
    found = any(cmd == LC_LOAD_DYLIB and read_dylib_path(data, off, cs) == target
                for cmd, cs, off in info2["cmds"])
    if not found:
        raise SystemExit("[fail] verification failed: command not found after write")
    total = sum(cs for _, cs, _ in info2["cmds"])
    if total != info2["sizeofcmds"]:
        raise SystemExit(f"[fail] sizeofcmds mismatch: sum of cmdsize={total} != header={info2['sizeofcmds']}")

    end = 32 + info2["sizeofcmds"]
    print(f"[ok] verified: ncmds={info2['ncmds']} sizeofcmds={info2['sizeofcmds']} end={end:#x} <= sec0={sec0:#x}")

    if dry_run:
        print(f"[dry-run] would write {target} to {path}")
        return True

    if not os.path.exists(path + ".bak") and not camouflage:
        shutil.copy2(path, path + ".bak")
        print(f"[*] backup: {path}.bak")
    with open(path, "wb") as f:
        f.write(data)
    print(f"[ok] injected {target} -> {path}")
    return True


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    flags = {a for a in sys.argv[1:] if a.startswith("--")}
    if len(args) < 1:
        print("usage: py inject.py <freefireth> [ffesp.dylib] [--dry-run] [--camuflar]")
        print("  inserts @executable_path/<dylib> into the Mach-O and strips LC_CODE_SIGNATURE")
        print("  --camuflar: tenta substituir um LC_LOAD_DYLIB existente do jogo")
        return 1
    path = args[0]
    dylib_name = args[1] if len(args) > 1 else "ffesp.dylib"
    inject(path, dylib_name, dry_run="--dry-run" in flags, camouflage="--camuflar" in flags)
    return 0


if __name__ == "__main__":
    sys.exit(main())
