# Overnight optimization integration status

R41 accepted at a04be736ea...: 760 units, full host 175/546/7/109, 74 sections,
96 demos and eight report tests. Pending numeric words and many-pointer bases
survive effectful indexes with two to four temporary stack bytes; no resident/ZP
allocation change. 96 main matrix triples plus 15 QA triples bind native evidence.
287 of 289 prior PRGs exact; core exact; two cast images grow 80 bytes combined
and slow 132 / 44 cycles. 103 module/placement controls exact. Next measured
refinement removes unnecessary holds for proven direct fields and casts.

R40 accepted at efe4fcad17...:756units/fullhost/74sections/96demos/8reports.
72of289 PRGs shrink1746B;70faster, two3Bsmaller/14cyclesslower. Fresh traces
attribute slowerSoA images to39extraindexedpage cycles versus25savedstructural
cycles; keepboth. Core4157B/537218cy default,3842B/523408scalar,4168B/536347scratch.
147B saved each;49branch inversions preserve all labels/flags.76finalactualTASS
adversaries and40graph/native655360pairs bound; sourceprofiles match finalCLI.
289label/policy records and103module/placement PRGs unchanged. Original239 now
−28368B/9.6%; defaultcore−38.6%size/−43.4%cycles. Private nextwork: unreachable
code removal, R40local/map replay and lifecycle cost selection, corrected access
v2 with singular-anchor validation and pointer-width rebase. No broadlocal win yet.

R39 accepted at34b994f92b...:742units/fullhost/74sections/96demos/8reports.
All288 prior fulloutput triples/policies/timings unchanged; new pointer-field
regression passes732B/1418cycles. Separate emitter and ordinary aggregate copy
width holes repaired; first integrated candidate's failed test retained.
Exhaustive pointer VALUE matrices bound to final CLI identities; pending index
cases freshly run across4policies. No size/speed win claimed. Final97sourcefiles
frozen under round39/final. Branch shortening is private and measured; local
allocation and corrected access v2 have independent reviews in progress.

R38 accepted at ab822c696b...:718 units/full host/74sections/96demos/8reports.
Nineof288 PRGs shrink136B; eight faster, none larger/slower. Core4304B/551620cy
default,3989B/536273 scalar,4315B/550273 scratch;28B saved each, pageeffects
decomposed from1356 structuralcycles. Nativegraph65536pairs +separate actualCLI
source49152pairs compare exactCPU/all64K/no masks. Full label/parameter arrays
and103 saved module/placement PRGs unchanged. R39 exactbaseline frozen. Cumulative
original239 now−27360B/9.2%; core−36.4%size/−41.9%cycles. No localallocation yet.
Pointer-field candidate remains private while a newly found effectful-index
scratch clobber is fixed; millionsofplainvalue tests do not cover that case.
Read-only localdecisions/map prototype and corrected rawproducer+stride lineage
are also private. Production source is frozen95files; do not apply unfrozen work.

R37 accepted at 991955236c...:709 units, fresh full host,74 sections,96 demos,
eight report tests pass. Complete288 outputs/maps/timings equal R36; eleven
actual integrated domain-probe PRGs equal reviewed private. No target gain or
new placement. Prior fixture-receiver normalization failure preserved, corrected
without parser change, and fresh full checks rerun. R38 baseline frozen.
Reviewed zero-test optimizer private candidate has704 compiler tests,65536native
pairs/32768D and three core output triples bound to measured v2 profiles; main
integration/full-corpus acceptance is next. Separate pointer-field width fix,
raw producer corrections, explicit stride lineage and simple-closure local
allocation prototype remain private; core local placement is not enabled.

R36 accepted: owned retained-emission typed inventory, 691 unit tests and all
host/section/demo/report suites green. All 288 complete PRGs/ASM/labels and
normalized maps equal R35; cycles/instructions/intercepts unchanged. No target
gain or allocation change. Exact R37 baseline saved. Size and RAM report added
at optimization/overall-memory-through-round35.md; it includes display buffers,
ZP/snapshot costs and explicitly unmeasured stack/heap peaks. Next active private
work is actual access anchors/lineage and bounded memory-domain rejection.

2026-11-10; active unbudgeted optimization goal, not complete. User explicitly
authorizes up to ten subagents; current runtime capacity is main+three. Main owns
shared backend/integration and accepted reports; workers own isolated paths.

Both recent Oscar64 threads found/verified: benchmark 01a1c45c-ee79-75c2-a5fc-679e773cf03f,
zero-page 01a1c45f-96b5-79c1-b71a-0c42945b137b. Strategies, requirements, north star,
roadmap and initial next-feature plan updated before implementation delegation.

R19 implementation written: source `.zero_page` Options/parser, src/zero_page.zig,
late codegen/tass64/zero_page_allocation.zig, lifecycle/init/pointer remap,
program-map claims, host startup/string-pointer support, diagnostics/docs.
Omission preserves old behavior. BASIC/KERNAL/bare/profile ceilings, custom range
replacement and reservations, scratch/off modes, normal-return snapshot restore.
Bare requires non-BASIC image and prior external IRQ/NMI takeover; explicit
policies reject images below $0200. Module loaders/DLLs keep compatibility ABI.
No IRQ/NMI/forced-warmstart transparency is promised. Semantic unsupported cases
remain rejected. Reviewed ownership, case/expression ROM-call bypasses and low
image conflicts fixed. No flags for application policy.

Nine fresh oscar64_ workload sources are frozen. Ten zero_page_ variants (nine
body copies plus core) are frozen and share pre-allocation PRGs with unconfigured
references. The import-main wrapper attempt was rejected by existing lowering;
variants are complete supported source copies. Failed prototype logs retained.

R19 BEFORE accepted at optimization/round19-before.jsonl: fresh full 276 artifacts,
161 language/546 compile-fail/7 runtime-fail/109 smoke, six compiled size extras.
Exact saved parser/policy/lifecycle compiler build/opt-baseline/round19/zp64c-policy
has scratch temporarily left resident, no user-visible flag. All 257 original
R18 artifacts have identical complete PRGs/counters. Temporary staging switch
has been removed; actual allocator enabled. Source/code checkpoint copies kept.
Also targeted immutable round19-oscar-before and policy-before plus binary proof.

R19 final full AFTER currently running at build/opt-after/round19/host.log.
Batch section/e2e/report build at sections-e2e-report.log. Last main unit run
unit-final.log passes405 (391 compiler+14emu), including12 new backend tests.
Need wait actual full completion, pin final compiler, freeze artifacts/extras,
accept after snapshot + comparisons/history/next plan, verify lifecycle hashes.
Do not modify source/compiler during measurement or overwrite build/emu artifacts
before freezing. Ordinary/default cases should stay byte-identical.

Independent native R19 proof GREEN:
- build/oscar-workloads-agent/zero-page/proof-v3.json:60 complete entry returns,
  448 enter/leave pairs across64 physical flag combinations,10 fixtures, live
  caller stack/ZP canaries, init/restore, custom/fragmented pools/stack/startup.
- zero-page-workloads/{before-proof,after-proof,entry-proof,kernel-comparison,
  manifest}.json and SUMMARY.md:6809 independent kernel calls per phase,
  nine same-source policy workloads. Compiler/source/PRG hashes frozen.
- Host pass hook STOPS BEFORE LEAVE. Report early-pass metrics separately from
  complete entry/normal-exit proof; don't claim host counts include restoration.
  E.g shortcalls2043→1894 body, +328enter+196leave=2418complete; host2222.
  Core policy5623→5219bytes,621545→613485hostcycles; raw default unchanged.

Worker oscar_benchmarks now preparing/running tiny real-VICE KERNAL/BASIC roundtrip
checks in private build/zero-page-vice-agent; no full97-plan sweep. Known working
harness bridge scripts/prepare_vice_harness.py; CLT DEVELOPER_DIR and VICE bin PATH
for dotnet/VICE only, normal Zig has NO DEVELOPER_DIR.

Worker zero_page_parser owns NEW stride_selection.zig and stride_rewrite.zig,
not imported yet. Pure stride helpers pass3039680 exact A/X/Y/P/SP pairs,
1519840decimal,23 factors. Factor9 generic613→123cycles. Rewriter API agreed:
rewrite(allocator,assembly,keep_generic)!Result{assembly owned,usage,generic_needed,
stats}; parent integrates AFTER R19 checkpoint. Invoke after source functions,
before runtime helpers; protect prepared-placement generic references. Emit
usage helpers in runtime section, retain lhs/result scratch withoutrhs/generic
when pruned. Module path unchanged. Static exact7-inst setups only, no opaqueASM.
Native proof private build/stride-agent; agent finishing tests/global cost credit.

Worker oscar_zp_strategy owns private scalar strategy report only now, read-only
compiler: next profile allocation mode should be `.scalars` incl scratch+private
scalar slots, preserving `.scratch` meaning; safe private params first possible.
Do not implement unknown field/mode before parser/requirements/tests agree.

Main next: accept R19, integrateR20 stride and measure targetedPeddle then batches;
then scalar promotion/call argument copies/range facts. Detailed losses retained,
no Oscar64/Prog8 parity claim. Keep goal active overnight.


Checkpoint update: R19 accepted final compiler ba5b88f69db34042f717c9ef47a4c7177a605240a4ffcb2a38021f5875611415;
276 artifacts,9shrink/1grow/9early-pass faster/1slower,-885bytes,405units/fullhost/74sections/96demos.
All257 R18PRGs identical. Three real-BASIC/KERNAL VICEroundtrips now GREEN,
all142BASIC bytes preserved, actualSYS/RTS/IRQ/CHROUT/GETIN/BASICPRINT checked;
see targetedvice/provenance reports. Workerprocess shutdown observed.

R20 integrated emitter/storage;416units +21targetedpass/5negative green.
DefaultAoS1802bytes/51922cy; ZPAoS1726bytes/45880cy. Full R20after nowrunning
host.log and sections-e2e-report.log. PinnedbeforeR19 at build/opt-baseline/round20/zp64c;
pinnedcurrentR20 build/opt-after/round20/zp64c hash02943cf6d62049cf1baf77b58e864ce9d5af8e86f5ae5cef9471ada01c61c2a3.
Workerstride nowdoing integratedsourceaddressproof; normalized-frame Dmatrix
may be needed because oldBCDbase addition is layout-sensitive. Do notpretend
productionDaddress relocation is helper equivalence. MainstillmustfreezeR20fullafter,
acceptcomparisons/history andnativeproofs, then privateparamsR21. Pure eligibility
zero_page_scalars.zig is being authored independently; separate nativeQAprep too.


R20 ACCEPTED: optimization/round20-after.jsonl + comparison/labels,276artifacts,
4smaller/faster/-485bytes/nohostregressions,416units/full161/546/7/109host,
74sections+96demos+8reporttests. Same02943cf6 pinnedcompiler. Production source QA
786432binarypairs plus30464normalized-frameflags (15232decimal) green;3actual
productionDdiagnostics differ bypreexistingdecimalframebase relocation and are
explicitlyexcludedfromparity. Helperproof3039680exactstatepairs,1519840decimal.
Durable src/stride_probe.zig generates identical acceptedPRG;
scripts/verify_stride_helpers.py andverify_stride_addresses.py are committed-worktree
reproduction sources (no gitcommitrequested). History/docs/NEXTplanupdated.

NEXT R21 mainintegration remains: purezero_page_scalars.zig ready11tests,
classifyParameters allocator/program/StorageFacts, decisions/reasons +freeDecisions.
Addallocation.scalars= scratch+privateSTATICPARAMS; Request/Claimkindparameter,
actualtypedfactextraction+precisepinning andmapreplay. Beforepromotion pinSCALARS
scratch-only checkpoint andsame-sourcebeforetests. NativeQAprepared6optimization
fixtures andscripts/verify_zero_page_scalars.py; workerawaits before/afterpaths.
Mainhandlesenums/parser/lifecycle integration; otherworkersidle/reusable. Goal
ACTIVEovernight, notcomplete; publicABI/sourcegrammarprotected.


## Round21 ACCEPTED — next scalar call staging

Full443units,173lang/546compilefail/7runtimefail/109smoke,74sections/96demos/
8reporttests green.288artifacts/ten smaller/-646B;core5219→4885B and613485→596366
hostcycles. Seven faster/three slower hostrows; lifecycle regressions preserved.
All276R20PRGs identical; all288statementlabels stable.357952nativepairs,
178464Dcases;two realROMscalarroundtrips withlive-after-KERNAL/IRQ checkpoint,
142BASICbytes restored, actualSYS/RTS+subsequentBASIC1000/READY green. Sources,
full frozenartifacts andcompilerpin under build/opt-{baseline,after}/round21;
evidence under optimization/round21-*. Goal active; workerdesigningcallplanner,
main tointegrate typed ordinary-RAM/effect/dependency proofs next. Runtime only
permits main+3workers despite user authorization up to10.


R22 in verification: static scalar argument stage-last rewrite removes earlier
captures/copies only with exact actual typed cells and suffix machine effects,
including disjointness from destination AND discarded temporary. Real parser/
emitter backend cases and allocator-failure cleanup pass (450 combined units).
33targeted language+one smoke pass; core scalar4885→4420B/596366→587280cy.
Native18240pairs/8640Dset green; callee-entry+exit AXYP/SP, source objects and
ordered CIA/raster reads included. Full host currently session85684;
sections/e2e/report session36148. Pin native build/opt-after/round22/zp64c;
actual fullhost installed copy zp64c-host; final complete-PRG identity required.
Before snapshot round22-before.jsonl reuses288 hash-verified frozen acceptedR21
artifacts, not a fabricated rerun. Parserworker fixes preexistingOOMownership
only, so finalreplay must confirm no PRG impact. Do not acceptR22 until fullfooter,
frozenartifacts/sixextras/comparison/nativeprovenance verified.


R23 isolated design authorized after R22: fold compiler boolean 0/1 materializer
immediately consumed by CMP#0/branch. Preserve exact A/NZ/C (SEC perselected
path), V/I/D/X/Y, argument/evaluation effects and memory/stack. Require exact
instruction/label-reference shapes; retain source-label identities; no new flags
or language features. Worker owns only boolean_materialization.zig and its design
note; main owns pipeline after old optimizer/before ZP and accepted baselines;
independent QA owns Peddle/source fixtures. No performance claim before measured.


## R22 ACCEPTED — Boolean Fold Work Underway

Final marker-cleaned same-source288 corpus:83smaller/-7195B/no growing,81faster/
two slower. Defaultcore5623→4735B/621545→602162cycles; scalarcore4885→4293B/
596366→582292. Originaldefault949154→602162=36.56%fewercycles. Original239
corpus-23684B.461units,full173lang/546compilefail/7runtimefail/109smoke,
74sections/96demos/8reporttests green; all288source-labelsequences unchanged.
Finalnative18240pairs/8640Dset/7completeentries green, no slow nativecases.
Exact finalregressions kept: default pagecopy+304=(520branchpenalty-216saved),
scalar pagecopy+507=(777branchpenalty-162main-108runtime). Candidate metadata
barrier bug fixed; candidate evidence explicitlyseparate, finalUI sizesunchanged.
Measuredpin build/opt-after/round22/zp64c-final hashcce3e0a115d592b0d5b55da4ed131b53013c9eda84e5d149088a0da5333b1e13;
actualfinalsnapshots optimization/round22-{before,after}.jsonl/fullartifactsfrozen.
CurrentrepoaddsOOM-onlyparsercleanup; final10PRGidentity replayworkerdelegated.
R23boolean_materialization.zig isolatedworkerimplementing/tests; notinproduction
yet. IndependentR23QAfixturesunderpreparation. Mainownspipelineintegration,
nextbaseline andmeasurements. No unnecessary VICE rerun; R21realROMprooflatest.
Goalactive. This was verifiedprogress, notwait/no-progress.


## R23 ACCEPTED; R24 CFG In Verification

AcceptedR23:475units/full173lang/546compilefail/7runtimefail/109smoke,
74sections/96demos/8reports,288artifactssameinput/16smaller/-187B/no growth,
15faster/one+1cycle row. Defaultcore4725B/594662cycles,scalar4283B/575598.
419200nativepairs/209600Dset and6entry/body/cleanup partitions pass; final
RTS is excluded6cycles fromnativeentrytables (realROMRTSproofstillR21).
All288statementlabelsequences identical. optimization/round23-* frozen;
measuredpin build/opt-after/round23/zp64c hash3f33fa0485e435ecfd7c26290d675ad595399251239fe71a289550eb318840e6.

R24CFGproductionintegrated afterbooleanfold/beforeZP; removesonlynumericbyte
immediateLDA/LDX/LDY+SEC/CLC ifalloutputsdeadonALL successors, read-beforekill,
knownsame-scopedirectbranches/JMP only; cycles/ambiguous/unresolved/calls/
returns/unknowns/sections livebarriers. Neverdropsmemory/stack/controlops;
module/placements/opaqueASM unchanged.489units+targeted37lang/3negativegreen.
Targeteddefaultcore4716B/589726cy,scalar4274B/571544, scratch4608B/585907.
Fullhost running session6009 (build/opt-after/round24/host.log), fullchecks49927
(sections-e2e-report.log). Immutable actualC64afterpinround24/zp64c.
Before exactacceptedR23hashes288storedoptimization/round24-before.jsonl.
NativeworkerACTIVE (followup_task, notsend_message toidle) runningreused6source
matrix andnewpureCFGprobe script; oscar_zp_strategy coordinatesactualgenerator
src/cfg_probe.zig only; benchmarkowns scripts/verify_cfg_dead_values.py/private
build/cfg-qa-agent. Parserworkerread-onlyconstantparamcensus; R25lastwordstrategy
finished133sites/39variants/57singlearg/projected601localbytes (notimplemented).
Mainownsallproductionintegration, baselines/history/snapshots. NoR24accepted
claimuntilnative/fullfooter/frozenartifacts/sixextras. R23+1traceworkerpending.
This turn verified multiple optimization rounds; goalactive, no blockage.


## R24 ACCEPTED — Next R25 Final Word Arguments

Full489units/173lang/546compilefail/7runtimefail/109smoke/74sections/96demos/
8reportsgreen.288same-source artifacts20smaller/-234B/no growth,21faster/none
slower;all288statementlabels unchanged. Defaultcore4716B/589726cy (37.87%below
original949154),scalar4274B/571544. Native419200source+16384graph=435584pairs,
D209600+8192=217792,allCPU/source/32graphdata/256ZP/live-stack/deviceoracles
exact,none slower. Productionpin build/opt-after/round24/zp64c afe3ec5b8dcd12350a0942b254ce099bd8c70bee43a4e1f2be3d26a5309e4ae8;
fullfrozenartifacts/sixextras/JSONL/labels/nativeproofsdurableunderround24-*.
R23+1trace complete: existingmulhelperalignment activates3cycleJMPon3calls
(+9) aftermain8cywin=>net+1; reportround23-regressions.json. Allagentsfinished.
NextR25notimplemented: ninebackendtests unimported,3expectedred/6fallbackgreen;
source/rootcurrentlyhealthyall489. LAST_WORD_ARGUMENT_STRATEGY actual133sites/
39variants/57singlearg andlocal601Bprojection. Constantcensusstrict9/36Bnoteonly.
NeedpinR24baseline, implementfinalwidth2highreload+singleargmarkers, adaptZPunit
scratchfixture ifallwordtempsnowvanish, importnine tests, PeddlecallABI QA/full
host/sections/demos. Thenunusedcapturestoragepruning/inline/scopedASM. Optional
smallactualROMbatch gate aftermoreprogress; nofullVICEsweep repeated. Goalactive;
this turn verifiedprogress, no blocked/wait classification.


## R25 ACCEPTED — Three Workers Used; Next Dead Capture Storage

All499units/full173lang/546compilefail/7runtimefail/109smoke/74sections/96demos/
8reportsgreen.288sameinputcorpus68smaller/-2017B/no growth,65faster3slower layout
rows exacttrace round25-regressions.json, all288statementlabels stable. Default
4662B/586022cy,scalar4238B/569257; originaldefault31.11%smaller/38.26%fewercycles.
Native28800pairs/13920D rawpreJSR+exitCPU/sourceobjectsgreen; ONEactualROMSYS/
RTSgate restoredBASIC142bytes+12borrowedbytes across6claims andprinted1000/READY,
livewordsafterKERNAL/IRQverified; allownedPIDsabsent. Native/VICEdurableunder
optimization/round25-*. Pin build/opt-after/round25/zp64c hash74043c800387a49afd1c7eb3a99939ab4a316e73d09fbc2bba2f34527fff4cfb.

Userreminded10subagentsauthorization; runtimehardcap4total(main+3). Allthree
workers wereusedfornative/ROM,deadstoragepureslice,andtests/review/docs.
R26pure dead_call_storage.zig +DEAD_CALL_STORAGE.md frozen21tests green incl
imports/OOM. Notintegratedyet. ParentmustpinR25baseline, integrateafterCFG/
beforeZPbehindmodule/placements guard; adaptunitexpectations forremoveddead
compilerlabels (source/helperlabels unchanged), independentPeddle/data/instruction
proof +fullhost/sizebaselines. Docworker ABI/testingR25done; allagentscurrently
finished, reusefollowup_task toreactivate (send_message alone DOESNOT startidle).
Goalactive; thisturnverifiedprogress. No missing permission/blocker.


## R27 ACCEPTED — R28 X Forwarding Next

529units/full173lang/546compilefail/7runtimefail/109smoke/74sections/96demos/
8reports green.288same-source artifacts88smaller/-2022B/no growth87faster1+23row
traceddata-indexlayout42-7-12.638privateSTA/STX/STYstores+139logicalwordsremoved,
12deadclaims gone,no newclaimmembers,92guardedimagesbyteidentical,all288source
labels stable. Native46208pairs/22624D exactCPU/source/livecapturebytes,26entry
phase runs,176map-derivedlifecomponent executions,17mocks green; durableR27bundle
allpresent.Nativebytesexcludeonlyprovedunreadprivatecapturebytes, noflag/source
frame masks. Default4439B/579147cy,scalar4088B/562438; original38.98%fewer CPUcycles.
Pin round27/zp64c11c63d92a8b47e8142dce5a19c4beca9d53ad6712dbdd3b0b5bfb176e712062d.
LatestactualROMstillR25singleSYSTestBasic142 restore across6claims/12bytes.

R28 NEWx_value_forwarding.zig puremodulefrozen23tests green(10new+13shared), NEW
x_value_forwarding_backend_tests.zig6groups preintegration3red/3controlsgreen.
No integrationyet. APIrewrite Result{assembly,stats.loads_forwarded,bytes_saved}.
FactsA/XcanonicalvisibleRAM withinfunctionbasicblocks, knownwriteModel.disjoint,
unknown/labels/comments/stack/ASMboundsreset, LDA→TXAonly, skipASMbody(local,
canoptoutsideASM), module/placementgatesparent. MainmustpinR27baseline, integrate
AFTERoldoptimizer BEFOREbool/CFG/DSE/storage, import6tests andadaptpriorphase
assertions thathighcaptureLDAcannowvalidlybeTXAandthenDSE/dataeliminated.
BenchmarkworkerR27doneactivatefollowup_task forR28; parsernew6testsdone; strategy
purenewmodule done. Maintain main+3actualruntimecapacity, not10despiteauthorization.
Goalactive verifiedprogress, no blocker. Keepimmutable measurementpins.

## R28 Source Frozen — Verification Running

Production X forwarding integrated before bool/CFG/DSE/storage; module/placement
exclusions retained.545units and31targeted Peddle language programs pass. Old
phase tests now include actual X stage, while pure R25 argument-reload assertions
remain; pipeline assertions require equivalent TXA. Public word formal writes
remain, private high capture can now become unread and be removed downstream.
Pin build/opt-after/round28/zp64c SHA256
a02737bf4a94318621187647c2a7cbd7e8036d2d1d94f6ccb95d9685d370e40b.
Fullhost and section/e2e/report running. Source frozen until native QA and actual
private CLI stage traces complete. Trace worker owns build/x-trace-agent, QA
build/x-forward-qa-agent; strategy worker read-only R29 branch-A census.
R28before exact accepted288 R27 artifacts. No after acceptance yet.

## R28 ACCEPTED — R29 Loop Edge Reuse In Progress

545units/full173lang/546compilefail/7runtimefail/109smoke/74sections/96demos/
8reports green.288unchanged sources89smaller/-2199B/no growth85faster1slower.
+250 scratchwideindex exacttrace +256takenBNEpagecross-6reloadcycles. All288
source label sequences stable;103 module/placement PRGs identical. Default4381B/
578022cy (original35.26%smaller/39.10%fewercycles), scalar4059B/561739cy.
Native68736pairs/33888D=46208source+22528graph;26entryruns;17unsafechecker
mocks separately counted. Actualpre/postX1303corpus/41nativeforwards proven,
all288triple-identityrealCLI stages;52native+88corpus lifecycleexecutions.
Durable round28-*bundle complete. R25 remains latestactualROMSYS/RTS gate.
Pin round28/zp64c a02737bf4a94318621187647c2a7cbd7e8036d2d1d94f6ccb95d9685d370e40b.
R29before pinned exact288R28 PRGs/inputhashes with immutable compiler baseline.

R29 strategy AgentWorking/BRANCH_A_VALUE_STRATEGY.md measured88guarded forcounter
reloads/39images;core7sites4490executions projects8980cycles withORA0 (notwinclaim).
Worker oscar_zp_strategy owns NEWbranch_a_forwarding.zig pure/tests only,
LDAheader/CMPbyte/conditionaluniquebodyedge→bodyLDA samevisiblecanonicalRAM
becomesORA0. Strictnoentrybypass/alias/fallthrough/control/scope/ASM guards.
Worker zero_page_parser owns NEWunimported branch_a_forwarding_backend_tests.zig,
actualparser/emitter positives +clearlysyntheticPHPobserver control; source
rangefor highbyteinitialization cannot honestlydemonstratelivecounterNZ.
QA next task build/branch-a-qa-agent source/graphprobes, actualpipeline traces
versionedafterpin. Main willreview/import/pipeline AFTERX BEFOREboolean/CFG,
NO CFGidentitycleanup inR29. R30separateNZ-only ORA0/EOR0/AND255 liveness later.
Mainownsallsharedproduction/files/metrics. Keepgoalactive, no blocker.

## R29 Integrated, Source/Pipeline Frozen

566/566units green. Actualpin round29/zp64c
90951b5f8a84a39ff17bb1c670f593487f7505e27784a44af5d6c94104aa738d.
PipelineX→branchA→bool→CFG→DSE/storage→ZP. Pureproducer28tests(15new+13shared)
withOOM, corefinalR28 selects7reloads. Independent42graphs688128pairs/344064D
exactCPU/ZP/RAM/stack green; graphs match finalpure e1893d7...hash.31targeted
Peddle sources green; fullhost andsections/e2e/report running. Provisional
scalar4052B/552688cy, scratch4385B/567945cy. No after snapshot/native CLI-stage
acceptance yet. QA owns6sources(actualparam-fedloops3policies+3cores), main
ownsmetrics; parserworker finishes unimportedR30CFGidentitytests thenprivateR29
CLItrace workflow. Strategyworker nowread-only wordcomparebranchfusioncensus,
new WORD_COMPARE_BRANCH_STRATEGY.md. Do not modifysharedproduction whileR29
proof runs. R30candidate onlyafterR29accepted andbaselinepinned.

## R29 ACCEPTED — R30 Private Prototype/Tests Ready

All566unit/fullhost/74sections/96demos/8reports green;288same-source27smaller/
-74B/no growth27faster0slower;allsource labelsstable. Default4374B568816cy
(original40.07%fewercycles/35.36%smaller),scalar4052B552688cy,scratch4385B567945cy.
Native835584pairs/417792D=688128graphs+147456source,12entryruns. Actualpre/post
branch6native30sites/288corpus74sites,27unsafechecker mocks rejected. Final
meaningfultextONLYapprovedLDA→ORA0;everyothercode/data/label/claim/parameterfact/
lifecycleplan identical,103guardedPRGidentity. Durable round29-*bundle complete.
Compiler90951b5f8a84a39ff17bb1c670f593487f7505e27784a44af5d6c94104aa738d.
Exact288R29PRG+source/inputhash baseline pinnedround30;latestactualROMstillR25.

R30productionCFGunchanged. Newunimportedcfg_identity_tests.zig11groups,negative
5green/positive6expectedred oldCFG. Mainprivateprototype build/cfg-identity-main/
cfg_dead_values.zig addsnumericORA0/EOR0/AND255 candidate/outputMaskNZ/stats
identities_removed;26puretests green. ParserworkerreadonlyreviewthenactualCLI
traces aftermainR30pin. Mainmustreview/applyprivatecfg +importnewtests,565ish
fullunit/build/pin/Peddle/fullhost beforeacceptance. QAnewtaskbuild/cfg-identity-qa-agent
new/oldCFGgraphs+6actualsources,actualstageproof, thenONEtargetedROMbatchgate.
Strategyworker ownsNEWword_zero_compare_plan.zig plan-onlyfutureR31 matcher,
no deletionauthorization;39HH00carrydiamonds projected~21kcywideindex, zero
coresites. MainlaterneedsreusablesharedCFGdeadOutputsAfter API, notcensusliveness.
Sharedproduction staysfrozen untilR30reviewready; no permission/blocker/complete.

R30readonlyreviewcomplete: no correctnessgap; updatepublicrewritecommentfor
identitysemantics whenapplyingprototype. QAcorrectlynotednewidentitydeletionmay
ENABLEexistingliteralDCE: lda0;ora0;lda7;rts losesora0andnowlda0. Independent
newdelta proof MUSTallow separatelyproved newlydeadliteral outputs(A/NZetc),
notclaimonlyidentitylinesmaychange. ProveeachremovedcandidateonFINALsurviving
CFG;reverseprogressiveproduceralreadydoes. ExistingTDDcoversmixedcase. Main
productionCFGstillR29unchanged; firstnextactioncopyreviewedprivateCFG +import
cfg_identity_tests,updatecomment,units/build/pin. No unfinishedR29requirement.

## R30 Production Frozen — Final Evidence/ROM Cleanup Pending

R30reviewedCFGidentityextension applied (ORA0/EOR0/AND255, outputMaskNZ only,
Stats.identities_removed). New11TDDtests imported; oneoldALUtest nowchecks
AND255/AND129 inactualrawemitter, finalpipeline retainslowA/PHA/TXA/AND129 and
omitsAND255. All577units/full173lang/546compilefail/7runtimefail/109smoke/
74sections/96demos/8reports green. Actualimmutablepin round30/zp64c
209eb8883c852e44140c566b81a5d20d48383b13095f29c8f032d0270e7d52ed.
288afterfrozen:38smaller/-208B/no growth37faster2slower. Default4360B559969cy
(original41.00%fewercycles/35.57%smaller),scalar4038B543747,scratch4371B559057.
Allsource labelsequencesstable. Exactregressiontraces round30-regressions.json:
enumgame+16hexNibbleBCCpage-6EOR=+10; scratchrelations+30if4BCSpage+11copyBNE
page-30ORA=+11.107identities=214nominalB,actual208B:arraysfixture3identities-6B
cancelledbyexistingmul16pad22→28B;JMPalreadyactive,loopstill0C00,cycles-6.

NativeQAallgreenreported2,828,096pairedcases,1,413,792D:
90graphs1,474,560/737,280D +loops147,456/73,728D +words1,205,568/602,784D +
ROMfold512D0. Nineentrypairs18runs plusseparatemodeledROMentrypair2runs.
ActualCLItripleidentities10native+288corpus;43native/107corpusnewidentitydeletions,
noactualnewliteral/carrydelta,103guardedidentity; fullcode/data/policy/claims/
lifecycle preserved. SyntheticprogressivecasecoversnewlyenabledliteralDCE.
ExactlyONEactualROMgatepassed209pin:SYS2061,IRQ51→52,81FF/DA5Flive,
fold5BA0→consume/result5BA8,A=X5B,142BASIC+14claimedB/7claimsrestored,
RTSE147/SPF7→F9/Iclear,BASICPOKEA8+PRINT1000/READY. QAownedVICE40694/harness40689
mustobserveabsence+exit0 andFREEZEdurablebundlebeforemainacceptance/baselineR31.
R29loopoptdeclinesROMimage(numericKERNALcontrolguard); actualROMbenefitR30
EOR0in9folditerations (18nominalcycles), notR29loop or hardwareperfclaim.

R31NEWword_zero_compare_plan.zig frozen2d3623...18units;43shapes/37NZdead on
actualR30postCFG usingPRIVATEsharedCFGqueryprototype build/cfg-query-agent/
cfg_dead_values.zig0f5b4837...,36tests/OOMgreen and820old/newoutput+ALL5Stats
identical. MainreviewedAnalysisownership/queryAPI correct; NOproductionAPIyet.
Strategyworker nowownsNEWword_zero_compare_rewrite.zig alwaysfreshactualquery
andcurrentbufferrevalidation, processdescending, CPX/BNE/CMP0carryidentity;
privatecoherenttestsusequeryprototypeuntilmainintegratesafterR30accepted.
Parserworkerread-onlyNEWPRIVATE_TAIL_CALL_STRATEGY.md/census. QAfreezesR30bundle.
Mainownsallsharedintegration/metrics. Do not mutateR30sourcepinwhilefinalproof.

## R30 ACCEPTED — R31 Actual Integration Is Next

DurableR30bundle11filespresent andread, no remainingR30requirement. Native
2,828,096PAIRS/1,413,792D (5,656,192individualphaseexec), 9entrypairs18runs+
1modeledROMentrypair2runs separately; exactly1actualROMapp. 24rejectedchecker
mocks/5positivecontrols separate. ActualROMowned40694/40689ABSENT,exit0.
577units/fullhost/74sections/96demos/8reports green;38smaller-208B/37faster/
2tracedslower/all288labelsstable/103guardedidentity. 107corpus/43nativeidentity
removals, noactualnewliteral delta;allotherrawcode/data/policy/claims/lifecycle
same. Sourcepin209eb8883c852e44140c566b81a5d20d48383b13095f29c8f032d0270e7d52ed.
History/testing/learnings updated. Exact288PRG+inputhashes baselineR31 frozen.

R31notintegrated yet. MainreviewedprivatequeryAnalysis/outputsDeadAfterLine
ownership+semanticscorrect;820byte/statidentities unchanged,36privateunit/OOM.
Copybuild/cfg-query-agent/cfg_dead_values.zig toproduction AFTERbaseline (nowdone),
copyquery_tests.zig→src/codegen/tass64/cfg_query_tests.zig+testrootimport.
Newsource word_zero_compare_plan.zig2d3623...unimported/frozen18units;
word_zero_compare_rewrite.zig d731954fe18939823d29391c5453abf55133efe2c2da43452d594e1f5f1fb126
unimported/frozen39units, actualpreexistingR30postCFG288bufferproof37pairs/14images/
148NOMINALB,no othertext. ImportsqueryAPIcurrentlyONLYprivatecoherentpkg, so
productioncfgmustgainreviewedAPIbeforewiringnewrewrite. MainstillneedsNEW
word_zero_compare_backend_tests.zig actualparser/emitter/pipeline tests(typed
u16if<HH00/>=HH00 positive;nonzero/equality/NZlivevoid/ASM/moduleplacement
controls; emitter-derivedPHPobserverexplicitlysynthetic). Integratepipeline
AFTERCFG BEFORE DSE/storage, existingmodule/placementguard. No newlabels.

QA nexttask build/word-zero-qa-agent:before209pin,carrygraphsfull16bitAXdomain
D0/D1 and64flagsedges,actualwordcompareCLI3profiles+3wideindexentries/corePRG
identity,actualprivateCLIpre/postwordstages whenafterpinready. NoVICEthisround.
Strategyworkerwordrewritefinished; reuseslotforreview/nextprep ifneeded; parser
nowread-onlyZERO_PAGE_LOCALS_STRATEGY.md aftertailresearch(14leaf8variants,
zero legalcoretailwin;taildeferred). Localsrawcore38cells54Bbeforeuse/escape
filter, promisinglargerZPoptimization requiresmainupdateddesign/requirements.
Goalactive/notcomplete, no blocker. Mainowns sharedcfg/root/pipeline/metrics.

R31backendtests nowDELEGATEDtooscar_zp_strategy: ownNEWunimported
word_zero_compare_backend_tests.zig only; mainMUSTNOTwriteitconcurrently.
Privatecoherentquerycopy permitsbeforewiringexpectedpositiveRED/controlsGREEN.
QAcarrygraphs/sourceprepactivebeforepin209;nextafterpinmainmustsendactualhash.
ParsercontinuesZPlocalstrategy/privateactualexistinglifecyclecostprobe. Current
generatorALREADYcontiguousXsave/restoreloops>2B/initloops>=5B;42→95Bpool
shouldkeepcodebodyssame. Extra53Bsnapshotdataoffsetby53Bremovedsourcecells,
so112directrefs≈112Bbodywinprojection;actualgeneratorcoststillbeingverified.
No lifecyclerewrite/CLIflag/newsourcepolicy neededforresearch. Privatecensus
rawfixedbytecountsnotyettypedproducerproof. R30allacceptedandgoalactive.

## R31 ACCEPTED — R32 Safety Guard Under Worker Implementation

All618units/fullhost/74sections/96demos/8reports green.288same-source14smaller/
-148B/no growth13faster1+132dataarrayregression traced135indexedpenalties-3BNE.
Wide/default1278B710742cy,scratch1279B682640,scalar1266B681398;32Bsmallerper
variant and~20–21kcyfaster. Core3PRGsidentical(default4360B559969cy41%below
original). Native2,544,512pairs/1,272,256D,6entrypairs12runs,3coreidentitycontrols,
28rejectedmocks. Actual9native60diamonds/288corpus37diamonds,allremainingrawtext/
claims/lifecycleexact,103guardedidentity; durable round31-*bundle complete.
Pin399fbe175432d40e8c9c2c317eaef2fa3d623560688060f6571307153fe7af1c.
BaselineR32exact288PRG/source/inputhashesfrozen. NoR31VICE;R30latestrealROM.

Mainapproveddesign/requirementsforlocals beforeanyproducer. New
ZERO_PAGE_LOCALS_IMPLEMENTATION_PLAN.md +requirements/roadmap/northstar9.2
updates; no localsenabled. Aliasworkerfoundsame-nameproofgap andactual
layout-sensitive&neighbor−1counterexample (scratch5/scalars96); no stableprivate
frameadjacencyABIclaim. Core53Bceilingrequires33indexed+34indirect proof,
finitepointeroriginsMainGame/Trial andactualgeneratedcopy/loop/indexbounds.
Auditworker owns NEWZERO_PAGE_LOCAL_ALIAS_PROOF.md/privatebuild +existing
zero_page_scalars.zig EXCLUSIVELY nowauthorizedR32guardimplementation.
Global retainedint_from_ptrORunproved/nonliteralptr_from_int taint; overrideONLY
otherwiseeligible decision→Reason.layout_observer,preservealloldexclusions.
Unreachableobserversnotglobal. LiteralC64ptrcontrolskeepoldbehavior. No new
locals/allocation/flags/sourcegrammar. Broaderpointer/indexproofstilloutstanding.
SharedparameterDecisionsalsoauthorizescallargrewrites,so30images/104selections
(19images)/12ZPclaims22B(3scalars)mayfallback;NOoff/scratchPRGidentitypromise
forthissafetyrepair. Core0casts soall25params38B/71calls9finalwordsshouldstay.
MainMUSTNOTeditworkerownedscalarfileuntilfrozen. Mainownsparameter-map replay
allowearlierphysicalexclusionunderlayout_observerwhileforbiddingclaims, backend
source/tests/root/build/pin/fullbaselinehistory. QA taskbuild/zp-layout-qa-agent
10targetedpairedmodecontrols; no extraVICE/no repeatedmillionsnative.

Parserworkerfinished src/parser.zig cleanup (3parseIferrdefers),2newregression/
OOMtests preservebare-returnUnexpectedToken. Before10leaks,nowparser84+combined
620tests pass. SHAe769b4a8ad2a6630356e61a1ce3379746262ebac42e77d02d9a5e40dc83ca25a.
Durable AgentWorking/parser-if-ownership-fix.json. No grammarfeature/diagnostic
change, no install; R31pinned399sourcecopyimmutable. NextR32pinwillincludefix.
Allagentsfuturetasks:scalarworkerGuard+aliasdoc;QApairedsafetytests;parseridle
(canreview/newtypedfactsprivateprototype later). Goalactive/notblocked/complete.

## R32 measured — targeted acceptance proof pending

Production is frozen at compiler SHA256
`4078433861fd0ceb29e63fe131f824fced1c6ab8144267aba598e5a9cfb0097a`.
The retained-program `layout_observer` guard, map replay and backend tests are
integrated, together with the separately documented parser reject-path cleanup.
All 637 unit tests and the full host/section/demo/report suites pass. Exact same
288-source measurement against accepted R31: 18 PRGs grow by 1,109 bytes, sixteen
cases slow down and two speed up; no source label sequence changes. All three
core PRGs remain identical (default 4,360 bytes/559,969 stepped cycles).
These are safety fallback costs, not an optimization win. See
`optimization/round32-comparison.md` for every changed row. Twelve independent
native profile replays now reproduce exact host cycles/assertions for the six
page-copy/wide-index policy cases. Default page-copy gains 537 cycles because
777 taken-branch page penalties disappear despite 240 extra other cycles;
default wide-index gains 968 because 1,024 page penalties disappear despite
56 extra other cycles. These two speedups are layout effects, not evidence
that retaining staging improves generated instructions. Full opcode/branch/
indexed counts and artifact hashes: `optimization/round32-layout-cost-profiles.json`.

QA owns 42 targeted before/after CLI programs, retained-emission/argument-stage
identity proof, source-specific native oracles, maps and lifecycle replay. R32
is not accepted until that evidence is frozen. No VICE run this round; R30 is
the latest actual stock-ROM return-to-BASIC checkpoint.

The read-only R33 review in `ARGUMENT_LAYOUT_PROOF_STRATEGY.md` found a separate
way to recover argument-store motion without relaxing zero-page placement:
validate the complete scalar copy phase and matching typed callee, and prove
both temporary and destination frames are visible RAM. Its private 45,056 paired
native calls pass; these are proof experiments, not full compiler performance
results. A forged inter-copy PHP observer and a temporary under BASIC ROM expose
why both additional guards are necessary. The worker now prepares the candidate
in a private tree only. Production stays frozen until R32 acceptance.

The private typed local inventory is also frozen and reviewed for API/ownership:
139 tests and 22 real CLI cases preserve complete PRGs/assembly/labels. It is
typed provenance, not allocation permission. A separate private proof prototype
now addresses cross-base/indexed/indirect aliases before any local allocation.
Runtime capacity is root plus three workers despite the user's authorization
for up to ten; all three worker slots are in use. Goal remains active.


## R32 accepted — R33 exact baseline frozen

All targeted gates are green and the six durable QA reports are frozen.
Main verified 1,245 embedded artifact hashes, all 72 source-freeze hashes and
all build/measurement hashes. Acceptance is recorded in
optimization/round32-build-verification.json. Exact counts: 42 source pairs,
84 stage phase programs, 2,460 per-image calls, 78 entry runs, 312 lifecycle
components and 78 map replays. Call AXYP recording is not misreported as an
independent all-flags oracle; source/results, exact lifecycle and same-image
fallback checks retain their distinct scopes. No locals enabled; unknown
pointer/index domains remain unproved. All safety fallback costs stay visible.

R33 baseline reuses the exact accepted 288 R32 PRGs with verified source and
transitive input hashes; compiler407 copied to build/opt-baseline/round33.
Main owns new private argument_layout_backend_tests.zig: positive recovery RED
under R32, later indirect-volatile suffix negative GREEN in all four policies.
The argument worker owns private proof/rewrite implementation and reviewed
updates to the two intentionally changed R32 call-transfer expectations.
QA slot can now verify integrated R33 stages/native preservation. Production
may advance only after the candidate is frozen and reviewed. Typed-facts worker
continues independent alias proof; no allocation or classifier relaxation.


## R33 integrated and measured — actual-stage QA pending

Pin `b75db3fb15cdd854c2b0d22735edf01020656a1efd5a432113213a1e2c677a95`;
all 74 source files frozen. New complete call grammar/typed callee/capture
validator plus both-frame visibility proof locally admits layout_observer for
argument motion only. The placement classifier and Decision.eligible() remain
unchanged. Main reviewed the full candidate and changed only the two R32
expectations that deliberately required old staging; placement/map, volatile
read order and older exclusions remain asserted. Two new actual-backend groups
were written first: recovery RED, later indirect-read negative GREEN on R32.

All 649 units, 40 targeted Peddle cases and complete host/section/demo/report
suites pass. Exact 288-source measurement: eighteen smaller PRGs / -1,063 bytes,
sixteen faster and two slower. All source label sequences are identical.
The two slower default page/wide cases are the reverse of R32's already proved
layout effects (+537/+968 cycles); complete PRG hashes authorize reusing those
exact traces without inventing new native runs. round33-regressions.json records
this. All three core binaries remain identical.

Against R31, 285 complete PRGs are byte-identical. Only scalar active/page/wide
variants differ: +20/+13/+13 bytes; -57/+3,979/+1,242 cycles. The remaining
46-byte cost preserves the R32 parameter-placement guard. R33 recovers safe
argument motion; it is not a new gain beyond R31 or a parity claim.

The consumer worker's actual frozen candidate has 45,056 paired native calls
(22,528 D set) covering 88 regions/118 selected arguments, including the 104
corpus selections/33 final words. It preserves exact CPU/ZP/page1/source frames,
excluding only explicitly discarded private capture bytes. Durable candidate
proof, native and provenance reports are copied under optimization/round33-*.
Integrated actual CLI stage/map/entry QA is still required before acceptance.
No VICE. Other workers pursue typed whole-image alias proof and fresh measured
Oscar64/Prog8 hot-path opportunities; no other production edits are authorized.


## R33 accepted — R34 baseline pinned

All integrated stage/entry/map/lifecycle gates frozen green. Main verified1,310
embedded QA artifact hashes and all74 production source hashes. Accepted build
report updated; exact288 R34 baseline and compilerb75 copied before new edits.
Source pairs39/stage phases78; argument recovery104/33finalwords; entryphases28;
mapaudits78; component executions140mapdriver+52entrydriver; mocks39 separate.
The private45,056/22,528D evidence binds exactly to actual19 corpus buffers and
production proof/rewrite hashes; no duplicated execution count. Corpus parameter
policy maps288 exact; guarded module/placement PRGs103 exact. See current NEXT.

Next R34 is a bounded pointer-address addition rewrite retaining all scratch/
pointer writes. Private worker owns new proof/rewrite/arithmetic evidence, main
owns integration/backend/fullmeasurement; QA will prepare source-stage/entry
coverage. Typed-facts worker continues actual source-origin/index proof. No
new local allocation or generic eligibility relaxation. Goal remains active.


## R34 accepted — R35 baseline and parallel work

Pin e9ead98687c635baa951341ba4e8344a2b7ac17e4c9b5b04738ada121aef22d3.
Main verified482QA artifact references/76sources, all661/fullsuites green.
Exact288 comparison:20smaller−716B/20faster/no growth/no slowdown;160forwarded
setups42ZP explain all716bytes.103guarded PRGs and288parameter/policymaps exact;
core3identical.12native profiles decompose every page/wide gain: defaultpage
−41742=6957×6; defaultwide−40984=6660×6+1024page penalties removed. Kernel gains
separate. Original239 cumulative−27254B/124faster/none slower. Durable findings,
learnings/testing/build verification and pointer-cli QA bundle updated. NoVICE.
ExactR35baseline288/artifacts/compilere9 frozen before changes.

R35worker privatelyextends R29 to ordinary single-edge A reloads and forward
header chains, explicit unchangedLDA roots. QA caught mixed backwardlegacy
root-rewrite corner; worker now pins roots across ALL candidate families and
independently audits final roots, with regression test. Main owns newsource
backend/integration/measurement; QA preparesactualstage/entry rooted replay.
Allproduction76sources remain R34frozen.

Typed-facts worker's private realemitter field views/source joins now establish
conditional containment70/73core source accesses; remaining3are Game count
indexed moves/history. Generic call/reset summary finds max10 but o_history[10]
overlaps move_count, so it is NOT yet an inductive effect proof. Do not assume
that field survives its own indexed writes. Unknown public pointer domains also
pin existingparameter candidates. No newlocals allocated; sourceDclear ABI is
explicit and may be used, while machine rewrites still prove D1 exactly.


## R35 accepted — cumulative answer delivered, R36 baseline frozen

Pin1eb9d43cfd93efd39f41b3395331e6773e5202de37cbf7fee8b93826cb7db46d;
main438QA hashrefs/77sources verified.678/fullsuites green.7smaller−99B/7faster/
no regressions. Default4332B552730cy;scalar4017B537247;scratch4343B551662.
Sixprofiles exactlysplitinstruction/layout savings7090+149(default),6393+107
(scalar),7090+305(scratch). Scalar21B measured, not earlier17projection. All288
parameter/policy arrays/source labels and103guardedPRGs exact. R35native graph
5931008/2965504D includes7552bounded controls; source1504/752D,entries20,
map20/lifecycle40+40 separate. Verifiedpointercallbindings378 onlyBoard→Trial9B.
No newVICE. Fixed239corpus−27298B/124faster/none slower, core−41.8%cycles/−36%size.
User's cumulative status question answered with controlled original-to-R35 table;
overall-through-round35.md is self-contained. Goal remains active, notcomplete.

R36exact288baseline/compiler1eb frozen. Private retainedhandoff candidate frozen/
released: originalfacts only, sharedpipeline, retainedinventory +normal0allocator
cost,314focused/666root tests/23CLI tripleidentities +sidecar decline. Mainnext
reviews/integrates byte-neutral infrastructure (no allocation claim). Three
workers nowown NEWprivate structuredaccessproducer, pass-lineage/switch audit,
and exhaustiveunknownmemory-domain strategy. Originalfrozen checkpoints intact.
Counterrefinement11tests closes3conditional sourcegaps viaoverlapKILL/reset,
all73conditional; root64B correction is archived. All38local/25param proof rows
still NOTPROVEN until lowering/clobber/switch/pool obligations close. No masks,
source name allowlists, hidden countershortcut or newcompilerflags.
