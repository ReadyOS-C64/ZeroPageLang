"""Reconstruct each R309 image and replay the unmodified R306 Peddle oracle."""

from pathlib import Path

from call_calibration_measure import labels
from run_call_calibration import ROOT, sha
from verify_binary_stride import HISTORY, ORIGIN
from verify_display_arguments import verify, word
from verify_private_placement import checker


def bind(name, before, after, plan, prior):
    ref = next(r for r in prior["native"]["bindings"] if r["name"] == name)
    assert sha(ROOT / ref["source"]) == ref["source_sha256"]
    assert sha(before) == ref["prg_sha256"][1]
    layout = HISTORY / f"round308-{name}.layout"
    assert sha(layout) == {
        "original": "20339eb24772bbcc5fa24812fcf76759e81f36d78976056cab3ab17b0c21039c",
        "idiomatic": "526f1c99f43daccb28c469170337c272c22614aeeefb7d0968eeb082148ed406",
    }[name]
    rows = iter(layout.read_text().splitlines())
    code = {}
    for _ in range(int(next(rows))):
        start, owner, widths = next(rows).split()
        pc = int(start)
        for width in map(int, widths):
            assert pc not in code
            code[pc] = width, int(owner)
            pc += width
    old, new = [labels(Path(str(path) + ".labels")) for path in (before, after)]
    left, right = [bytes(ORIGIN - 2) + path.read_bytes() for path in (before, after)]
    prefix = "zeropage_loop_step_drawCell_pixelOffset_8_"
    assert old.keys() - new.keys() == {prefix + k for k in ("entry", "seed", "slow")}
    select = old["zeropage_selector_add_20_table"]
    steps = old[prefix + "steps"]
    entry = old[prefix + "entry"]
    assert entry == select + 9 and steps == entry + 53
    assert left[select - 24:select] == bytes(24) and left[steps + 9:steps + 19] == bytes(10)
    assert old["pixelOffset_base"] == steps + 19
    assert left[steps - 3:steps] == bytes([0x4c]) + word(old["pixelOffset"])

    names = "glyphColor drawBoard drawCell renderMode renderMessage renderOutcome render handleKey".split()
    order = sorted(names, key=old.get)
    ends = dict(zip(order, [old[k] for k in order[1:]] + [len(left)], strict=True))
    # Preserve both nine-byte tables, the frames and every intact group.
    locations = list(range(select - 24))
    locations.extend(range(select, entry))
    locations.extend(range(steps, steps + 9))
    locations.extend(range(steps + 19, old[order[0]]))
    for key in sorted(names, key=new.get):
        assert len(locations) == new[key]
        locations.extend(range(old[key], ends[key]))
    move = {addr: i for i, addr in enumerate(locations)}
    assert len(move) == len(right) == len(left) - 87
    assert all(move[old[k]] == addr for k, addr in new.items())
    rebuilt = bytearray(left[pc] for pc in locations)
    branches = relocated = removed = 0
    instructions = []
    table_sites = []
    for pc, (width, owner) in code.items():
        dest = move.get(pc, 65536)
        instructions.append(f"{pc} {pc} {dest} {width} {owner}")
        if dest == 65536:
            assert entry <= pc < pc + width <= steps
            removed += width
            continue
        assert move[pc + width - 1] == dest + width - 1
        if width == 3:
            addr = int.from_bytes(left[pc + 1:pc + 3], "little")
            if ORIGIN <= addr < len(left):
                rebuilt[dest + 1:dest + 3] = word(move[addr])
                relocated += addr != move[addr]
            if addr in (select, steps):
                assert left[pc] == (0xbd if addr == select else 0xb9)
                assert move[addr] % 256 <= 247
                table_sites.append(dest)
        elif left[pc] & 31 == 16:
            assert width == 2
            target = pc + 2 + int.from_bytes(left[pc + 1:pc + 2], "little", signed=True)
            delta = move[target] - dest - 2
            assert -128 <= delta <= 127
            assert (pc + 2) >> 8 != target >> 8 or (dest + 2) >> 8 == move[target] >> 8
            rebuilt[dest + 1] = delta & 255
            branches += 1
    assert removed == 53 and len(table_sites) == 3 and rebuilt == right
    fields = [str(len(instructions)), *instructions]

    def count():
        fields.append(next(rows))
        return int(fields[-1])

    def pair(data=False):
        addr, alias, *rest = map(int, next(rows).split())
        assert addr == alias
        if data:
            # The old step object included ten trailing zero bytes.
            if addr == steps:
                assert rest == [19]
                rest = [9]
            assert all(move[addr + i] == move[addr] + i for i in range(rest[0]))
        fields.append(" ".join(map(str, [addr, move[addr], *rest])))
        return rest

    for _ in range(count()):
        pair(True)
    for _ in range(count()):
        result, params = pair()
        for _ in range(params):
            pair(True)
    fields.append(next(rows))
    pair()
    pair()
    assert count() == 0 and not list(rows)
    plan.write_text("\n".join(fields) + "\n")
    # The last inline load follows the binary seed test. The rotated
    # backedge bypasses it. Its bytes are checked by reconstruction.
    assert table_sites == sorted(table_sites)
    faults = [pc + 1 for pc in table_sites[:2]] + [new["pixelOffset"] + 1]
    for table in (select, steps):
        faults.extend(move[table + index] for index in (1, 4, 8))
    return dict(name=name, source=ref["source"], source_sha256=ref["source_sha256"],
                prg_sha256=[sha(before), sha(after)], layout_sha256=sha(layout), plan_sha256=sha(plan),
                branches=branches, relocations=relocated, removed_code=removed, removed_fill=34,
                selector=[select, move[select]], steps=[steps, move[steps]], loads=table_sites,
                fault_mode="cell", mutations=faults)


if __name__ == "__main__":
    verify(__doc__, "round308-display-arguments.json", checker, bind)
