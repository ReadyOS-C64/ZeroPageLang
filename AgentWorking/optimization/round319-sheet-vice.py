"""Replay a small division worksheet on private copies of both trial disks."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'scripts'))
from build_spreadsheet import resolve_tool
from verify_static_calls import sha


def replay(src, folder, target, name, disk, runner):
    # Keep directory order and sector links. Replace only full, unique
    # 254-byte data chunks and read back the entire file through c1541.
    prg = folder/'trial.prg'
    before, after = (src/(name+'.prg')).read_bytes(), prg.read_bytes()
    assert len(before) == len(after) and src != folder
    data = bytearray((src/disk).read_bytes())
    changed = []
    for i in range(0, len(before), 254):
        a, b = before[i:i+254], after[i:i+254]
        if a == b:
            continue
        assert len(a) == 254 and data.count(a) == 1
        j = data.index(a)
        assert j % 256 == 2
        data[j:j+254] = b
        changed.append(j//256)
    assert 1 <= len(changed) <= 2
    (folder/disk).write_bytes(data)
    shutil.copyfile(src/'sheet-examples.d81',folder/'sheet-examples.d81')
    extract = folder/'readback.prg'
    extract.unlink(missing_ok=True)
    tool = resolve_tool('ZEROPAGE_C1541','bin/c1541','c1541')
    subprocess.run([tool,folder/disk,'-read','zsheet',extract],check=True,stdout=sys.stderr)
    assert extract.read_bytes() == after
    plan = folder/'trial.vice.yaml'
    text = (src/(target+'.vice.yaml')).read_text().split('  - id: move_to_d1')[0]
    text = text.replace(str(src),str(folder)).replace('zeropage_sheet_', 'zeropage_trial_divide_')
    text = text.replace('66, 49, 43, 56, 13','66, 49, 47, 51, 13').replace('1+8','1/3')
    text = text.replace('1244, "end": 1245, "equals_hex": "b2 b9"', '1245, "end": 1245, "equals_hex": "b7"')
    assert '1/3' in text and 'b7' in text and str(folder/disk) in text
    plan.write_text(text)
    q = subprocess.run([os.getenv('ZEROPAGE_DOTNET','dotnet'),runner,'run-plan','--plan',plan,
                        '--no-tui','--close-vice'],capture_output=True,text=True)
    (folder/'run.log').write_text(q.stdout+q.stderr)
    q.check_returncode()
    response = json.loads(q.stdout)
    manifest = Path(response['Manifest'])
    m = json.loads(manifest.read_text(encoding='utf-8-sig'))
    assert response['Status'] == m['status'] == 'success' and not m['degraded_steps']
    assert len(m['steps']) == 15 and all(s['status']=='ok' for s in m['steps'])
    return dict(target=target,steps=len(m['steps']),manifest=sha(manifest),prg=sha(extract),
                plan=sha(plan),disk=sha(folder/disk),changed_sectors=changed)


if __name__ == '__main__':
    if not __debug__:
        raise SystemExit('Use Python with assertions enabled')
    parser = argparse.ArgumentParser(description=__doc__)
    for arg in ('images','output','runner'):
        parser.add_argument('--'+arg,required=True,type=Path)
    args = parser.parse_args()
    jobs = [('standalone','standalone','zeropage-sheet.d64'),
            ('readyos','zsheet','readyos-zeropage-sheet.d81')]
    print(json.dumps([replay(args.images.resolve(),args.output.resolve()/name,target,name,disk,args.runner)
                      for target,name,disk in jobs],indent=2))
