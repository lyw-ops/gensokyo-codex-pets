"""Build the local native observer shell from an explicitly supplied reviewed frame source."""
from pathlib import Path
import argparse,hashlib,json,plistlib,shutil,subprocess
from import_standing import verify_package, BASE_SHA
# The execution-v1 manifest carrying the maintainer's approval (2026-11-12).
EXECUTION_MANIFEST='fa4632767ba71939a4fdbb81e04ffe7972848e4cc4329dbcfe1e82da4a52be88'

def main():
    p=argparse.ArgumentParser()
    p.add_argument('--source',type=Path,required=True)
    p.add_argument('--icon',type=Path,required=True)
    p.add_argument('--annoyed',type=Path,required=True,help='Reviewed transparent frown/anger-mark PNG')
    p.add_argument('--standing',type=Path,required=True,help='Approved exact standing-loop package from import_standing.py')
    p.add_argument('--work-tier-1',type=Path,help='Visually approved exact 596px task_1 eating-keyframes work-eating package')
    p.add_argument('--work-tier-2',type=Path,help='Visually approved exact 596px task_2 eating-keyframes work-eating package')
    p.add_argument('--work-tier-3',type=Path,help='Visually approved exact 596px task_3 eating-keyframes work-eating package')
    p.add_argument('--work-tier-4',type=Path,help='Visually approved exact 596px task_4 eating-keyframes work-eating package')
    p.add_argument('--work-tier-5',type=Path,help='Visually approved exact 596px task_5 eating-keyframes work-eating package')
    p.add_argument('--tea-break',type=Path,help='Exact 596px tea_break-v1 package shown after a round of work')
    p.add_argument('--kotatsu',type=Path,help='Exact 596px kotatsu_break-v1 package shown instead of the tea break from December to February')
    p.add_argument('--break-dango',type=Path,help='Exact 596px dango_break-v1 package: the break after work in spring, chosen by chance over the tea')
    p.add_argument('--break-ice',type=Path,help='Exact 596px ice_break-v1 package: the break after work in summer, chosen by chance over the tea')
    p.add_argument('--break-potato',type=Path,help='Exact 596px potato_break-v1 package: the break after work in autumn, chosen by chance over the tea')
    p.add_argument('--orbs',type=Path,help='Exact 596px yinyang_orbs-v1 overlay: two orbs that float beside her while four or more tasks run')
    p.add_argument('--work-interlude',type=Path,help='Exact 596px work_interludes-v1 pose table: writing talismans, counting the offerings, nodding off in light work')
    p.add_argument('--guest',type=Path,help='Exact 596px marisa_tea-v1 overlay: Marisa drops in on the tea after work and gets a cup poured')
    p.add_argument('--break-sake',type=Path,help='Exact 596px sake_break-v1 package: the evening drink after work from seven until midnight, chosen by chance')
    p.add_argument('--yawn',type=Path,help='Exact 1254px standing yawn-v2 pose table')
    p.add_argument('--droop',type=Path,help='Exact 1254px standing droop-v2 pose table shown once when the observed work fails')
    p.add_argument('--gohei',type=Path,help='Exact 1254px standing gohei-v2 pose table drawn on the fourth click of her standing pose')
    p.add_argument('--stretch',type=Path,help='Exact 1254px standing stretch-v1 pose table shown once she is on her feet after a round of real work')
    p.add_argument('--delight',type=Path,help='Exact 1254px standing delight-v1 pose table shown for a milestone visitor of the day')
    p.add_argument('--omikuji',type=Path,help='Exact 1254px standing omikuji-v1 pose table for the fortune drawn by the first click of the day')
    p.add_argument('--rebattle',type=Path,help='Exact 1254px standing rebattle-v1 pose table shown when work restarts soon after a failure')
    p.add_argument('--execution',type=Path,help='Exact 1254px standing execution-v1 pose table: the Fantasy Seal now and then on the fourth quick click (needs --gohei)')
    p.add_argument('--float',type=Path,help='Exact 1254px standing float-v1 pose table shown while she is dragged')
    p.add_argument('--sweep',type=Path,help='Exact 1254px standing sweep-v1 pose table for sweeping the grounds')
    p.add_argument('--sit',type=Path,help='Exact 1254px standing sit-v2 pose table shown by the display bridge before and after its smoke')
    p.add_argument('--poof',type=Path,help='poof-v1 display-bridge smoke drawings')
    p.add_argument('--out',type=Path,required=True)
    p.add_argument('--slouch',type=Path,help='Reviewed optional double-cheek package')
    p.add_argument('--sleep',type=Path,help='Selected static sleep package, preview only')
    p.add_argument('--sleep-chain',action='store_true',help='Use five-pose compressed preview with --sleep; never production')
    p.add_argument('--night-sleep',type=Path,help='night_sleep-v2 pose table: she sleeps at the low table late at night')
    p.add_argument('--preview',action='store_true',help='Separate preview app identity and preferences; never replaces the installed app')
    a=p.parse_args();source=a.source.resolve();app=a.out.resolve()
    assert not app.exists(), 'Refuse to overwrite a built app'
    assert source not in app.parents and app not in source.parents
    sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
    expected='e622ed0123ece85248f82d2b08476e03a81c2e0eeb2e32304834d679f7457da8'
    assert sha(source/'source.json')==expected
    manifest=json.loads((source/'source.json').read_text())
    for record in [manifest['base']]+manifest['frames']:
        assert sha(source/record['file'])==record['sha256']
    reaction_sha='314f34dcb6d5dbba04555f5996ec3f612e0dc65e7f0c080a027eee1093ccbd3f'
    assert sha(a.annoyed)==reaction_sha, 'Unreviewed annoyed artwork'
    verify_package(a.standing)
    assert a.standing.resolve() not in app.parents and app not in a.standing.resolve().parents
    if a.work_tier_1:
        tier1=a.work_tier_1.resolve()
        assert tier1 not in app.parents and app not in tier1.parents
        expected_tier1_manifest='93cc28dd3dd1ff481d0534ded79462bddbe7cf00990c5a92f807e295fa461689'
        assert sha(tier1/'source.json')==expected_tier1_manifest, 'Unreviewed task_1 manifest'
        tm=json.loads((tier1/'source.json').read_text())
        assert tm['exact_frame_source_version']==1 and tm['character']=='reimu'
        assert tm['state_set']=='eating' and tm['state']=='task_1'
        assert tm['canvas']=={'width':596,'height':596}
        assert tm['playback']=={'fps':10,'frame_count':24,'loop':True}
        assert tm['base']=={'file':'base.png','sha256':'8dd9ff95bcfc2a891c997564496097328ec800d83b887ed08b54a608fe410e0e'}
        assert len(tm['frames'])==24 and sha(tier1/'base.png')==tm['base']['sha256']
        for i,record in enumerate(tm['frames']):
            assert record['file']==f'frames/frame_{i:03d}.png' and record['duration_ms']==100
            assert sha(tier1/record['file'])==record['sha256']
        assert tm['frames'][0]['sha256']==tm['base']['sha256']==tm['frames'][-1]['sha256']
    if a.work_tier_2:
        tier2=a.work_tier_2.resolve()
        assert tier2 not in app.parents and app not in tier2.parents
        expected_tier2_manifest='a378809c6be6175c11ea1f8affb5e8bd09a9e3f061e6bdad106c7233574fec46'
        assert sha(tier2/'source.json')==expected_tier2_manifest, 'Unreviewed task_2 manifest'
        tm=json.loads((tier2/'source.json').read_text())
        assert tm['exact_frame_source_version']==1 and tm['character']=='reimu'
        assert tm['state_set']=='eating' and tm['state']=='task_2'
        assert tm['canvas']=={'width':596,'height':596}
        assert tm['playback']=={'fps':10,'frame_count':16,'loop':True}
        assert tm['base']=={'file':'base.png','sha256':'0251947e0ca94f0ba0fa4b724d37fac242c86ba4de9591bb558c226ad4904cfe'}
        assert len(tm['frames'])==16 and sha(tier2/'base.png')==tm['base']['sha256']
        for i,record in enumerate(tm['frames']):
            assert record['file']==f'frames/frame_{i:03d}.png' and record['duration_ms']==100
            assert sha(tier2/record['file'])==record['sha256']
        assert tm['frames'][0]['sha256']==tm['base']['sha256']==tm['frames'][-1]['sha256']
    if a.work_tier_3:
        tier3=a.work_tier_3.resolve()
        assert tier3 not in app.parents and app not in tier3.parents
        expected_tier3_manifest='bde3db8fb4a26fcacd2cf23b9f880542f00747c5bff937680c9cf3e156409d95'
        assert sha(tier3/'source.json')==expected_tier3_manifest, 'Unreviewed task_3 manifest'
        tm=json.loads((tier3/'source.json').read_text())
        assert tm['exact_frame_source_version']==1 and tm['character']=='reimu'
        assert tm['state_set']=='eating' and tm['state']=='task_3'
        assert tm['canvas']=={'width':596,'height':596}
        assert tm['playback']=={'fps':10,'frame_count':24,'loop':True}
        assert tm['base']=={'file':'base.png','sha256':'45c212c88bd39053bb351d5f7bdf8da5d1a95ca743c532232290288927a2a9ff'}
        assert len(tm['frames'])==24 and sha(tier3/'base.png')==tm['base']['sha256']
        for i,record in enumerate(tm['frames']):
            assert record['file']==f'frames/frame_{i:03d}.png' and record['duration_ms']==100
            assert sha(tier3/record['file'])==record['sha256']
        assert tm['frames'][0]['sha256']==tm['base']['sha256']==tm['frames'][-1]['sha256']
    if a.work_tier_4:
        tier4=a.work_tier_4.resolve()
        assert tier4 not in app.parents and app not in tier4.parents
        expected_tier4_manifest='88e3b6f3fb5a67089efbe02d1b59d2d5f2dde5474ee6d9dc1b584b25b474260a'
        assert sha(tier4/'source.json')==expected_tier4_manifest, 'Unreviewed task_4 manifest'
        tm=json.loads((tier4/'source.json').read_text())
        assert tm['exact_frame_source_version']==1 and tm['character']=='reimu'
        assert tm['state_set']=='eating' and tm['state']=='task_4'
        assert tm['canvas']=={'width':596,'height':596}
        assert tm['playback']=={'fps':10,'frame_count':24,'loop':True}
        assert tm['base']=={'file':'base.png','sha256':'9f0b18946eca4c7c0d27a8dbbd5f966da615867913d8e91c8454dd629de0b238'}
        assert len(tm['frames'])==24 and sha(tier4/'base.png')==tm['base']['sha256']
        for i,record in enumerate(tm['frames']):
            assert record['file']==f'frames/frame_{i:03d}.png' and record['duration_ms']==100
            assert sha(tier4/record['file'])==record['sha256']
        assert tm['frames'][0]['sha256']==tm['base']['sha256']==tm['frames'][-1]['sha256']
    if a.work_tier_5:
        tier5=a.work_tier_5.resolve()
        assert tier5 not in app.parents and app not in tier5.parents
        expected_tier5_manifest='b032d715f96a6e9790c25233d0e9ad39d9fa5107492510c5ca78bcf42e1e22bf'
        assert sha(tier5/'source.json')==expected_tier5_manifest, 'Unreviewed task_5 manifest'
        tm=json.loads((tier5/'source.json').read_text())
        assert tm['exact_frame_source_version']==1 and tm['character']=='reimu'
        assert tm['state_set']=='eating' and tm['state']=='task_5'
        assert tm['canvas']=={'width':596,'height':596}
        assert tm['playback']=={'fps':10,'frame_count':24,'loop':True}
        assert tm['base']=={'file':'base.png','sha256':'ffd3752c4cdf333a88dc70e766dc4fbdf584662bb242365b3a3ff8a2860f8342'}
        assert len(tm['frames'])==24 and sha(tier5/'base.png')==tm['base']['sha256']
        for i,record in enumerate(tm['frames']):
            assert record['file']==f'frames/frame_{i:03d}.png' and record['duration_ms']==100
            assert sha(tier5/record['file'])==record['sha256']
        assert tm['frames'][0]['sha256']==tm['base']['sha256']==tm['frames'][-1]['sha256']
    if a.poof:
        poof=a.poof.resolve()
        assert poof not in app.parents and app not in poof.parents
        assert sha(poof/'source.json')=='d3b34ce9abc88441b5356402652b359d692757414fbc196c650af10dde14d6ff', 'Unpinned poof manifest'
        pm=json.loads((poof/'source.json').read_text())
        assert pm['effect_source_version']==1 and pm['kind']=='display_bridge' and pm['name']=='poof' and pm['canvas']==596
        assert [f['file'] for f in pm['frames']]==[f'frames/puff_{i}.png' for i in range(4)]
        for record in pm['frames']:
            assert sha(poof/record['file'])==record['sha256']
    if a.yawn:
        yawn=a.yawn.resolve()
        assert yawn not in app.parents and app not in yawn.parents
        assert sha(yawn/'source.json')=='11c3267c0ea19360e77e04df62d83fb1c7a2307872ececbdcb6a60ac2040656b', 'Unpinned yawn manifest'
        ym=json.loads((yawn/'source.json').read_text())
        assert ym['exact_frame_source_version']==1 and ym['character']=='reimu'
        assert ym['state_set']=='standing_actions' and ym['state']=='yawn'
        assert ym['canvas']=={'width':1254,'height':1254}
        assert ym['playback']=={'fps':10,'frame_count':5,'loop':True}
        assert ym['base']=={'file':'base.png','sha256':BASE_SHA} and sha(yawn/'base.png')==BASE_SHA, 'Yawn must start from the approved standing still'
        assert len(ym['frames'])==5
        for i,record in enumerate(ym['frames']):
            assert record['file']==f'frames/frame_{i:03d}.png' and record['duration_ms']==100
            assert sha(yawn/record['file'])==record['sha256']
        assert ym['frames'][0]['sha256']==BASE_SHA==ym['frames'][-1]['sha256']
    if a.droop:
        droop=a.droop.resolve()
        assert droop not in app.parents and app not in droop.parents
        assert sha(droop/'source.json')=='7822018527a4b8a05fa98d718afd738b4a9f99032aa4768c40a478b440a852a3', 'Unpinned droop manifest'
        dm=json.loads((droop/'source.json').read_text())
        assert dm['exact_frame_source_version']==1 and dm['character']=='reimu'
        assert dm['state_set']=='standing_actions' and dm['state']=='droop'
        assert dm['canvas']=={'width':1254,'height':1254}
        assert dm['playback']=={'fps':10,'frame_count':5,'loop':True}
        assert dm['base']=={'file':'base.png','sha256':BASE_SHA} and sha(droop/'base.png')==BASE_SHA, 'Droop must start from the approved standing still'
        assert len(dm['frames'])==5
        for i,record in enumerate(dm['frames']):
            assert record['file']==f'frames/frame_{i:03d}.png' and record['duration_ms']==100
            assert sha(droop/record['file'])==record['sha256']
        assert dm['frames'][0]['sha256']==BASE_SHA==dm['frames'][-1]['sha256']
    if a.gohei:
        gohei=a.gohei.resolve()
        assert gohei not in app.parents and app not in gohei.parents
        assert sha(gohei/'source.json')=='4eb59b2d8fc5d58abad76f96d079031df0118e47e7d37f3012cfc7d571f73b68', 'Unpinned gohei manifest'
        gm=json.loads((gohei/'source.json').read_text())
        assert gm['exact_frame_source_version']==1 and gm['character']=='reimu'
        assert gm['state_set']=='standing_actions' and gm['state']=='gohei'
        assert gm['canvas']=={'width':1254,'height':1254}
        assert gm['playback']=={'fps':10,'frame_count':5,'loop':True}
        assert gm['base']=={'file':'base.png','sha256':BASE_SHA} and sha(gohei/'base.png')==BASE_SHA, 'Gohei must start from the approved standing still'
        assert len(gm['frames'])==5
        for i,record in enumerate(gm['frames']):
            assert record['file']==f'frames/frame_{i:03d}.png' and record['duration_ms']==100
            assert sha(gohei/record['file'])==record['sha256']
        assert gm['frames'][0]['sha256']==BASE_SHA==gm['frames'][-1]['sha256']
    if a.stretch:
        stretch=a.stretch.resolve()
        assert stretch not in app.parents and app not in stretch.parents
        assert sha(stretch/'source.json')=='9f7865f2f26984df11e2d853ea746351d73429d81b9dd3ddf76ac772185e90d1', 'Unpinned stretch manifest'
        xm=json.loads((stretch/'source.json').read_text())
        assert xm['exact_frame_source_version']==1 and xm['character']=='reimu'
        assert xm['state_set']=='standing_actions' and xm['state']=='stretch'
        assert xm['canvas']=={'width':1254,'height':1254}
        assert xm['playback']=={'fps':10,'frame_count':5,'loop':True}
        assert xm['base']=={'file':'base.png','sha256':BASE_SHA} and sha(stretch/'base.png')==BASE_SHA, 'Stretch must start from the approved standing still'
        assert len(xm['frames'])==5
        for i,record in enumerate(xm['frames']):
            assert record['file']==f'frames/frame_{i:03d}.png' and record['duration_ms']==100
            assert sha(stretch/record['file'])==record['sha256']
        assert xm['frames'][0]['sha256']==BASE_SHA==xm['frames'][-1]['sha256']
    if a.delight:
        delight=a.delight.resolve()
        assert delight not in app.parents and app not in delight.parents
        assert sha(delight/'source.json')=='70bb3b753d370ff243c08eec8abf80ea9e5dc672eac1f38003dbc5bcade8b815', 'Unpinned delight manifest'
        dlm=json.loads((delight/'source.json').read_text())
        assert dlm['exact_frame_source_version']==1 and dlm['character']=='reimu'
        assert dlm['state_set']=='standing_actions' and dlm['state']=='delight'
        assert dlm['canvas']=={'width':1254,'height':1254}
        assert dlm['playback']=={'fps':10,'frame_count':5,'loop':True}
        assert dlm['base']=={'file':'base.png','sha256':BASE_SHA} and sha(delight/'base.png')==BASE_SHA, 'Delight must start from the approved standing still'
        assert len(dlm['frames'])==5
        for i,record in enumerate(dlm['frames']):
            assert record['file']==f'frames/frame_{i:03d}.png' and record['duration_ms']==100
            assert sha(delight/record['file'])==record['sha256']
        assert dlm['frames'][0]['sha256']==BASE_SHA==dlm['frames'][-1]['sha256']
    if a.omikuji:
        omikuji=a.omikuji.resolve()
        assert omikuji not in app.parents and app not in omikuji.parents
        assert sha(omikuji/'source.json')=='bfee36eb4187d8ef9a67cad59350dc21562465abf79ec0457daf127c462b704e', 'Unpinned omikuji manifest'
        omm=json.loads((omikuji/'source.json').read_text())
        assert omm['exact_frame_source_version']==1 and omm['character']=='reimu'
        assert omm['state_set']=='standing_actions' and omm['state']=='omikuji'
        assert omm['canvas']=={'width':1254,'height':1254}
        assert omm['playback']=={'fps':10,'frame_count':5,'loop':True}
        assert omm['base']=={'file':'base.png','sha256':BASE_SHA} and sha(omikuji/'base.png')==BASE_SHA, 'Omikuji must start from the approved standing still'
        assert len(omm['frames'])==5
        for i,record in enumerate(omm['frames']):
            assert record['file']==f'frames/frame_{i:03d}.png' and record['duration_ms']==100
            assert sha(omikuji/record['file'])==record['sha256']
        assert omm['frames'][0]['sha256']==BASE_SHA==omm['frames'][-1]['sha256']
    if a.rebattle:
        rebattle=a.rebattle.resolve()
        assert rebattle not in app.parents and app not in rebattle.parents
        assert sha(rebattle/'source.json')=='19cd2ae1ab5172bb04416e2e432f06c9960d3c88b4b985d3b1083f561d0f7c05', 'Unpinned rebattle manifest'
        rbm=json.loads((rebattle/'source.json').read_text())
        assert rbm['exact_frame_source_version']==1 and rbm['character']=='reimu'
        assert rbm['state_set']=='standing_actions' and rbm['state']=='rebattle'
        assert rbm['canvas']=={'width':1254,'height':1254}
        assert rbm['playback']=={'fps':10,'frame_count':5,'loop':True}
        assert rbm['base']=={'file':'base.png','sha256':BASE_SHA} and sha(rebattle/'base.png')==BASE_SHA, 'Rebattle must start from the approved standing still'
        assert len(rbm['frames'])==5
        for i,record in enumerate(rbm['frames']):
            assert record['file']==f'frames/frame_{i:03d}.png' and record['duration_ms']==100
            assert sha(rebattle/record['file'])==record['sha256']
        assert rbm['frames'][0]['sha256']==BASE_SHA==rbm['frames'][-1]['sha256']
    if a.execution:
        assert a.gohei, 'The execution starts with the gohei poses; build it with --gohei'
        execution=a.execution.resolve()
        assert execution not in app.parents and app not in execution.parents
        assert sha(execution/'source.json')==EXECUTION_MANIFEST, 'Unpinned execution manifest'
        exm=json.loads((execution/'source.json').read_text())
        assert exm['exact_frame_source_version']==1 and exm['character']=='reimu'
        assert exm['state_set']=='standing_actions' and exm['state']=='execution'
        assert exm['canvas']=={'width':1254,'height':1254}
        assert exm['playback']=={'fps':10,'frame_count':8,'loop':True}
        assert exm['base']=={'file':'base.png','sha256':BASE_SHA} and sha(execution/'base.png')==BASE_SHA, 'The execution must start from the approved standing still'
        assert len(exm['frames'])==8
        for i,record in enumerate(exm['frames']):
            assert record['file']==f'frames/frame_{i:03d}.png' and record['duration_ms']==100
            assert sha(execution/record['file'])==record['sha256']
        assert exm['frames'][0]['sha256']==BASE_SHA==exm['frames'][-1]['sha256']
        gohei_frames=json.loads((a.gohei.resolve()/'source.json').read_text())['frames']
        assert [f['sha256'] for f in exm['frames'][1:4]]==[f['sha256'] for f in gohei_frames[1:4]], 'Execution poses 1-3 must be the approved gohei poses'
    if a.float:
        float=a.float.resolve()
        assert float not in app.parents and app not in float.parents
        assert sha(float/'source.json')=='8038a93daee5e369998fdacb6f1d34cc22e586af80401e221b532c693191a967', 'Unpinned float manifest'
        fm=json.loads((float/'source.json').read_text())
        assert fm['exact_frame_source_version']==1 and fm['character']=='reimu'
        assert fm['state_set']=='standing_actions' and fm['state']=='float'
        assert fm['canvas']=={'width':1254,'height':1254}
        assert fm['playback']=={'fps':10,'frame_count':4,'loop':True}
        assert fm['base']=={'file':'base.png','sha256':BASE_SHA} and sha(float/'base.png')==BASE_SHA, 'Float must start from the approved standing still'
        assert len(fm['frames'])==4
        for i,record in enumerate(fm['frames']):
            assert record['file']==f'frames/frame_{i:03d}.png' and record['duration_ms']==100
            assert sha(float/record['file'])==record['sha256']
        assert fm['frames'][0]['sha256']==BASE_SHA==fm['frames'][-1]['sha256']
    if a.sweep:
        sweep=a.sweep.resolve()
        assert sweep not in app.parents and app not in sweep.parents
        assert sha(sweep/'source.json')=='a1b164a21b1454da2a229251e15024e94b6fadeb109e83b4309311d807f14d21', 'Unpinned sweep manifest'
        sm=json.loads((sweep/'source.json').read_text())
        assert sm['exact_frame_source_version']==1 and sm['character']=='reimu'
        assert sm['state_set']=='standing_actions' and sm['state']=='sweep'
        assert sm['canvas']=={'width':1254,'height':1254}
        assert sm['playback']=={'fps':10,'frame_count':4,'loop':True}
        assert sm['base']=={'file':'base.png','sha256':BASE_SHA} and sha(sweep/'base.png')==BASE_SHA, 'Sweep must start from the approved standing still'
        assert len(sm['frames'])==4
        for i,record in enumerate(sm['frames']):
            assert record['file']==f'frames/frame_{i:03d}.png' and record['duration_ms']==100
            assert sha(sweep/record['file'])==record['sha256']
        assert sm['frames'][0]['sha256']==BASE_SHA==sm['frames'][-1]['sha256']
    if a.sit:
        sit=a.sit.resolve()
        assert sit not in app.parents and app not in sit.parents
        assert sha(sit/'source.json')=='9a0203470cd461d1ddbfc292f900cc5d910b2fda9ba3f284e5f2bd5b1eaeef44', 'Unpinned sit manifest'
        sm=json.loads((sit/'source.json').read_text())
        assert sm['exact_frame_source_version']==1 and sm['character']=='reimu'
        assert sm['state_set']=='standing_actions' and sm['state']=='sit'
        assert sm['canvas']=={'width':1254,'height':1254}
        assert sm['playback']=={'fps':10,'frame_count':5,'loop':True}
        assert sm['base']=={'file':'base.png','sha256':BASE_SHA} and sha(sit/'base.png')==BASE_SHA, 'Sit must start from the approved standing still'
        assert len(sm['frames'])==5
        for i,record in enumerate(sm['frames']):
            assert record['file']==f'frames/frame_{i:03d}.png' and record['duration_ms']==100
            assert sha(sit/record['file'])==record['sha256']
        assert sm['frames'][0]['sha256']==BASE_SHA==sm['frames'][-1]['sha256']
    if a.tea_break:
        tea=a.tea_break.resolve()
        assert tea not in app.parents and app not in tea.parents
        assert sha(tea/'source.json')=='819fd8441b6ec22ec13dd340a8a84494c2d326d9bdff4f3a821554bba8626eae', 'Unpinned tea_break manifest'
        tm=json.loads((tea/'source.json').read_text())
        assert tm['exact_frame_source_version']==1 and tm['character']=='reimu'
        assert tm['state_set']=='tea' and tm['state']=='tea_break'
        assert tm['canvas']=={'width':596,'height':596}
        assert tm['playback']=={'fps':10,'frame_count':48,'loop':True}
        assert tm['base']=={'file':'base.png','sha256':'66942d5ac94db46734ceac700d950c875de44419448c7c115ab111b927e54797'}
        assert len(tm['frames'])==48 and sha(tea/'base.png')==tm['base']['sha256']
        for i,record in enumerate(tm['frames']):
            assert record['file']==f'frames/frame_{i:03d}.png' and record['duration_ms']==100
            assert sha(tea/record['file'])==record['sha256']
        assert tm['frames'][0]['sha256']==tm['base']['sha256']==tm['frames'][-1]['sha256']
    if a.kotatsu:
        kot=a.kotatsu.resolve()
        assert kot not in app.parents and app not in kot.parents
        assert sha(kot/'source.json')=='85b22aab0e532fdb12c7200fe7ea2936d9833252fe6c8127dcf62412d26a2cc5', 'Unpinned kotatsu manifest'
        km=json.loads((kot/'source.json').read_text())
        assert km['exact_frame_source_version']==1 and km['character']=='reimu'
        assert km['state_set']=='tea' and km['state']=='kotatsu_break'
        assert km['canvas']=={'width':596,'height':596}
        assert km['playback']=={'fps':10,'frame_count':48,'loop':True}
        assert km['base']['file']=='base.png'
        assert len(km['frames'])==48 and sha(kot/'base.png')==km['base']['sha256']
        for i,record in enumerate(km['frames']):
            assert record['file']==f'frames/frame_{i:03d}.png' and record['duration_ms']==100
            assert sha(kot/record['file'])==record['sha256']
        assert km['frames'][0]['sha256']==km['base']['sha256']==km['frames'][-1]['sha256']
    if a.break_dango:
        sb_dango=a.break_dango.resolve()
        assert sb_dango not in app.parents and app not in sb_dango.parents
        assert sha(sb_dango/'source.json')=='ea3d8ef26603e95902c38b9096ec035133656a4e86fa4bded18a0e8c1678a940', 'Unpinned dango break manifest'
        sbm_dango=json.loads((sb_dango/'source.json').read_text())
        assert sbm_dango['exact_frame_source_version']==1 and sbm_dango['character']=='reimu'
        assert sbm_dango['state_set']=='tea' and sbm_dango['state']=='dango_break'
        assert sbm_dango['canvas']=={'width':596,'height':596}
        assert sbm_dango['playback']=={'fps':10,'frame_count':48,'loop':True}
        assert sbm_dango['base']['file']=='base.png'
        assert len(sbm_dango['frames'])==48 and sha(sb_dango/'base.png')==sbm_dango['base']['sha256']
        for i,record in enumerate(sbm_dango['frames']):
            assert record['file']==f'frames/frame_{i:03d}.png' and record['duration_ms']==100
            assert sha(sb_dango/record['file'])==record['sha256']
        assert sbm_dango['frames'][0]['sha256']==sbm_dango['base']['sha256']==sbm_dango['frames'][-1]['sha256']
    if a.break_ice:
        sb_ice=a.break_ice.resolve()
        assert sb_ice not in app.parents and app not in sb_ice.parents
        assert sha(sb_ice/'source.json')=='360171733632b862783ccd86a0d6630b7677b5e33d5f405f58198f45e7fec869', 'Unpinned ice break manifest'
        sbm_ice=json.loads((sb_ice/'source.json').read_text())
        assert sbm_ice['exact_frame_source_version']==1 and sbm_ice['character']=='reimu'
        assert sbm_ice['state_set']=='tea' and sbm_ice['state']=='ice_break'
        assert sbm_ice['canvas']=={'width':596,'height':596}
        assert sbm_ice['playback']=={'fps':10,'frame_count':48,'loop':True}
        assert sbm_ice['base']['file']=='base.png'
        assert len(sbm_ice['frames'])==48 and sha(sb_ice/'base.png')==sbm_ice['base']['sha256']
        for i,record in enumerate(sbm_ice['frames']):
            assert record['file']==f'frames/frame_{i:03d}.png' and record['duration_ms']==100
            assert sha(sb_ice/record['file'])==record['sha256']
        assert sbm_ice['frames'][0]['sha256']==sbm_ice['base']['sha256']==sbm_ice['frames'][-1]['sha256']
    if a.orbs:
        orbs=a.orbs.resolve()
        assert orbs not in app.parents and app not in orbs.parents
        assert sha(orbs/'source.json')=='e474c91243dace3d30ca2cb3f332f6b618876899953c1ae2419d0d0455b5176d', 'Unpinned orbs manifest'
        obm=json.loads((orbs/'source.json').read_text())
        assert obm['exact_frame_source_version']==1 and obm['character']=='reimu'
        assert obm['state_set']=='work_overlays' and obm['state']=='yinyang_orbs'
        assert obm['canvas']=={'width':596,'height':596}
        assert obm['playback']=={'fps':10,'frame_count':49,'loop':True}
        assert obm['base']['file']=='base.png'
        assert len(obm['frames'])==49 and sha(orbs/'base.png')==obm['base']['sha256']
        for i,record in enumerate(obm['frames']):
            assert record['file']==f'frames/frame_{i:03d}.png' and record['duration_ms']==100
            assert sha(orbs/record['file'])==record['sha256']
        assert obm['frames'][0]['sha256']==obm['base']['sha256']==obm['frames'][-1]['sha256']
    if a.work_interlude:
        wi=a.work_interlude.resolve()
        assert wi not in app.parents and app not in wi.parents
        assert sha(wi/'source.json')=='4cf91c230cc222bb70c61385ea5cd8674a2510dceedfb933cb47527e5a7934ab', 'Unpinned work-interlude manifest'
        wm=json.loads((wi/'source.json').read_text())
        assert wm['exact_frame_source_version']==1 and wm['character']=='reimu'
        assert wm['state_set']=='work_actions' and wm['state']=='work_interludes'
        assert wm['canvas']=={'width':596,'height':596}
        assert wm['playback']=={'fps':10,'frame_count':11,'loop':True}
        assert wm['base']['file']=='base.png' and len(wm['frames'])==11 and sha(wi/'base.png')==wm['base']['sha256']
        for i,record in enumerate(wm['frames']):
            assert record['file']==f'frames/frame_{i:03d}.png' and record['duration_ms']==100
            assert sha(wi/record['file'])==record['sha256']
        assert wm['frames'][0]['sha256']==wm['base']['sha256']==wm['frames'][-1]['sha256']
    if a.guest:
        guest=a.guest.resolve()
        assert guest not in app.parents and app not in guest.parents
        assert sha(guest/'source.json')=='cc4837d3ac50b40d25e8990a43651f1f922331639166351f1c560eac96eae672', 'Unpinned guest manifest'
        gm=json.loads((guest/'source.json').read_text())
        assert gm['exact_frame_source_version']==1 and gm['character']=='reimu'
        assert gm['state_set']=='guests' and gm['state']=='marisa_tea'
        assert gm['canvas']=={'width':596,'height':596}
        assert gm['playback']=={'fps':10,'frame_count':53,'loop':True}
        assert gm['base']['file']=='base.png'
        assert len(gm['frames'])==53 and sha(guest/'base.png')==gm['base']['sha256']
        for i,record in enumerate(gm['frames']):
            assert record['file']==f'frames/frame_{i:03d}.png' and record['duration_ms']==100
            assert sha(guest/record['file'])==record['sha256']
        assert gm['frames'][0]['sha256']==gm['base']['sha256']==gm['frames'][-1]['sha256']
    if a.break_potato:
        sb_potato=a.break_potato.resolve()
        assert sb_potato not in app.parents and app not in sb_potato.parents
        assert sha(sb_potato/'source.json')=='802f7defa688802262b53287a59cf66d9ba830836d6009ef62644bd586b7422d', 'Unpinned potato break manifest'
        sbm_potato=json.loads((sb_potato/'source.json').read_text())
        assert sbm_potato['exact_frame_source_version']==1 and sbm_potato['character']=='reimu'
        assert sbm_potato['state_set']=='tea' and sbm_potato['state']=='potato_break'
        assert sbm_potato['canvas']=={'width':596,'height':596}
        assert sbm_potato['playback']=={'fps':10,'frame_count':48,'loop':True}
        assert sbm_potato['base']['file']=='base.png'
        assert len(sbm_potato['frames'])==48 and sha(sb_potato/'base.png')==sbm_potato['base']['sha256']
        for i,record in enumerate(sbm_potato['frames']):
            assert record['file']==f'frames/frame_{i:03d}.png' and record['duration_ms']==100
            assert sha(sb_potato/record['file'])==record['sha256']
        assert sbm_potato['frames'][0]['sha256']==sbm_potato['base']['sha256']==sbm_potato['frames'][-1]['sha256']
    if a.break_sake:
        sb_sake=a.break_sake.resolve()
        assert sb_sake not in app.parents and app not in sb_sake.parents
        assert sha(sb_sake/'source.json')=='8694517ef9406e58a567e3c2f8f404f52be80952c6d94123507c8fb8a9825563', 'Unpinned sake break manifest'
        sbm_sake=json.loads((sb_sake/'source.json').read_text())
        assert sbm_sake['exact_frame_source_version']==1 and sbm_sake['character']=='reimu'
        assert sbm_sake['state_set']=='tea' and sbm_sake['state']=='sake_break'
        assert sbm_sake['canvas']=={'width':596,'height':596}
        assert sbm_sake['playback']=={'fps':10,'frame_count':48,'loop':True}
        assert sbm_sake['base']['file']=='base.png'
        assert len(sbm_sake['frames'])==48 and sha(sb_sake/'base.png')==sbm_sake['base']['sha256']
        for i,record in enumerate(sbm_sake['frames']):
            assert record['file']==f'frames/frame_{i:03d}.png' and record['duration_ms']==100
            assert sha(sb_sake/record['file'])==record['sha256']
        assert sbm_sake['frames'][0]['sha256']==sbm_sake['base']['sha256']==sbm_sake['frames'][-1]['sha256']
    if a.slouch:
        assert a.slouch.resolve() not in app.parents and app not in a.slouch.resolve().parents
        sm=json.loads((a.slouch/'source.json').read_text())
        assert sm['state_set']=='double_cheek_v1' and sm['state']=='idle_blink'
        assert sm['canvas']=={'width':596,'height':596} and sm['playback']=={'fps':20,'frame_count':140,'loop':True}
        assert len(sm['frames'])==140
        for i,record in enumerate(sm['frames']):
            assert record['file']==('poses/closed.png' if 128<=i<=132 else 'base.png')
            assert record['duration_ms']==50 and sha(a.slouch/record['file'])==record['sha256']
        assert sm['base']['file']=='base.png' and sha(a.slouch/'base.png')==sm['base']['sha256']
    assert not a.sleep_chain or a.sleep, '--sleep-chain requires --sleep'
    assert not (a.sleep and a.night_sleep), '--night-sleep replaces the preview-only --sleep'
    if a.night_sleep:
        night=a.night_sleep.resolve()
        assert night not in app.parents and app not in night.parents
        assert sha(night/'source.json')=='7bea0d86cd79c2a2d8db8965858dca0e3348981a633c3ab47d499977b7ab8fa5', 'Unpinned night-sleep manifest'
        sleep_sha='b05094adf0232c544f741408b7d6e969e49a6ea2c98fd60afa49244e96ecdb5a'
        assert sha(night/'base.png')==sleep_sha, 'Not the user-selected sleep pose'
        nm=json.loads((night/'source.json').read_text())
        assert nm['exact_frame_source_version']==1 and nm['character']=='reimu'
        assert nm['state_set']=='night_sleep' and nm['state']=='relay'
        assert nm['canvas']=={'width':1254,'height':1254}
        assert nm['playback']=={'fps':5,'frame_count':6,'loop':True}
        assert nm['base']=={'file':'base.png','sha256':sleep_sha}
        paths=['base.png','poses/awake.png','poses/yawn.png','poses/drowsy.png','poses/breath.png','base.png']
        assert nm['frames']==[{'duration_ms':200,'file':f,'sha256':sha(night/f)} for f in paths]
    if a.sleep:
        assert a.preview, 'Sleep pose needs native visual review before production'
        assert a.sleep.resolve() not in app.parents and app not in a.sleep.resolve().parents
        sleep_sha='b05094adf0232c544f741408b7d6e969e49a6ea2c98fd60afa49244e96ecdb5a'
        assert sha(a.sleep/'base.png')==sleep_sha, 'Not the user-selected sleep pose'
        sm=json.loads((a.sleep/'source.json').read_text())
        assert sm['exact_frame_source_version']==1 and sm['character']=='reimu'
        assert sm['state_set']==('sleep_chain_panel_v2' if a.sleep_chain else 'sleep_table_selected_v1')
        assert sm['state']==('timing_preview' if a.sleep_chain else 'static_preview')
        assert sm['canvas']=={'width':1254,'height':1254}
        assert sm['playback']==({'fps':5,'frame_count':5,'loop':True} if a.sleep_chain else {'fps':1,'frame_count':1,'loop':True})
        assert sm['base']=={'file':'base.png','sha256':sleep_sha}
        paths=['base.png','poses/awake.png','poses/yawn.png','poses/drowsy.png','base.png'] if a.sleep_chain else ['base.png']
        assert sm['frames']==[{'file':f,'sha256':sha(a.sleep/f),'duration_ms':200 if a.sleep_chain else 1000} for f in paths]
    resources=app/'Contents/Resources';binary=app/'Contents/MacOS'
    binary.mkdir(parents=True);resources.mkdir()
    shutil.copytree(source,resources/'Pet',copy_function=shutil.copyfile)
    shutil.copytree(a.standing,resources/'Standing',copy_function=shutil.copyfile)
    verify_package(resources/'Standing')
    shutil.copyfile(a.icon,resources/'PetIcon.icns')
    (resources/'Reactions').mkdir()
    shutil.copyfile(a.annoyed,resources/'Reactions/annoyed.png')
    assert sha(resources/'Reactions/annoyed.png')==reaction_sha
    name='灵梦桌宠预览' if a.preview else '灵梦桌宠'
    version,build=('1.60','62') if a.work_tier_1 else (('1.12','14') if a.work_tier_5 else (('1.11','13') if a.work_tier_4 else ('1.10','12')))
    info={'CFBundleIdentifier':'local.reimu.onigiri.preview' if a.preview else 'local.reimu.onigiri.desktop','CFBundleName':name,
          'CFBundleDisplayName':name,'CFBundleExecutable':'ReimuPet','CFBundlePackageType':'APPL',
          'CFBundleShortVersionString':version,'CFBundleVersion':build,'PetPreviewBuild':a.preview,'PetErrand':True,'LSMinimumSystemVersion':'13.0',
          'LSUIElement':True,'NSHighResolutionCapable':True,'NSPrincipalClass':'NSApplication',
          'CFBundleIconFile':'PetIcon','PetBaseSHA256':sha(source/'base.png'),
          'PetManifestSHA256':expected,'PetAnnoyedSHA256':reaction_sha,
          'PetStandingBaseSHA256':BASE_SHA,'PetStandingManifestSHA256':sha(resources/'Standing/source.json'),
          'NSHumanReadableCopyright':'非官方东方同人，本地示例。'}
    if a.work_tier_1:
        shutil.copytree(a.work_tier_1,resources/'WorkEatingTier1',copy_function=shutil.copyfile)
        info.update(PetWorkTier1BaseSHA256=sha(resources/'WorkEatingTier1/base.png'),
                    PetWorkTier1ManifestSHA256=sha(resources/'WorkEatingTier1/source.json'))
    if a.work_tier_2:
        shutil.copytree(a.work_tier_2,resources/'WorkEatingTier2',copy_function=shutil.copyfile)
        info.update(PetWorkTier2BaseSHA256=sha(resources/'WorkEatingTier2/base.png'),
                    PetWorkTier2ManifestSHA256=sha(resources/'WorkEatingTier2/source.json'))
    if a.work_tier_3:
        shutil.copytree(a.work_tier_3,resources/'WorkEatingTier3',copy_function=shutil.copyfile)
        info.update(PetWorkTier3BaseSHA256=sha(resources/'WorkEatingTier3/base.png'),
                    PetWorkTier3ManifestSHA256=sha(resources/'WorkEatingTier3/source.json'))
    if a.work_tier_4:
        shutil.copytree(a.work_tier_4,resources/'WorkEatingTier4',copy_function=shutil.copyfile)
        info.update(PetWorkTier4BaseSHA256=sha(resources/'WorkEatingTier4/base.png'),
                    PetWorkTier4ManifestSHA256=sha(resources/'WorkEatingTier4/source.json'))
    if a.work_tier_5:
        shutil.copytree(a.work_tier_5,resources/'WorkEatingTier5',copy_function=shutil.copyfile)
        info.update(PetWorkTier5BaseSHA256=sha(resources/'WorkEatingTier5/base.png'),
                    PetWorkTier5ManifestSHA256=sha(resources/'WorkEatingTier5/source.json'))
    if a.poof:
        shutil.copytree(a.poof,resources/'Poof',copy_function=shutil.copyfile)
        info.update(PetPoofManifestSHA256=sha(resources/'Poof/source.json'))
    if a.yawn:
        shutil.copytree(a.yawn,resources/'Yawn',copy_function=shutil.copyfile)
        info.update(PetYawnBaseSHA256=sha(resources/'Yawn/base.png'),PetYawnManifestSHA256=sha(resources/'Yawn/source.json'))
    if a.droop:
        shutil.copytree(a.droop,resources/'Droop',copy_function=shutil.copyfile)
        info.update(PetDroopBaseSHA256=sha(resources/'Droop/base.png'),PetDroopManifestSHA256=sha(resources/'Droop/source.json'))
    if a.gohei:
        shutil.copytree(a.gohei,resources/'Gohei',copy_function=shutil.copyfile)
        info.update(PetGoheiBaseSHA256=sha(resources/'Gohei/base.png'),PetGoheiManifestSHA256=sha(resources/'Gohei/source.json'))
    if a.execution:
        shutil.copytree(a.execution,resources/'Execution',copy_function=shutil.copyfile)
        info.update(PetExecutionBaseSHA256=sha(resources/'Execution/base.png'),PetExecutionManifestSHA256=sha(resources/'Execution/source.json'))
    if a.rebattle:
        shutil.copytree(a.rebattle,resources/'Rebattle',copy_function=shutil.copyfile)
        info.update(PetRebattleBaseSHA256=sha(resources/'Rebattle/base.png'),PetRebattleManifestSHA256=sha(resources/'Rebattle/source.json'))
    if a.omikuji:
        shutil.copytree(a.omikuji,resources/'Omikuji',copy_function=shutil.copyfile)
        info.update(PetOmikujiBaseSHA256=sha(resources/'Omikuji/base.png'),PetOmikujiManifestSHA256=sha(resources/'Omikuji/source.json'))
    if a.delight:
        shutil.copytree(a.delight,resources/'Delight',copy_function=shutil.copyfile)
        info.update(PetDelightBaseSHA256=sha(resources/'Delight/base.png'),PetDelightManifestSHA256=sha(resources/'Delight/source.json'))
    if a.stretch:
        shutil.copytree(a.stretch,resources/'Stretch',copy_function=shutil.copyfile)
        info.update(PetStretchBaseSHA256=sha(resources/'Stretch/base.png'),PetStretchManifestSHA256=sha(resources/'Stretch/source.json'))
    if a.float:
        shutil.copytree(a.float,resources/'Float',copy_function=shutil.copyfile)
        info.update(PetFloatBaseSHA256=sha(resources/'Float/base.png'),PetFloatManifestSHA256=sha(resources/'Float/source.json'))
    if a.sweep:
        shutil.copytree(a.sweep,resources/'Sweep',copy_function=shutil.copyfile)
        info.update(PetSweepBaseSHA256=sha(resources/'Sweep/base.png'),PetSweepManifestSHA256=sha(resources/'Sweep/source.json'))
    if a.sit:
        shutil.copytree(a.sit,resources/'Sit',copy_function=shutil.copyfile)
        info.update(PetSitBaseSHA256=sha(resources/'Sit/base.png'),PetSitManifestSHA256=sha(resources/'Sit/source.json'))
    if a.break_dango:
        shutil.copytree(a.break_dango,resources/'BreakDango',copy_function=shutil.copyfile)
        info.update(PetBreakDangoBaseSHA256=sha(resources/'BreakDango/base.png'),PetBreakDangoManifestSHA256=sha(resources/'BreakDango/source.json'))
    if a.break_ice:
        shutil.copytree(a.break_ice,resources/'BreakIce',copy_function=shutil.copyfile)
        info.update(PetBreakIceBaseSHA256=sha(resources/'BreakIce/base.png'),PetBreakIceManifestSHA256=sha(resources/'BreakIce/source.json'))
    if a.break_potato:
        shutil.copytree(a.break_potato,resources/'BreakPotato',copy_function=shutil.copyfile)
        info.update(PetBreakPotatoBaseSHA256=sha(resources/'BreakPotato/base.png'),PetBreakPotatoManifestSHA256=sha(resources/'BreakPotato/source.json'))
    if a.work_interlude:
        shutil.copytree(a.work_interlude,resources/'WorkInterlude',copy_function=shutil.copyfile)
        info.update(PetWorkInterludeBaseSHA256=sha(resources/'WorkInterlude/base.png'),PetWorkInterludeManifestSHA256=sha(resources/'WorkInterlude/source.json'))
    if a.guest:
        shutil.copytree(a.guest,resources/'Guest',copy_function=shutil.copyfile)
        info.update(PetGuestBaseSHA256=sha(resources/'Guest/base.png'),PetGuestManifestSHA256=sha(resources/'Guest/source.json'))
    if a.orbs:
        shutil.copytree(a.orbs,resources/'Orbs',copy_function=shutil.copyfile)
        info.update(PetOrbsBaseSHA256=sha(resources/'Orbs/base.png'),PetOrbsManifestSHA256=sha(resources/'Orbs/source.json'))
    if a.break_sake:
        shutil.copytree(a.break_sake,resources/'BreakSake',copy_function=shutil.copyfile)
        info.update(PetBreakSakeBaseSHA256=sha(resources/'BreakSake/base.png'),PetBreakSakeManifestSHA256=sha(resources/'BreakSake/source.json'))
    if a.kotatsu:
        shutil.copytree(a.kotatsu,resources/'Kotatsu',copy_function=shutil.copyfile)
        info.update(PetKotatsuBaseSHA256=sha(resources/'Kotatsu/base.png'),PetKotatsuManifestSHA256=sha(resources/'Kotatsu/source.json'))
    if a.tea_break:
        shutil.copytree(a.tea_break,resources/'TeaBreak',copy_function=shutil.copyfile)
        info.update(PetTeaBreakBaseSHA256=sha(resources/'TeaBreak/base.png'),
                    PetTeaBreakManifestSHA256=sha(resources/'TeaBreak/source.json'))
    if a.slouch:
        shutil.copytree(a.slouch,resources/'Slouch',copy_function=shutil.copyfile)
        info.update(PetSlouchBaseSHA256=sha(resources/'Slouch/base.png'),PetSlouchManifestSHA256=sha(resources/'Slouch/source.json'))
    if a.night_sleep:
        shutil.copytree(a.night_sleep,resources/'Sleep',copy_function=shutil.copyfile)
        info.update(PetNightSleep=True,PetSleepBaseSHA256=sha(resources/'Sleep/base.png'),PetSleepManifestSHA256=sha(resources/'Sleep/source.json'))
    if a.sleep:
        shutil.copytree(a.sleep,resources/'Sleep',copy_function=shutil.copyfile)
        info.update(PetSleepChainPreview=a.sleep_chain,PetSleepBaseSHA256=sha(resources/'Sleep/base.png'),PetSleepManifestSHA256=sha(resources/'Sleep/source.json'))
    (app/'Contents/Info.plist').write_bytes(plistlib.dumps(info))
    root=Path(__file__).parent
    subprocess.run(['xcrun','swiftc','-swift-version','5','-O','-target','arm64-apple-macosx13.0',
                    str(root/'main.swift'),str(root/'WorkStatus.swift'),str(root/'PendingRequests.swift'),str(root/'PetBehavior.swift'),str(root/'StatusBubble.swift'),str(root/'SpeechBalloon.swift'),str(root/'MacOps.swift'),str(root/'Dot.swift'),str(root/'FramePatches.swift'),str(root/'Errand.swift'),str(root/'Skydive.swift'),str(root/'ErrandPanel.swift'),'-o',str(binary/'ReimuPet'),
                    '-framework','AppKit','-framework','CryptoKit'],check=True)
    # Ship each frame as the rectangle that differs from its base; the binary itself proves every patch
    # rebuilds the approved pixels and draws them identically, then the patch tables are pinned.
    packed=subprocess.run([str(binary/'ReimuPet'),'--pack-frames',str(resources)],check=True,capture_output=True,text=True)
    info['PetFramePatches']=json.loads(packed.stdout)
    (app/'Contents/Info.plist').write_bytes(plistlib.dumps(info))
    # Finder can tag a newly created .app even when copyfile preserved only bytes.
    # Remove only signing-incompatible metadata from this new output, never sources.
    subprocess.run(['xattr','-cr',str(app)],check=True)
    subprocess.run(['codesign','--force','--sign','-','--timestamp=none',str(app)],check=True)
    subprocess.run(['codesign','--verify','--deep','--strict',str(app)],check=True)
    print(json.dumps({'app':str(app),'executable_sha256':sha(binary/'ReimuPet'),'source_sha256':expected}))

if __name__=='__main__':main()
