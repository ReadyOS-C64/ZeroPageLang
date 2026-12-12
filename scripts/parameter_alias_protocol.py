"""Runtime XOR/word-parameter profile, separate from original calling workloads."""
from call_calibration_protocol import Case, COUNTS, SEEDS, word


def oracle(seed, count):
    value = seed
    for index in range(count):
        value = ((value ^ 0x8100) + index + 3) & 0xFFFF
    return value


def cases(workload):
    if workload != 'xor':
        raise ValueError(workload)
    for seed in SEEDS:
        for count in COUNTS:
            yield Case(f'seed_{seed}_count_{count}', word(seed) + bytes((count,)),
                       word(oracle(seed, count)), count=count)
    yield Case('canonical_seed_65535_count_255', word(65535) + bytes((255,)), word(2173), count=255)


def required_input_offsets(workload, case):
    if workload != 'xor':
        raise ValueError(workload)
    return (0, 1, 2)


assert oracle(65535, 255) == 2173
assert oracle(0, 8) == 52
assert oracle(33023, 3) == 523
assert oracle(32768, 127) == 9150
assert oracle(255, 254) == 31612
