"""Replay the assembly-only scratch and tail-sharing experiment on R287 games."""
import argparse
from hashlib import sha256
import json
import os
from pathlib import Path
import re
import subprocess
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
from call_calibration_measure import labels
from run_call_calibration import command_tool


def compact(match):
    stores = re.findall(r"    lda #(\d+)\n    sta \$([0-9a-f]{4})\n", match[0])
    if not all(0x400 <= int(a, 16) < 0x800 or 0xd800 <= int(a, 16) < 0xdc00
               for _, a in stores):
        return match[0]
    out = "    stx zeropage_literal_save\n    ldx #1\n"
    prev = None
    for i, (value, address) in enumerate(stores):
        if i + 1 == len(stores):
            out += "    ldx zeropage_literal_save\n"
            prev = None
        elif value == "1":
            out += f"    stx ${address}\n"
            continue
        if value != prev:
            out += f"    lda #{value}\n"
        out += f"    sta ${address}\n"
        prev = value
    return out if len(stores) - out.count("lda #") > 4 else match[0]


def prototype(text, groups):
    head, tail = text.split("\nrenderMode:\n")
    region, end = tail.split("\nhandleKey:\n")
    region = re.sub(r"(?:    lda #\d+\n    sta \$[0-9a-f]{4}\n){2,}", compact, region)
    text = head + "\nrenderMode:\n" + region + "\nhandleKey:\n" + end
    text = text.replace("    .fill 109,0\n", "    .fill 108,0\nzeropage_literal_save:\n    .byte 0\n")
    for i, group in enumerate(groups):
        first, second = group["edges"]
        lines = text.split(second)[1].split("\nif_")[0].splitlines()
        if i:
            lines = lines[:lines.index("    jsr setBorderAsm") + 1]
        suffix = "\n".join(lines[-group["common_instructions"]:]) + "\n"
        assert suffix.startswith("    lda #") and text.count(suffix) == 2
        start = text.index(suffix)
        assert text.index(first) < start < text.index(second)
        end = text.index("\nif_", start) + 1
        target = f"shared_tail_{i}"
        text = text[:start] + f"    jmp {target}\n" + text[end:].replace(
            suffix, target + ":\n" + suffix, 1)
    return text


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--compiler", type=Path, default=ROOT / "zig-out/bin/zp64c")
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    tass = command_tool("ZEROPAGE_64TASS", "64tass", "64tass")
    peddle = ROOT / "third_party/peddle"
    checker = out / "check-tails"
    subprocess.run([os.environ.get("CXX", "c++"), "-std=c++20", "-O2", "-I", peddle,
                    "-I", peddle / "Peddle", HERE / "round287-tail-keys.cpp",
                    *sorted((peddle / "Peddle").glob("*.cpp")), "-o", checker], check=True)
    info = json.loads((HERE / "round287-shared-tails.json").read_text())
    sources = json.loads((HERE / "round286-stride-index.json").read_text())["indices"]["rows"]
    for row in info["rows"]:
        if row["variant"] != "xram-tails":
            continue
        name = row["name"]
        source = next(s for s in sources if s["name"] == name)
        before, after = out / (name + ".prg"), out / (name + "-tails.prg")
        subprocess.run([args.compiler.resolve(), "compile", ROOT / source["source"], "-o", before],
                       env=dict(os.environ, ZEROPAGE_64TASS=str(tass)), check=True, capture_output=True)
        asm = Path(str(after) + ".asm")
        asm.write_text(prototype(Path(str(before) + ".asm").read_text(), row["shared"]))
        subprocess.run([tass, "--m65xx", "--cbm-prg", "-o", after, asm],
                       check=True, capture_output=True)
        assert [sha256(p.read_bytes()).hexdigest() for p in (before, after)] == row["prg_sha256"]
        game = labels(Path(str(before) + ".labels"))["main_game"]
        values = subprocess.check_output([checker, before, after, hex(game)], text=True)
        print(name, values.strip())
        assert list(map(int, values.split())) == row["keyboard"]


if __name__ == "__main__":
    main()
