"""Generate readable, equivalent ZeroPage, native C and Prog8 examples."""
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ZP = {
    "branch": '''fn workload_charge(total: u16, sample: u8) CONVENTION u16 {
    if (sample < 64) { return total + 3; }
    if (sample < 160) { return total + 0x0100; }
    return total + 0x0200;
}
fn workload_run(seed: u16, first: u8, count: u8) u16 {
    var total: u16 = seed;
    var sample: u8 = first;
    var i: u8 = 0;
    while (i < count) {
        total = workload_charge(total, sample);
        sample += 9;
        i += 1;
    }
    return total;
}
''',
    "leaf": '''fn workload_step(state: u16, input: u16) CONVENTION u16 {
    const adjusted: u16 = input + 0x8100;
    return state + adjusted;
}
fn workload_run(seed: u16, count: u8) u16 {
    var state: u16 = seed;
    var i: u16 = 0;
    while (i < count) {
        state = workload_step(state, i + 3);
        i += 1;
    }
    return state;
}
''',
    "nested": '''fn workload_mix(word: u16, salt: u16) CONVENTION u16 {
    const adjusted: u16 = salt + 0x0305;
    return word + adjusted;
}
fn workload_update(state: u16, input: u16) CONVENTION u16 {
    var delta: u16 = input;
    delta = delta + delta;
    delta = delta + delta;
    const left: u16 = state + delta;
    const right: u16 = workload_mix(left, input);
    return right + left;
}
fn workload_run(seed: u16, count: u8) u16 {
    var state: u16 = seed;
    var i: u16 = 0;
    while (i < count) {
        state = workload_update(state, i);
        i += 1;
    }
    return state;
}
''',
}

C = {
    "branch": '''static uint16_t workload_charge(uint16_t total, uint8_t sample) {
    if (sample < 64) return total + 3;
    if (sample < 160) return total + 0x0100;
    return total + 0x0200;
}
static uint16_t workload_run(uint16_t seed, uint8_t first, uint8_t count) {
    uint16_t total = seed; uint8_t sample = first; uint8_t i = 0;
    while (i < count) { total = workload_charge(total, sample); sample += 9; i += 1; }
    return total;
}
''',
    "leaf": '''static uint16_t workload_step(uint16_t state, uint16_t input) {
    const uint16_t adjusted = input + 0x8100;
    return state + adjusted;
}
static uint16_t workload_run(uint16_t seed, uint8_t count) {
    uint16_t state = seed; uint16_t i = 0;
    while (i < count) { state = workload_step(state, i + 3); i += 1; }
    return state;
}
''',
    "nested": '''static uint16_t workload_mix(uint16_t word, uint16_t salt) {
    const uint16_t adjusted = salt + 0x0305;
    return word + adjusted;
}
static uint16_t workload_update(uint16_t state, uint16_t input) {
    uint16_t delta = input;
    delta = delta + delta;
    delta = delta + delta;
    const uint16_t left = state + delta;
    const uint16_t right = workload_mix(left, input);
    return right + left;
}
static uint16_t workload_run(uint16_t seed, uint8_t count) {
    uint16_t state = seed; uint16_t i = 0;
    while (i < count) { state = workload_update(state, i); i += 1; }
    return state;
}
''',
}

P8 = {
    "branch": '''    sub workload_charge(uword total, ubyte sample) -> uword {
        if (sample < 64) { return total + 3 }
        if (sample < 160) { return total + $0100 }
        return total + $0200
    }
    sub workload_run(uword seed, ubyte first, ubyte count) -> uword {
        uword total = seed
        ubyte sample = first
        ubyte i = 0
        while (i < count) { total = workload_charge(total, sample) sample += 9 i += 1 }
        return total
    }
''',
    "leaf": '''    sub workload_step(uword state, uword input) -> uword {
        uword adjusted = input + $8100
        return state + adjusted
    }
    sub workload_run(uword seed, ubyte count) -> uword {
        uword state = seed
        uword i = 0
        while (i < count) { state = workload_step(state, i + 3) i += 1 }
        return state
    }
''',
    "nested": '''    sub workload_mix(uword word_value, uword salt) -> uword {
        uword adjusted = salt + $0305
        return word_value + adjusted
    }
    sub workload_update(uword state, uword input) -> uword {
        uword delta = input
        delta = delta + delta
        delta = delta + delta
        uword left = state + delta
        uword right = workload_mix(left, input)
        return right + left
    }
    sub workload_run(uword seed, ubyte count) -> uword {
        uword state = seed
        uword i = 0
        while (i < count) { state = workload_update(state, i) i += 1 }
        return state
    }
''',
}


def sources():
    result = {}
    for name in ZP:
        for variant in ("static", "stack"):
            memory = "memory {\n    region inputs: c64 at 0xc100 size 4;\n    region outputs: c64 at 0xc110 size 2;\n"
            if variant == "stack":
                memory += "    region frames: c64 at 0xc800 size 256;\n    stack in frames;\n"
            memory += "    image prg { address_limit = 0xc000; }\n}\n\n"
            body = ZP[name].replace("CONVENTION", "callconv(.stack)" if variant == "stack" else "")
            args = "seed.*, sample.*, count.*" if name == "branch" else "seed.*, count.*"
            benchmark = 'fn benchmark() callconv(.static) void {\n    const seed: *volatile u16 = @ptrFromInt(0xc100);\n'
            if name == "branch":
                benchmark += "    const sample: *volatile u8 = @ptrFromInt(0xc102);\n"
            benchmark += f"    const count: *volatile u8 = @ptrFromInt(0x{0xc103 if name == 'branch' else 0xc102:04x});\n"
            benchmark += f"    const output: *volatile u16 = @ptrFromInt(0xc110);\n    output.* = workload_run({args});\n}}\n\nexport fn main() void {{ benchmark(); }}\n"
            result[f"examples/benchmarks/calls/{name}_{variant}.zp64"] = memory + body + "\n" + benchmark
        header = '#include <stdint.h>\n#define READ_BYTE(a) (*(volatile uint8_t *)(a))\n#define READ_WORD(a) (*(volatile uint16_t *)(a))\n#define WRITE_WORD(a,v) (*(volatile uint16_t *)(a) = (v))\n\n'
        args = "seed, sample, count" if name == "branch" else "seed, count"
        benchmark = "\n__noinline void benchmark(void) {\n    const uint16_t seed = READ_WORD(0xc100);\n"
        if name == "branch":
            benchmark += "    const uint8_t sample = READ_BYTE(0xc102);\n"
        benchmark += f"    const uint8_t count = READ_BYTE(0x{0xc103 if name == 'branch' else 0xc102:04x});\n    WRITE_WORD(0xc110, workload_run({args}));\n}}\nint main(void) {{ benchmark(); return 0; }}\n"
        result[f"examples/comparison/calls/{name}.c"] = header + C[name] + benchmark
        benchmark = "    sub benchmark() {\n        uword seed = peekw($c100)\n"
        if name == "branch":
            benchmark += "        ubyte sample = peek($c102)\n"
        benchmark += f"        ubyte count = peek(${0xc103 if name == 'branch' else 0xc102:04x})\n        pokew($c110, workload_run({args}))\n    }}\n"
        p8 = "%zeropage basicsafe\n\nmain {\n    sub start() { benchmark() }\n" + P8[name] + benchmark + "}\n"
        result[f"examples/comparison/calls/{name}.p8"] = p8
        result[f"examples/comparison/calls/no_sysinit/{name}.p8"] = "%option no_sysinit\n" + p8
    return result


def main():
    manifest = []
    for name, text in sources().items():
        p = ROOT / name
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(text)
        manifest.append({"path": name, "sha256": hashlib.sha256(p.read_bytes()).hexdigest()})
    print(json.dumps(manifest, indent=2))


if __name__ == "__main__":
    main()
