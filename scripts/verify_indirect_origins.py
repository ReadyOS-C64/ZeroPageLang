"""Check the R320 conditional pointer report against assembled Spreadsheet code."""
import argparse
from collections import Counter
import json
from pathlib import Path
import re
import subprocess

from verify_static_calls import ROOT, command_tool, labels, sha


def replay(args, target, name, baseline):
    path = args.images / (name + '.prg')
    source = ROOT / 'sampleapps/spreadsheet' / (target + '.zp64')
    assembly = Path(str(path) + '.asm')
    symbols = Path(str(path) + '.labels')
    assert sha(path) == baseline['sha256'][0] and sha(assembly) == baseline['asm_sha256']
    lines = assembly.read_text().splitlines()
    table = labels(symbols)
    raw = subprocess.check_output([args.probe.resolve(), source, assembly, symbols])
    rows = json.loads(raw)
    sites = {k: s.strip() for k, s in enumerate(lines, 1)
             if re.match(r'^\s*\w+\s+\([^)]+\),y\s*$',s)}
    assert len(sites) == sum(baseline['indirect_y_by_owner'].values()) == len(rows)
    assert sites == {r['line']: r['instruction'] for r in rows}
    # The previous inventory kept the last owner after a section ended.
    # Derive membership afresh, including the standalone console runtime.
    owner='unbound'
    by_line={}
    for k,line in enumerate(lines,1):
        if line.startswith('; zeropage_section_begin '):
            owner=line.split('owner=')[1].split()[0].removeprefix('function:')
        if line.startswith('; zeropage_section_end '):
            owner='unbound'
        if k in sites:
            by_line[k]=owner
    assert by_line=={r['line']:r['owner'] for r in rows}
    folder = args.output / target
    folder.mkdir(parents=True,exist_ok=True)
    listing, image = folder/'trial.lst', folder/'trial.prg'
    subprocess.run([command_tool('ZEROPAGE_64TASS','64tass','64tass'), '-q', '--m65xx',
                    '--cbm-prg','--line-numbers','-L',listing,'-o',image,assembly],check=True)
    assert sha(image) == sha(path)
    pcs = {int(k):int(addr,16) for k,addr in re.findall(
        r'^(\d+)\s+\.([a-f0-9]+)\t[0-9a-f]{2}',listing.read_text(),re.M)}
    plan = folder/'sites.txt'
    nsites = binary = decimal = 0
    with plan.open('w') as stream:
        for r in rows:
            r['pc'] = pcs[r['line']]
            if r['status'] != 'conditional':
                continue
            nsites += 1
            seq = lines[r['setup_line']-1:r['line']-1]
            low,high = r['offset']['first'],r['offset']['last']
            index = stride = 0
            if low != high:
                assert low == 0 and high in (255,510)
                stride = high // 255
                # Identify the actual ABS load of the changing byte from the assembly.
                choices = [s.strip()[4:] for s in seq if s.strip().startswith('lda ')
                           and not s.strip().startswith(('lda #','lda zeropage_', 'lda ('))
                           and s.strip()[4:] != r['carrier']]
                assert len(choices)==1, (r,choices)
                index = table[choices[0]]
                r['index_source'] = choices[0]
            first,last = r['binary'].values()
            assert first == r['base']+low+r['y'] and last == r['base']+high+r['y']
            assert last < baseline['bounds'][0] or first >= baseline['bounds'][1]
            df,dl = r['decimal'].values() if r['decimal'] else (1,0)
            count = 256 if index else 1
            binary += count
            decimal += count if df<=dl else 0
            print(pcs[r['setup_line']],r['pc'],table[r['carrier']],r['base'],index,
                  stride,low,r['y'],first,last,df,dl,file=stream)
    result = subprocess.check_output([args.oracle.resolve(),path,plan],text=True)
    assert list(map(int,result.split())) == [nsites,binary,decimal]
    original = assembly.read_text()
    mutations = {}
    for key, before, after, owner in [
        ('low_byte', 'lda #<app_run_view+0', 'lda #<app_run_view+1', 'grid_move'),
        ('carrier_write', 'sta grid_move_old_row', 'sta grid_move_view', 'grid_move'),
        ('high_carry', 'adc zeropage_ptr_value+1','adc zeropage_ptr_value','expression_reduce'),
        ('slot', 'zeropage_ptr_tmp = $fb', 'zeropage_ptr_tmp = $fd', 'expression_calculate'),
    ]:
        bad = folder/(key+'.asm')
        assert before in original
        bad.write_text(original.replace(before,after))
        damaged = json.loads(subprocess.check_output([args.probe.resolve(),source,bad,symbols]))
        def covered(items):
            return sum(r['owner']==owner and r['status']=='conditional' for r in items)
        mutations[key] = [covered(rows),covered(damaged)]
        assert covered(damaged) < covered(rows), key
    return dict(target=target,prg_sha256=sha(path),assembly_sha256=sha(assembly),
                source_sha256=sha(source),labels_sha256=sha(symbols),plan_sha256=sha(plan),
                counts=Counter(r['status'] for r in rows),binary=binary,decimal=decimal,
                mutations=mutations,rows=rows)


def main():
    if not __debug__:
        raise SystemExit('Run with assertions enabled')
    parser=argparse.ArgumentParser(description=__doc__)
    for key in ['images','probe','oracle','output']:
        parser.add_argument('--'+key,required=True,type=Path)
    args=parser.parse_args()
    trial=ROOT/'AgentWorking/optimization/round319-sheet-trial.json'
    sources=['src/cli.zig','src/indirect_probe.zig','src/codegen/tass64/indirect_origins.zig',
             'scripts/verify_indirect_origins.py','tests/perf/indirect_origins_peddle.cpp']
    targets=[('standalone','standalone'),('readyos','zsheet')]
    rows=[replay(args,t,n,b) for (t,n),b in zip(targets,json.loads(trial.read_text())['peddle'],strict=True)]
    record=dict(kind='conditional_analysis',sources={s:sha(ROOT/s)for s in sources},
                baseline_sha256=sha(trial),probe_sha256=sha(args.probe),oracle_sha256=sha(args.oracle),
                images=rows)
    (args.output/'report.json').write_text(json.dumps(record,indent=2)+'\n')
    for r in rows:
        print(r['target'],r['counts'],r['binary'],r['decimal'],r['mutations'])


if __name__=='__main__':
    main()
