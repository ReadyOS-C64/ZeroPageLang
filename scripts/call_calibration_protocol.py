"""Independent integer oracles for runtime-input calling benchmarks."""
from dataclasses import dataclass

INPUT = 0xC100
OUTPUT = 0xC110
COPY_BYTES = 0
WORKLOADS = ("branch", "leaf", "nested")
SEEDS = (0, 1, 2, 127, 128, 254, 255, 256, 257, 511,
         0x7FFF, 0x8000, 0x80FF, 0xFF00, 0xFFFE, 0xFFFF)
COUNTS = (0, 1, 2, 3, 7, 15, 16, 17, 31, 48, 64, 80, 127, 255)
SAMPLES = (0, 1, 2, 17, 63, 64, 65, 127, 128, 129, 159, 160, 161, 192, 254, 255)


@dataclass(frozen=True)
class Case:
    name: str
    inputs: bytes
    outputs: bytes
    source: int = 0
    target: int = 0
    count: int = 0


def word(value):
    return (value & 0xFFFF).to_bytes(2, "little")


def source_byte(offset):
    raise AssertionError("calling benchmarks have no copy buffers")


def oracle(workload, seed, count, sample=0):
    if workload == "branch":
        samples = ((sample + 9 * i) & 255 for i in range(count))
        return (seed + sum(3 if n < 64 else 256 if n < 160 else 512 for n in samples)) & 0xFFFF
    if workload == "leaf":
        return (seed + count * (0x8100 + 3) + count * (count - 1) // 2) & 0xFFFF
    if workload == "nested":
        # Algebraic closed form of s' = 2*s + 9*i + $0305, not the
        # implementation's sequence of mix/update calls and wrapped locals.
        return ((seed << count) + sum((9 * i + 0x0305) << (count - 1 - i) for i in range(count))) & 0xFFFF
    raise ValueError(workload)


def cases(workload):
    if workload == "branch":
        for a, seed in enumerate(SEEDS):
            for b, sample in enumerate(SAMPLES):
                count = COUNTS[(a * 5 + b) % len(COUNTS)]
                yield Case(f"seed_{seed}_sample_{sample}_count_{count}", word(seed) + bytes((sample, count)),
                           word(oracle(workload, seed, count, sample)), count=count)
        yield Case("canonical_seed_0_sample_17_count_80", word(0) + bytes((17, 80)), word(22335), count=80)
    else:
        if workload not in WORKLOADS:
            raise ValueError(workload)
        for seed in SEEDS:
            for count in COUNTS:
                yield Case(f"seed_{seed}_count_{count}", word(seed) + bytes((count,)), word(oracle(workload, seed, count)), count=count)
        seed, count, expected = (0x8101, 64, 51617) if workload == "leaf" else (12345, 48, 64322)
        yield Case(f"canonical_seed_{seed}_count_{count}", word(seed) + bytes((count,)), word(expected), count=count)


def required_input_offsets(workload, case):
    """RAM reads that can affect this case's output, not a volatile-I/O test."""
    if workload == "branch":
        return (0, 1, 3) if case.count == 0 else (0, 1, 2, 3)
    if workload == "nested":
        # After n doublings only the low 16-n seed bits can contribute.
        return tuple(i for i in (0, 1) if case.count + 8 * i < 16) + (2,)
    return tuple(range(len(case.inputs)))


assert oracle("branch", 0, 80, 17) == 22335
assert oracle("leaf", 0x8101, 64) == 51617
assert oracle("nested", 12345, 48) == 64322
