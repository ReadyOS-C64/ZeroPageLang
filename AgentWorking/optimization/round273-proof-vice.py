"""Settled normal CLI candidate interactive batch after full checks."""
import json,os,subprocess,re,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round273');out=w/'vice';out.mkdir(exist_ok=True);rows=[];files=[Path(__file__)]
assert 'All 1715 tests passed.' in (w/'unit-root.log').read_text()
assert json.loads((w/'native-proof.json').read_text())['pairs']==1656358
assert json.loads((w/'controls.json').read_text())['status']=='green'
assert json.load(open(w/'source-binding-proof.json'))['status']=='green'
assert json.load(open(w/'adverse/proof.json'))['status']=='green'
for name in ('original','idiomatic'):
 image=Path(next(r for r in json.load(open(w/'discovery.json'))['rows']if r['name']=='tictactoe_'+name)['after']);template=Path('build/opt-after/round260/vice')/(name+'.vice.yaml');plan=out/(name+'.vice.yaml');text=template.read_text();text=re.sub(r'(?m)^    autostart_prg: .+$','    autostart_prg: '+json.dumps(str(image.resolve())),text);text=text.replace('plan_id: zeropage_sample_tictactoe','plan_id: zeropage_r271_inline_'+name);plan.write_text(text)
 env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools',PATH='/opt/homebrew/Cellar/vice/3.10/bin:'+os.environ['PATH']);q=subprocess.run(['dotnet','build/vice-harness/ViceTasks.Binary/bin/Debug/net8.0/ViceTasks.Binary.dll','run-plan','--plan',str(plan.resolve()),'--no-tui','--close-vice'],capture_output=True,text=True,env=env);log=out/(name+'.log');log.write_text(q.stdout+q.stderr);q.check_returncode();response=json.loads(q.stdout);manifest=Path(response['Manifest']);m=json.loads(manifest.read_text(encoding='utf-8-sig'));assert response['Status']==m['status']=='success'and not m['degraded_steps']and all(s['status']=='ok'for s in m['steps']);rows.append(dict(name=name,artifact=str(image),artifact_sha256=sha(image),plan=str(plan),manifest=str(manifest),steps=len(m['steps'])));files.extend([image,plan,log,manifest]);print(name,'normal candidate interactive VICE green',len(m['steps']),flush=True)
(out/'proof.json').write_text(json.dumps(dict(status='green',scope='Actual source-bound checked normal CLI candidate; installed only after final frozen audit.',rows=rows,steps=sum(r['steps']for r in rows),method='One settled batch of original compiler-generated interactive scenarios on actual normal CLI candidate images, normal IRQ/KERNAL/keyboard: invalid move,2playerwins/draws,AIwins/deaddraw,screen/color/border. Application source never changed. Original source/native loop, ownership, alias, observer and liveness certificates remain mandatory; this batch checks actual ROM/IRQ behavior.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n')
