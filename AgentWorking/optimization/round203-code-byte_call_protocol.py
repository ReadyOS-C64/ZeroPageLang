"""Independent wrapping-byte oracles shared by static/stack calling benchmarks."""
from call_calibration_protocol import Case, COUNTS, SAMPLES, word
WORKLOADS = ('byte_branch', 'byte_nested')
def oracle(workload, seed, sample, count):
    if workload == 'byte_branch':
        # Independent sum over the selector sequence, rather than the helper calls.
        return (seed + sum(3 if x < 64 else 17 if x < 160 else 29
                           for x in ((sample + 9*i) & 255 for i in range(count)))) & 255
    if workload == 'byte_nested':
        selectors = ((sample + 9*i) & 255 for i in range(count))
        return (seed + sum(x + (40 if x < 128 else 54) for x in selectors)) & 255
    raise ValueError(workload)
def cases(workload):
    if workload not in WORKLOADS: raise ValueError(workload)
    for a, seed in enumerate(SAMPLES):
        for b, sample in enumerate(SAMPLES):
            count = COUNTS[(5*a+b) % len(COUNTS)]
            yield Case(f'seed_{seed}_sample_{sample}_count_{count}', bytes((seed,sample,count)),
                       word(oracle(workload,seed,sample,count)),count=count)
    yield Case('canonical_seed_255_sample_159_count_255',bytes((255,159,255)),
               word(oracle(workload,255,159,255)),count=255)
def required_input_offsets(workload, case):
    return (0,2) if case.count == 0 else (0,1,2)
