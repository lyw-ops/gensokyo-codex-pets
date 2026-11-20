import Foundation

var checks = [String]()
func check(_ name: String, _ body: () -> Bool) {
    guard body() else { fputs("FAILED: \(name)\n",stderr); exit(1) }
    checks.append(name)
}
func working() -> PetBehavior {
    let model = PetBehavior(now:0)
    model.setBase("working",now:0)
    return model
}

let a = working()
a.click(now:1)
check("click interrupts working with an immediate response") { a.presentation(now:1.1).node == "react_notice" }
a.setBase("needs_input",now:1.2)
check("work changes during a reaction do not erase the reaction") { a.presentation(now:1.3).node == "react_notice" }
check("reaction returns to the latest waiting base") { a.presentation(now:1.6).node == "needs_input" }

let b = working()
b.click(now:0); b.click(now:0.1)
check("double click escalates to poke") { b.presentation(now:0.11).node == "react_poke" }
b.click(now:0.2); b.click(now:0.3)
check("four rapid clicks escalate once") { b.presentation(now:0.31).node == "react_annoyed" }
check("annoyed selects authored art for the full reaction hold") { b.presentation(now:0.31).usesAnnoyedArt && b.presentation(now:1.49).usesAnnoyedArt }
check("reduced motion suppresses annoyed art but keeps its caption") { let p=b.presentation(now:1.49,motionAllowed:false); return !p.usesAnnoyedArt && p.frame == 0 && p.caption == "啧，再闹就退治你" }
for t in [0.4,0.5,0.6,1.0,1.4] { b.click(now:t) }
check("click spam does not extend or queue locked reactions") { b.presentation(now:1.6).node == "work_fallback_tier_0" }
check("annoyed art is cleared on return to work") { !b.presentation(now:1.6).usesAnnoyedArt }
b.click(now:2)
check("annoyed reaction has a cooldown") { b.presentation(now:2.1).node == "work_fallback_tier_0" }
b.click(now:3.6)
check("clicks recover after cooldown") { b.presentation(now:3.61).node == "react_notice" }

let c = working()
c.feed(now:0)
c.beginDrag(now:0.2)
check("physical drag immediately owns the body") { c.presentation(now:0.3).node == "drag_float" && c.presentation(now:0.3).frame == 0 }
c.setBase("needs_input",now:0.4)
c.endDrag(now:0.5); c.click(now:0.6)
check("landing is not replaced by a queued click") { c.presentation(now:0.7).node == "drag_land" }
check("drag release returns to latest work state") { c.presentation(now:0.9).node == "needs_input" }
c.endDrag(now:1)
check("repeated release cannot replay landing") { c.presentation(now:1.1).node == "needs_input" }

let d = working()
d.click(now:0); d.setBase("failed",now:0.1); d.feed(now:0.2); d.click(now:0.3)
check("failure preempts and suppresses reactions") { d.presentation(now:0.4).node == "failed" }
d.beginDrag(now:0.5); d.endDrag(now:0.6)
check("failure remains visible during pointer relocation") { d.presentation(now:0.7).node == "failed" }

let e = working()
e.setBase("working",now:0.7)
check("same base metadata updates do not reset phase") { e.presentation(now:0.8).frame == 16 }
e.feed(now:1); e.feed(now:2); e.setBase("idle",now:3)
check("feeding runs exactly once despite repeat requests") { e.presentation(now:4.9).node == "eat_onigiri" && e.presentation(now:5.1).node == "idle_relaxed" }

let f = PetBehavior(now:0)
check("unobserved work never looks like observed idle") { f.presentation(now:100).node == "disconnected" }
f.setBase("unknown",now:101); f.click(now:102)
check("reduced motion preserves feedback without image motion") { let p=f.presentation(now:102.2,motionAllowed:false); return p.frame == 0 && p.caption == "嗯？来参拜的？" }
check("reaction preserves unknown coverage on return") { f.presentation(now:103).node == "unknown" }

let g = PetBehavior(now:0)
g.setBase("working",now:0)
check("working uses honest tier-0 fallback without changing observed base") { g.presentation(now:19.9).node == "work_fallback_tier_0" && g.base == "working" }
check("long working periods never start an automatic meal") { g.presentation(now:200).artwork == .standing && g.action == nil }
g.setBase("needs_input",now:201)
check("waiting remains standing and never triggers autonomous eating") { let p=g.presentation(now:400); return p.node == "needs_input" && p.artwork == .standing && !p.wantsAnimation }

let task2 = PetBehavior(now:0)
task2.setWorkStatus("working",activeTaskCount:2,now:0)
check("working plus two tasks enters the explicit task_2 runtime identity") {
    let p=task2.presentation(now:0); return p.node == "work_eating_task_2" && p.artwork == .workEatingTier2 && p.frame == 0
}
check("task_2 loops continuously without mutating observed task truth") {
    let frames=[0.0,0.1,1.5,1.6,3.2].map{task2.presentation(now:$0).frame}
    return frames == [0,1,15,0,0] && task2.base == "working" && task2.activeTaskCount == 2
}
check("reduced motion holds the declared task_2 representative frame") {
    let p=task2.presentation(now:0.9,motionAllowed:false)
    return p.artwork == .workEatingTier2 && p.frame == 0 && !p.wantsAnimation
}
check("missing task_2 runtime asset degrades explicitly to standing") {
    let p=task2.presentation(now:1.0,availableWorkTiers:[])
    return p.artwork == .standing && p.node == "work_fallback_tier_2"
}

let task1 = PetBehavior(now:0)
task1.setWorkStatus("working",activeTaskCount:1,now:0)
check("working plus one task enters the explicit task_1 runtime identity") {
    let p=task1.presentation(now:0,availableWorkTiers:[1,2,3,4,5])
    return p.node == "work_eating_task_1" && p.artwork == .workEatingTier1 && p.frame == 0 && p.wantsAnimation
}
check("task_1 plays its 24-frame emote loop without mutating observed task truth") {
    let outputs=[0.0,0.125,1.0,10.0].map{task1.presentation(now:$0,availableWorkTiers:[1,2,3,4,5])}
    return outputs.map{$0.frame} == [0,1,10,4] && outputs.allSatisfy{$0.wantsAnimation} && task1.base == "working" && task1.activeTaskCount == 1
}
check("missing task_1 runtime asset degrades explicitly to standing") {
    let p=task1.presentation(now:1.0,availableWorkTiers:[2,3,4,5])
    return p.artwork == .standing && p.node == "work_fallback_tier_1"
}

let task3 = PetBehavior(now:0)
task3.setWorkStatus("working",activeTaskCount:3,now:0)
check("working plus three tasks enters the explicit task_3 runtime identity") {
    let p=task3.presentation(now:0,availableWorkTiers:[2,3])
    return p.node == "work_eating_task_3" && p.artwork == .workEatingTier3 && p.frame == 0 && p.wantsAnimation
}
check("task_3 plays its 24-frame emote loop without mutating observed task truth") {
    let outputs=[0.0,0.125,1.0,10.0].map{task3.presentation(now:$0,availableWorkTiers:[2,3])}
    return outputs.map{$0.frame} == [0,1,10,4] && outputs.allSatisfy{$0.wantsAnimation} && task3.base == "working" && task3.activeTaskCount == 3
}
check("missing task_3 runtime asset degrades explicitly to standing") {
    let p=task3.presentation(now:1.0,availableWorkTiers:[2])
    return p.artwork == .standing && p.node == "work_fallback_tier_3"
}

let task4 = PetBehavior(now:0)
task4.setWorkStatus("working",activeTaskCount:4,now:0)
check("working plus four tasks enters the explicit task_4 runtime identity") {
    let p=task4.presentation(now:0,availableWorkTiers:[2,3,4])
    return p.node == "work_eating_task_4" && p.artwork == .workEatingTier4 && p.frame == 0 && p.wantsAnimation
}
check("task_4 plays its 24-frame emote loop without mutating observed task truth") {
    let outputs=[0.0,0.125,1.0,10.0].map{task4.presentation(now:$0,availableWorkTiers:[2,3,4])}
    return outputs.map{$0.frame} == [0,1,10,4] && outputs.allSatisfy{$0.wantsAnimation} && task4.base == "working" && task4.activeTaskCount == 4
}
check("missing task_4 runtime asset degrades explicitly to standing") {
    let p=task4.presentation(now:1.0,availableWorkTiers:[2,3])
    return p.artwork == .standing && p.node == "work_fallback_tier_4"
}

let task5 = PetBehavior(now:0)
task5.setWorkStatus("working",activeTaskCount:5,now:0)
check("working plus five tasks enters the explicit capped task_5 runtime identity") {
    let p=task5.presentation(now:0,availableWorkTiers:[2,3,4,5])
    return p.node == "work_eating_task_5" && p.artwork == .workEatingTier5 && p.frame == 0 && p.wantsAnimation
}
check("task_5 plays its 24-frame emote loop without mutating observed task truth") {
    let outputs=[0.0,0.125,1.0,10.0].map{task5.presentation(now:$0,availableWorkTiers:[2,3,4,5])}
    return outputs.map{$0.frame} == [0,1,10,4] && outputs.allSatisfy{$0.wantsAnimation} && task5.base == "working" && task5.activeTaskCount == 5
}
check("missing task_5 runtime asset degrades explicitly to standing") {
    let p=task5.presentation(now:1.0,availableWorkTiers:[2,3,4])
    return p.artwork == .standing && p.node == "work_fallback_tier_5"
}

let enterTier2=PetBehavior(now:0)
enterTier2.setWorkStatus("working",activeTaskCount:1,now:0)
enterTier2.setWorkStatus("working",activeTaskCount:2,now:1)
check("one to two tasks can leave the task_1 emote loop at once") {
    enterTier2.presentation(now:1.0,availableWorkTiers:[1,2,3,4,5]).artwork == .workEatingTier2
}
let leaveTier2=PetBehavior(now:0)
leaveTier2.setWorkStatus("working",activeTaskCount:2,now:0)
leaveTier2.setWorkStatus("working",activeTaskCount:3,now:0.2)
check("two to three tasks finishes the current chew loop before selecting task_3") {
    leaveTier2.presentation(now:1.59).artwork == .workEatingTier2 &&
    leaveTier2.presentation(now:1.6,availableWorkTiers:[2,3]).artwork == .workEatingTier3
}
let tier2To4=PetBehavior(now:0)
tier2To4.setWorkStatus("working",activeTaskCount:2,now:0)
tier2To4.setWorkStatus("working",activeTaskCount:4,now:0.2)
check("two to four tasks finishes the current chew loop before selecting task_4") {
    tier2To4.presentation(now:1.59,availableWorkTiers:[2,3,4]).artwork == .workEatingTier2 &&
    tier2To4.presentation(now:1.6,availableWorkTiers:[2,3,4]).artwork == .workEatingTier4
}
let tier2To5=PetBehavior(now:0)
tier2To5.setWorkStatus("working",activeTaskCount:2,now:0)
tier2To5.setWorkStatus("working",activeTaskCount:8,now:0.2)
check("two to five-plus tasks finishes the current chew loop before selecting task_5") {
    tier2To5.presentation(now:1.59,availableWorkTiers:[2,3,4,5]).artwork == .workEatingTier2 &&
    tier2To5.presentation(now:1.6,availableWorkTiers:[2,3,4,5]).artwork == .workEatingTier5
}
let leaveTier3=PetBehavior(now:0)
leaveTier3.setWorkStatus("working",activeTaskCount:3,now:0)
leaveTier3.setWorkStatus("working",activeTaskCount:2,now:0.2)
check("three to two tasks can leave the emote loop at once") {
    let p=leaveTier3.presentation(now:0.2,availableWorkTiers:[2,3]); return p.artwork == .workEatingTier2 && p.frame == 0
}
let leaveTier4=PetBehavior(now:0)
leaveTier4.setWorkStatus("working",activeTaskCount:4,now:0)
leaveTier4.setWorkStatus("working",activeTaskCount:3,now:0.2)
check("four to three tasks can leave the emote loop at once") {
    let p=leaveTier4.presentation(now:0.2,availableWorkTiers:[2,3,4]); return p.artwork == .workEatingTier3 && p.frame == 0
}
let leaveTier5=PetBehavior(now:0)
leaveTier5.setWorkStatus("working",activeTaskCount:7,now:0)
leaveTier5.setWorkStatus("working",activeTaskCount:4,now:0.2)
check("five-plus to four tasks can leave the emote loop at once") {
    let p=leaveTier5.presentation(now:0.2,availableWorkTiers:[2,3,4,5]); return p.artwork == .workEatingTier4 && p.frame == 0
}
let leaveWorking=PetBehavior(now:0)
leaveWorking.setWorkStatus("working",activeTaskCount:2,now:0)
leaveWorking.setWorkStatus("idle",activeTaskCount:0,now:0.2)
check("two to zero tasks leaves working immediately with no stale task_2 frame") {
    let p=leaveWorking.presentation(now:0.21); return p.artwork == .standing && p.node == "idle_relaxed"
}
let capped=PetBehavior(now:0);capped.setWorkStatus("working",activeTaskCount:9,now:0)
check("five-plus tasks stays capped at the explicit tier-5 identity") {
    let p=capped.presentation(now:1,availableWorkTiers:[2,3,4,5])
    return capped.activeTaskCount == 9 && capped.displayedFoodTier == 5 && p.node == "work_eating_task_5" && p.artwork == .workEatingTier5
}

let clickTier=PetBehavior(now:0);clickTier.setWorkStatus("working",activeTaskCount:2,now:0);clickTier.click(now:0.2)
check("click reaction answers at once over the task_2 loop") { clickTier.presentation(now:0.21).artwork == .workEatingTier2 && clickTier.presentation(now:0.21).node == "react_notice" }
clickTier.setWorkStatus("working",activeTaskCount:3,now:0.3)
check("click recovery reads the newest count instead of restoring stale task_2") { clickTier.presentation(now:0.8,availableWorkTiers:[2,3]).artwork == .workEatingTier3 }
let dragTier=PetBehavior(now:0);dragTier.setWorkStatus("working",activeTaskCount:2,now:0);dragTier.beginDrag(now:0.2)
check("drag immediately preempts task_2") { dragTier.presentation(now:0.21).node == "drag_float" && dragTier.presentation(now:0.21).artwork == .standing }
dragTier.setWorkStatus("working",activeTaskCount:4,now:0.3);dragTier.endDrag(now:0.4)
check("drag recovery uses the newest tier and never restores task_2") {
    dragTier.presentation(now:0.71,availableWorkTiers:[2,3,4]).artwork == .workEatingTier4
}
let tier2To1=PetBehavior(now:0);tier2To1.setWorkStatus("working",activeTaskCount:2,now:0);tier2To1.setWorkStatus("working",activeTaskCount:1,now:0.2)
check("two to one task finishes the current chew loop before selecting task_1") {
    tier2To1.presentation(now:1.59,availableWorkTiers:[1,2,3,4,5]).artwork == .workEatingTier2 &&
    tier2To1.presentation(now:1.6,availableWorkTiers:[1,2,3,4,5]).artwork == .workEatingTier1
}
let clickTier1=PetBehavior(now:0);clickTier1.setWorkStatus("working",activeTaskCount:1,now:0);clickTier1.click(now:0.2)
check("click immediately preempts task_1") { clickTier1.presentation(now:0.21,availableWorkTiers:[1,2,3,4,5]).node == "react_notice" }
clickTier1.setWorkStatus("working",activeTaskCount:3,now:0.3)
check("click recovery leaves task_1 for the newest exact count") { clickTier1.presentation(now:0.8,availableWorkTiers:[1,2,3,4,5]).artwork == .workEatingTier3 }
for state in ["failed","needs_input"] {
    let m=PetBehavior(now:0);m.setWorkStatus("working",activeTaskCount:1,now:0);m.setWorkStatus(state,activeTaskCount:state == "failed" ? 0 : 1,now:0.2)
    check("\(state) immediately preempts task_1") { let p=m.presentation(now:0.21,availableWorkTiers:[1,2,3,4,5]);return p.artwork == .standing && p.node == state }
}
let reducedTier1=PetBehavior(now:0);reducedTier1.setWorkStatus("working",activeTaskCount:1,now:0)
check("reduced motion holds the same task_1 still") {
    let p=reducedTier1.presentation(now:3,motionAllowed:false,availableWorkTiers:[1,2,3,4,5]);return p.artwork == .workEatingTier1 && p.frame == 0 && !p.wantsAnimation
}
let clickTier4=PetBehavior(now:0);clickTier4.setWorkStatus("working",activeTaskCount:4,now:0);clickTier4.click(now:0.2)
check("click immediately preempts task_4") { clickTier4.presentation(now:0.21,availableWorkTiers:[2,3,4]).node == "react_notice" }
clickTier4.setWorkStatus("working",activeTaskCount:3,now:0.3)
check("click recovery leaves task_4 for the newest count") { clickTier4.presentation(now:0.8,availableWorkTiers:[2,3,4]).artwork == .workEatingTier3 }
for state in ["failed","needs_input"] {
    let m=PetBehavior(now:0);m.setWorkStatus("working",activeTaskCount:4,now:0);m.setWorkStatus(state,activeTaskCount:state == "failed" ? 0 : 1,now:0.2)
    check("\(state) immediately preempts task_4") { let p=m.presentation(now:0.21,availableWorkTiers:[2,3,4]);return p.artwork == .standing && p.node == state }
}
let reducedTier4=PetBehavior(now:0);reducedTier4.setWorkStatus("working",activeTaskCount:4,now:0)
check("reduced motion holds the same task_4 still") {
    let p=reducedTier4.presentation(now:3,motionAllowed:false,availableWorkTiers:[2,3,4]);return p.artwork == .workEatingTier4 && p.frame == 0 && !p.wantsAnimation
}
let clickTier5=PetBehavior(now:0);clickTier5.setWorkStatus("working",activeTaskCount:9,now:0);clickTier5.click(now:0.2)
check("click immediately preempts task_5") { clickTier5.presentation(now:0.21,availableWorkTiers:[2,3,4,5]).node == "react_notice" }
clickTier5.setWorkStatus("working",activeTaskCount:4,now:0.3)
check("click recovery leaves task_5 for the newest exact count") { clickTier5.presentation(now:0.8,availableWorkTiers:[2,3,4,5]).artwork == .workEatingTier4 }
for state in ["failed","needs_input"] {
    let m=PetBehavior(now:0);m.setWorkStatus("working",activeTaskCount:12,now:0);m.setWorkStatus(state,activeTaskCount:state == "failed" ? 0 : 1,now:0.2)
    check("\(state) immediately preempts task_5") { let p=m.presentation(now:0.21,availableWorkTiers:[2,3,4,5]);return p.artwork == .standing && p.node == state }
}
let reducedTier5=PetBehavior(now:0);reducedTier5.setWorkStatus("working",activeTaskCount:6,now:0)
check("reduced motion holds the same task_5 still") {
    let p=reducedTier5.presentation(now:3,motionAllowed:false,availableWorkTiers:[2,3,4,5]);return p.artwork == .workEatingTier5 && p.frame == 0 && !p.wantsAnimation
}
for state in ["failed","needs_input"] {
    let m=PetBehavior(now:0);m.setWorkStatus("working",activeTaskCount:2,now:0);m.setWorkStatus(state,activeTaskCount:state == "failed" ? 0 : 1,now:0.2)
    check("\(state) immediately preempts task_2") { let p=m.presentation(now:0.21);return p.artwork == .standing && p.node == state }
}
let pausedTier=PetBehavior(now:0);pausedTier.setWorkStatus("working",activeTaskCount:2,now:0)
check("pause stops the chew loop immediately at its safe still") { let p=pausedTier.presentation(now:0.73,motionAllowed:false);return p.artwork == .workEatingTier2 && p.frame == 0 && !p.wantsAnimation }

let h = working(); h.click(now:1); h.cancelTransient(now:1.1)
check("pausing cancels reactions without a deferred queue") { h.presentation(now:1.2).node == "work_fallback_tier_0" }
let i = working(); i.beginDrag(now:0); i.endDrag(now:0.1); i.click(now:0.2); i.click(now:0.41)
check("clicks discarded during landing do not count toward the next burst") { i.presentation(now:0.42).node == "react_notice" }
let j = working(); for t in [0.0,0.1,0.2,0.3] { j.click(now:t) }; j.setBase("failed",now:0.4)
check("failure immediately clears annoyed art") { !j.presentation(now:0.4).usesAnnoyedArt }
let idle = PetBehavior(now:0); idle.setBase("idle",now:0)
check("approved idle sequence uses original 20 fps frame indices") {
    [0.0,4.75,4.8,4.85,4.95,5.0,5.05,6.95,7.0].map { idle.presentation(now:$0).frame } == [0,95,96,97,99,100,101,139,0]
}
check("standing click uses only the approved eye frames") {
    idle.click(now:8)
    return idle.presentation(now:8.1).artwork == .standing && idle.presentation(now:8.1).frame >= 96
}
let meal = PetBehavior(now:0); meal.setBase("idle",now:0); meal.feed(now:1)
check("manual feeding selects eating with no work-state mutation") { meal.presentation(now:2).artwork == .eating && meal.base == "idle" }
meal.setBase("unknown",now:3)
check("feeding returns to standing with latest unknown state") { let p=meal.presentation(now:5.1); return p.node == "unknown" && p.artwork == .standing }
let failMeal = PetBehavior(now:0); failMeal.feed(now:1); failMeal.setBase("failed",now:2)
check("failure interrupts feeding to a static standing pose") { let p=failMeal.presentation(now:2.1); return p.node == "failed" && p.artwork == .standing && !p.wantsAnimation }
let pausedMeal = PetBehavior(now:0); pausedMeal.feed(now:1)
check("reduced feeding keeps standing and text only") { let p=pausedMeal.presentation(now:2,motionAllowed:false); return p.artwork == .standing && p.frame == 0 && !p.caption.isEmpty }
pausedMeal.cancelTransient(now:2)
check("pause cancels meal without replaying it later") { pausedMeal.presentation(now:100).artwork == .standing && pausedMeal.action == nil }
let dragIdle = PetBehavior(now:0); dragIdle.setBase("idle",now:0); dragIdle.beginDrag(now:1)
check("standing drag holds artwork without a made-up flight frame") { let p=dragIdle.presentation(now:1.1); return p.artwork == .standing && p.frame == 0 }
dragIdle.setBase("working",now:1.2); dragIdle.endDrag(now:1.3)
check("standing landing resolves the latest working state") { let p=dragIdle.presentation(now:1.7); return p.artwork == .standing && p.node == "work_fallback_tier_0" }
// Deterministic clock/random injection stays inside isolated model tests.
func quiet() -> PetBehavior {
    let m = PetBehavior(now:0,randomUnit:{0}); m.setBase("idle",now:0); return m
}
let auto = quiet()
check("observed idle must remain quiet for 60 seconds") { auto.presentation(now:59.99).artwork == .standing }
check("eligible attempt starts an eight-second meal without mutating idle") { auto.presentation(now:60).node == "idle_meal" && auto.base == "idle" }
check("automatic meal plays two exact 40-frame cycles") {
    [60.0,63.99,64.0,67.99].map { auto.presentation(now:$0).frame } == [0,39,0,39]
}
check("eight-second deadline returns directly to open-eye standing") { let p=auto.presentation(now:68); return p.artwork == .standing && p.frame == 0 && auto.action == nil }
check("meal completion enforces at least 180 seconds of cooldown") { auto.presentation(now:247.99).artwork == .standing && auto.presentation(now:248).node == "idle_meal" }
for state in ["working","needs_input","failed","round_ended","unknown","disconnected"] {
    let m=quiet(); _=m.presentation(now:60); m.setBase(state,now:61)
    check("new \(state) state preempts automatic meal and never schedules one") {
        m.presentation(now:61).artwork == .standing && m.presentation(now:1000).artwork == .standing && m.base == state
    }
}
let interrupted=quiet(); _=interrupted.presentation(now:60); interrupted.click(now:61)
check("click preempts automatic meal") { interrupted.presentation(now:61).node == "react_notice" }
check("interrupted meal also gets the full cooldown") { interrupted.presentation(now:62).artwork == .standing && interrupted.presentation(now:240.9).artwork == .standing && interrupted.presentation(now:241).node == "idle_meal" }
let dragged=quiet(); _=dragged.presentation(now:60); dragged.beginDrag(now:61)
check("drag preempts meal without scheduling while held") { dragged.presentation(now:1000).node == "drag_float" }
dragged.endDrag(now:1000); _=dragged.presentation(now:1000.4)
check("release requires a fresh quiet interval") { dragged.presentation(now:1060).artwork == .standing }
for gate in [false,true] {
    let m=quiet(); _=m.presentation(now:60)
    let held=m.presentation(now:61,motionAllowed:gate,mealsAllowed:!gate)
    check("motion or invalid-assets gate cancels autonomous meal") { held.artwork == .standing && m.action == nil }
    _=m.presentation(now:1000,motionAllowed:gate,mealsAllowed:!gate)
    check("resume never catches up missed meal attempts") { m.presentation(now:1001).artwork == .standing && m.presentation(now:1060).artwork == .standing && m.presentation(now:1061).node == "idle_meal" }
}
let paused=quiet(); _=paused.presentation(now:60); paused.cancelTransient(now:61)
_=paused.presentation(now:61,motionAllowed:false)
check("pause cancels meal throughout a long sleep") { paused.presentation(now:10000,motionAllowed:false).artwork == .standing }
check("wake starts a fresh quiet interval") { paused.presentation(now:10001).artwork == .standing && paused.presentation(now:10060.99).artwork == .standing }
let manual=quiet(); manual.feed(now:1); _=manual.presentation(now:5)
check("manual meal keeps four-second duration and delays autonomy") { manual.action == nil && manual.presentation(now:184.99).artwork == .standing && manual.presentation(now:185).node == "idle_meal" }
let replace=quiet(); _=replace.presentation(now:60); replace.feed(now:61)
check("explicit feeding replaces automatic meal once") { replace.presentation(now:61).node == "eat_onigiri" && replace.presentation(now:65).artwork == .standing }
var draws=0
let skip=PetBehavior(now:0,randomUnit:{draws += 1; return 0.5}); skip.setBase("idle",now:0)
check("most random attempts do nothing") { skip.presentation(now:60).artwork == .standing && draws == 2 }
_=skip.presentation(now:97.49)
check("rejected attempts wait the selected 30-45 second interval") { draws == 2 }
_=skip.presentation(now:97.5)
check("one retry draws one interval and one decision") { draws == 4 && skip.action == nil }
_=skip.presentation(now:100000)
check("delayed ticks never replay a backlog of attempts") { draws == 6 && skip.action == nil }
let metadata=quiet(); metadata.setBase("idle",now:59)
check("same-state metadata updates preserve the idle clock") { metadata.presentation(now:60).node == "idle_meal" }
let nearClick=quiet(); nearClick.click(now:59); _=nearClick.presentation(now:60)
check("late user interaction restarts the quiet interval") { nearClick.presentation(now:119.9).artwork == .standing && nearClick.presentation(now:120).node == "idle_meal" }

// --- Observation trace: records what happened, never decides what happens. ---
final class Trace {
    var entries = [(kind: String, detail: [String: String])]()
    func attach(_ model: PetBehavior) { model.onTrace = { [weak self] k, d in self?.entries.append((k,d)) } }
    func kinds() -> [String] { entries.map(\.kind) }
    func first(_ kind: String) -> [String: String]? { entries.first { $0.kind == kind }?.detail }
    func all(_ kind: String) -> [[String: String]] { entries.filter { $0.kind == kind }.map(\.detail) }
}

let traceBase = PetBehavior(now:0)
let baseTrace = Trace(); baseTrace.attach(traceBase)
traceBase.setBase("working",now:0)
check("base transitions are recorded with both sides") { baseTrace.first("base")?["from"] == "disconnected" && baseTrace.first("base")?["to"] == "working" }
traceBase.setBase("working",now:1)
check("unchanged state records no transition") { baseTrace.all("base").count == 1 }

let traceFeed = PetBehavior(now:0); traceFeed.setBase("working",now:0)
let feedTrace = Trace(); feedTrace.attach(traceFeed)
traceFeed.feed(now:1)
check("action start records the action and its duration") { feedTrace.first("action_start")?["action"] == "eat_onigiri" && feedTrace.first("action_start")?["duration"] == "4.000" }
_=traceFeed.presentation(now:5)
check("completed action records the completion reason") { feedTrace.first("action_end")?["reason"] == "completed" && feedTrace.first("action_end")?["action"] == "eat_onigiri" }
check("a finished meal reports its own 180 second block") { traceFeed.mealEta(now:5) == 180 }

let tracePreempt = PetBehavior(now:0); tracePreempt.setBase("working",now:0)
let preemptTrace = Trace(); preemptTrace.attach(tracePreempt)
tracePreempt.feed(now:0); tracePreempt.click(now:0.5)
check("preemption names the action that took over") { preemptTrace.first("action_end")?["reason"] == "preempted_by_react_notice" }
tracePreempt.beginDrag(now:1)
check("drag records its own takeover reason") { preemptTrace.all("action_end").last?["reason"] == "drag" }

let traceIdle = PetBehavior(now:0,randomUnit:{0}); traceIdle.setBase("idle",now:0)
let idleTrace = Trace(); idleTrace.attach(traceIdle)
_=traceIdle.presentation(now:60)
check("a hit attempt records the roll and the retry interval") {
    let attempt = idleTrace.first("meal_attempt")
    return attempt?["hit"] == "true" && attempt?["roll"] == "0.000" && attempt?["retry_in"] == "30.000"
}
check("an automatic meal is recorded as a started action") { idleTrace.first("action_start")?["action"] == "idle_meal" && idleTrace.first("action_start")?["base"] == "idle" }
_=traceIdle.presentation(now:68)
check("the automatic meal end is recorded once with its elapsed time") {
    let ends = idleTrace.all("action_end")
    return ends.count == 1 && ends[0]["action"] == "idle_meal" && ends[0]["elapsed"] == "8.000"
}

let traceMiss = PetBehavior(now:0,randomUnit:{0.5}); traceMiss.setBase("idle",now:0)
let missTrace = Trace(); missTrace.attach(traceMiss)
_=traceMiss.presentation(now:60)
check("a missed attempt is recorded without starting an action") {
    missTrace.first("meal_attempt")?["hit"] == "false" && missTrace.all("action_start").isEmpty
}
_=traceMiss.presentation(now:97.49)
check("a pending retry interval records nothing") { missTrace.all("meal_attempt").count == 1 }
_=traceMiss.presentation(now:97.5); _=traceMiss.presentation(now:100000)
check("recorded attempts match the real attempt count with no backlog") { missTrace.all("meal_attempt").count == 3 }

let traceGate = PetBehavior(now:0); traceGate.setBase("idle",now:0)
let gateTrace = Trace(); gateTrace.attach(traceGate)
_=traceGate.presentation(now:10,mealsAllowed:false)
check("a suppressing gate is recorded with the responsible input") {
    gateTrace.first("autonomy")?["enabled"] == "false" && gateTrace.first("autonomy")?["meals"] == "false"
}
check("suppression is readable without waiting for a pose") { traceGate.autonomySuppressed }
_=traceGate.presentation(now:11)
check("a released gate is recorded and restarts the quiet interval") {
    gateTrace.all("autonomy").last?["enabled"] == "true" && traceGate.mealEta(now:11) == 60 && !traceGate.autonomySuppressed
}

// The sink must be inert: identical inputs must produce an identical pose sequence.
func poses(traced: Bool) -> [String] {
    var draws = 0.0
    let model = PetBehavior(now:0,randomUnit:{ draws += 0.13; return draws.truncatingRemainder(dividingBy: 1) })
    if traced { let sink = Trace(); sink.attach(model) }
    model.setBase("idle",now:0)
    var out = [String]()
    var t = 0.0
    while t < 600 {
        if abs(t - 200) < 0.001 { model.click(now:t) }
        if abs(t - 300) < 0.001 { model.feed(now:t) }
        out.append(model.presentation(now:t).node)
        t += 0.5
    }
    return out
}
check("recording never changes the chosen poses") { poses(traced:false) == poses(traced:true) }
check("a nil sink stays safe across a full lifecycle") { poses(traced:false).contains("idle_meal") }

// --- Declarative action registry: pool, chain, two-level rest and held loops. ---
// A constant 0.2 draw lands in the second pool range, so the meal chains into the pause.
func chained() -> PetBehavior {
    let m = PetBehavior(now:0,randomUnit:{0.2}); m.setBase("idle",now:0); return m
}
check("the split pool keeps the approved 25 percent meal probability") {
    abs(PoolEntry.production.filter { $0.action == .idleMeal }.map(\.weight).reduce(0,+) - 0.25) < 0.000000001
}
let chain = chained()
check("the weighted pool still starts the approved eight-second meal") {
    chain.presentation(now:60).node == "idle_meal" && chain.presentation(now:67.99).frame == 39
}
check("a completed meal continues into the chewing pause without flashing to standing") {
    let p = chain.presentation(now:68)
    return p.node == "pause_chew" && p.artwork == .eating && p.frame == 4
}
check("the chewing pause plays its declared program") {
    [68.0,68.85,69.45,69.65].map { chain.presentation(now:$0).frame } == [4,27,31,0]
}
check("the chain ends on the approved open-eye standing pose") {
    let p = chain.presentation(now:70)
    return p.node == "idle_relaxed" && p.artwork == .standing && chain.action == nil
}
check("the full episode, not just the meal, earns the 180 second rest") {
    chain.mealEta(now:70) == 180 && chain.presentation(now:249.99).artwork == .standing &&
    chain.presentation(now:250).node == "idle_meal"
}
var chainDraws = 0
let counted = PetBehavior(now:0,randomUnit:{ chainDraws += 1; return 0.2 }); counted.setBase("idle",now:0)
for t in [60.0,68.0,70.0] { _=counted.presentation(now:t) }
check("a chained continuation costs no extra random draw") { chainDraws == 2 }

let cut = chained(); _=cut.presentation(now:60); cut.click(now:61)
check("an interrupted meal never plays its continuation") {
    cut.presentation(now:61.1).node == "react_notice" && cut.presentation(now:62).node == "idle_relaxed"
}
let left = chained(); _=left.presentation(now:60); _=left.presentation(now:68)
left.setBase("working",now:68.5)
check("leaving idle cancels the continuation as well as the meal") {
    left.presentation(now:68.6).node == "work_fallback_tier_0" && left.action == nil
}
let gated = chained(); _=gated.presentation(now:60); _=gated.presentation(now:68)
_=gated.presentation(now:68.5,motionAllowed:false)
check("a gate cancels the continuation and never resumes it") {
    gated.action == nil && gated.presentation(now:10000).artwork == .standing
}

// An injected registry: the arbitration loop must not know any action by name.
let heldSpecs = PetAction.production.merging([
    .pauseChew: ActionSpec(duration:nil,maxHold:20,priority:28,artwork:.eating,
                           cooldown:300,globalRest:20,frames:.loop(fps:10,count:40))
]) { _, replacement in replacement }
let heldPool = [PoolEntry(action:.pauseChew,weight:1),PoolEntry(action:.idleMeal,weight:1)]
let held = PetBehavior(now:0,randomUnit:{0},specs:heldSpecs,pool:heldPool)
held.setBase("idle",now:0)
check("a held action keeps playing with no fixed duration") {
    held.presentation(now:60).node == "pause_chew" && held.presentation(now:79.99).node == "pause_chew"
}
check("a held action stops at its declared maximum hold") {
    held.presentation(now:80).node == "idle_relaxed" && held.action == nil
}
check("a short global rest does not impose the long per-action cooldown") { held.mealEta(now:80) == 60 }
check("one resting action does not silence the rest of the pool") {
    held.presentation(now:140).node == "idle_meal"
}
let chewProgram = (0..<20).map { PetAction.production[.pauseChew]!.frames.index(at: Double($0) / 10) }
check("the chewing pause retimes shipped drawings and never the fully closed eye") {
    chewProgram == [4,4,5,5,6,6,7,7,27,27,27,27,27,27,31,31,0,0,0,0] &&
    chewProgram.allSatisfy { $0 >= 0 && $0 < 40 } && !chewProgram.contains(29)
}



let restPreview = PetBehavior(now:0)
restPreview.setBase("idle",now:0); restPreview.previewSlouch(now:1)
check("manual slouch selects reviewed clip") { restPreview.presentation(now:1).artwork == .slouch }
check("slouch uses expected blink frame") { restPreview.presentation(now:7.4).frame == 128 }
check("slouch reduced motion holds same pose") { let p=restPreview.presentation(now:7.5,motionAllowed:false); return p.artwork == .slouch && p.frame == 0 }
check("slouch ends at fourteen seconds") { restPreview.presentation(now:15).artwork == .standing }
restPreview.previewSlouch(now:16); restPreview.feed(now:17)
check("feeding preempts slouch") { restPreview.presentation(now:17).artwork == .eating }
restPreview.previewSlouch(now:17.1)
check("slouch cannot preempt feeding") { restPreview.presentation(now:17.2).artwork == .eating }
let failedRest=PetBehavior(now:0); failedRest.setBase("failed",now:0);failedRest.previewSlouch(now:1)
check("slouch respects failure priority") { failedRest.presentation(now:2).node == "failed" }
let draggedRest=PetBehavior(now:0);draggedRest.previewSlouch(now:1);draggedRest.beginDrag(now:2)
check("drag interrupts slouch") { draggedRest.presentation(now:2).node == "drag_float" }
check("slouch does not change approved autonomous weights") { PoolEntry.production.prefix(4).map(\.action) == [.idleMeal,.idleMeal,.idleMeal,.tableSlouch] && PoolEntry.production.count == 5 && PoolEntry.production[4].action == .sweep && PoolEntry.production[3].weight == 0.05 && abs(PoolEntry.production.filter{$0.action == .idleMeal}.reduce(0){$0+$1.weight}-0.25)<0.0000001 }
print("Slouch integration checks passed; total \(checks.count)")

func autoRest() -> PetBehavior {
    let model=PetBehavior(now:0,randomUnit:{0.27}); model.setBase("idle",now:0); return model
}
let quietRest=autoRest()
check("slouch requires three minutes of uninterrupted quiet") { quietRest.presentation(now:179).artwork == .standing }
check("slouch enters on eligible low probability draw") { quietRest.presentation(now:214).artwork == .slouch }
check("automatic slouch plays two loops then returns") { quietRest.presentation(now:227.4).frame == 128 && quietRest.presentation(now:228).artwork == .standing }
check("slouch cooldown blocks an otherwise eligible draw") { quietRest.presentation(now:1127).artwork == .standing }
check("slouch becomes eligible after full cooldown and next tick") { quietRest.presentation(now:1162).artwork == .slouch }
for state in ["working","needs_input","failed","round_ended","unknown","disconnected"] {
    let m=autoRest(); _=m.presentation(now:180); m.setBase(state,now:181)
    check("automatic slouch is preempted by " + state) { m.action == nil && m.presentation(now:182).artwork == .standing }
}
for gate in ["motion", "assets", "slouch"] {
    let m=autoRest(); _=m.presentation(now:180)
    let p=m.presentation(now:181,motionAllowed:gate != "motion",mealsAllowed:gate != "assets",slouchAllowed:gate != "slouch")
    check("automatic slouch cancels on " + gate) { p.artwork == .standing && m.action == nil }
    check("reenabling " + gate + " never catches up") { m.presentation(now:10000).artwork == .standing }
}
let missing=autoRest()
check("missing optional package cannot select slouch") { missing.presentation(now:180,slouchAllowed:false).artwork == .standing }
let fed=autoRest(); _=fed.presentation(now:180); fed.feed(now:181)
check("feeding preempts automatic slouch") { fed.presentation(now:181).artwork == .eating }
let dragRest=autoRest(); _=dragRest.presentation(now:180); dragRest.beginDrag(now:181)
check("drag preempts automatic slouch") { dragRest.presentation(now:181).node == "drag_float" }
let pausedRest=autoRest(); _=pausedRest.presentation(now:180); pausedRest.cancelTransient(now:181)
check("pause discards automatic slouch") { pausedRest.presentation(now:10000,motionAllowed:false).artwork == .standing && pausedRest.action == nil }
let interacted=autoRest(); interacted.click(now:170); _=interacted.presentation(now:171)
check("interaction resets slouch quiet period") { interacted.presentation(now:340).artwork == .standing }
check("meals and slouch keep thirty percent of the draw; the sweep adds six when its drawings exist") { abs(PoolEntry.production.prefix(4).reduce(0){$0+$1.weight}-0.30)<0.0000001 && abs(PoolEntry.production[4].weight-0.06)<0.0000001 }
let sleepy=PetBehavior(now:0); sleepy.setBase("idle",now:0); sleepy.previewSleep(now:1)
check("sleep preview holds selected still") { sleepy.presentation(now:20).artwork == .sleeping && sleepy.presentation(now:20).frame == 0 }
check("reduced sleep preview holds the same drawing") { sleepy.presentation(now:21,motionAllowed:false).artwork == .sleeping }
check("sleep preview expires at sixty seconds") { sleepy.presentation(now:61).artwork == .standing }
for trigger in ["feed","drag","failed","pause","click"] {
    let m=PetBehavior(now:0);m.setBase("idle",now:0);m.previewSleep(now:1)
    switch trigger {
    case "feed":m.feed(now:2)
    case "drag":m.beginDrag(now:2)
    case "failed":m.setBase("failed",now:2)
    case "pause":m.cancelTransient(now:2)
    default:m.click(now:2)
    }
    check("sleep preview yields to " + trigger) { m.action != .sleepPreview && m.presentation(now:2).artwork != .sleeping }
}
let mealFirst=PetBehavior(now:0);mealFirst.feed(now:1);mealFirst.previewSleep(now:2)
check("sleep preview cannot interrupt feeding") { mealFirst.action == .feed }
check("static sleep preview never enters autonomous pool") { !PoolEntry.production.contains{$0.action == .sleepPreview} }
let shortChain=PetBehavior(now:0);shortChain.setBase("idle",now:0);shortChain.previewSleepChain(now:1)
check("sleep preview phases match compressed timeline") {
    [(1.0,1),(2.0,2),(3.0,3),(4.0,0),(5.0,3),(5.6,0),(10.0,3),(11.0,1)].allSatisfy { shortChain.presentation(now:$0.0).frame == $0.1 }
}
check("sleep preview returns after twelve seconds") { shortChain.presentation(now:13).artwork == .standing }
for trigger in ["feed","drag","failed","pause","click"] {
    let m=PetBehavior(now:0);m.setBase("idle",now:0);m.previewSleepChain(now:1)
    switch trigger {
    case "feed":m.feed(now:2)
    case "drag":m.beginDrag(now:2)
    case "failed":m.setBase("failed",now:2)
    case "pause":m.cancelTransient(now:2)
    default:m.click(now:2)
    }
    check("short sleep chain yields immediately to " + trigger) { m.action != .sleepChainPreview && m.presentation(now:2).artwork != .sleeping }
}
let reduceChain=PetBehavior(now:0);reduceChain.previewSleepChain(now:1)
check("reduced chain uses approved sleep still") { let p=reduceChain.presentation(now:2,motionAllowed:false);return p.artwork == .sleeping && p.frame == 0 }
check("sleep chain is never an autonomous outcome") { !PoolEntry.production.contains{$0.action == .sleepChainPreview} }
// Reaction words follow the scene on screen, and a light poke never cuts away from a meal.
let all:Set<Int>=[1,2,3,4,5]
func eatingAt(_ count:Int) -> PetBehavior {
    let m=PetBehavior(now:0); m.setWorkStatus("working",activeTaskCount:count,now:0)
    _ = m.presentation(now:0,availableWorkTiers:all); return m
}
let noodle=eatingAt(4); noodle.click(now:1)
check("a single click while eating ramen keeps the ramen on screen") {
    let p=noodle.presentation(now:1.25,availableWorkTiers:all)
    return p.node == "react_notice" && p.artwork == .workEatingTier4 && p.wantsAnimation && p.frame == 2
}
check("a single click while eating ramen answers about the ramen") { noodle.presentation(now:1.2,availableWorkTiers:all).caption == "吸溜…嗯？" }
check("the meal resumes by itself after the light reaction") {
    let p=noodle.presentation(now:1.7,availableWorkTiers:all); return p.node == "work_eating_task_4" && p.caption.isEmpty
}
let noodlePoke=eatingAt(4); noodlePoke.click(now:1); noodlePoke.click(now:1.1)
check("a double click while eating ramen warns about the bowl and stays seated") {
    let p=noodlePoke.presentation(now:1.2,availableWorkTiers:all)
    return p.node == "react_poke" && p.artwork == .workEatingTier4 && p.caption == "面汤要洒了！"
}
let chewPoke=eatingAt(2); chewPoke.click(now:1)
check("the animated task_2 loop keeps its sixteen frames under a click") {
    let p=chewPoke.presentation(now:2.75,availableWorkTiers:all)
    return p.node == "work_eating_task_2" || (p.artwork == .workEatingTier2 && p.frame < 16)
}
check("task_2 answers with its own line") {
    let m=eatingAt(2); m.click(now:1); return m.presentation(now:1.1,availableWorkTiers:all).caption == "嗯？等我咽下去"
}
let riceAngry=eatingAt(3); for t in [1.0,1.1,1.2,1.3] { riceAngry.click(now:t) }
check("four clicks while eating keep her bowl on screen and say the eating complaint, without the onigiri frown") {
    let p=riceAngry.presentation(now:1.4,availableWorkTiers:all)
    return p.node == "react_annoyed" && !p.usesAnnoyedArt && p.artwork == .workEatingTier3 && p.caption == "先让我吃完！" && p.balloon == .shout
}
check("four clicks over the tea keep the cup in her hands") {
    let m=PetBehavior(now:0); m.setBase("idle",now:0); m.setWorkStatus("working",activeTaskCount:2,now:10); m.setBase("round_ended",now:100)
    _ = m.presentation(now:100.5,teaAllowed:true); for t in [101.0,101.1,101.2,101.3] { m.click(now:t) }
    let p=m.presentation(now:101.4,teaAllowed:true); return p.node == "react_annoyed" && !p.usesAnnoyedArt && p.artwork == .teaBreak
}
// The onigiri frown now ends an idle meal now and then, as part of her idle activities.
check("a third of the plain meals end in the frown; the chewing pause, the slouch and the sweep keep their draws") {
    let pool = PoolEntry.production
    return pool.count == 5 && pool[0].then == nil && abs(pool[0].weight - 0.10) < 0.000001
        && pool[1].action == .idleMeal && pool[1].then == .mealFrown && abs(pool[1].weight - 0.05) < 0.000001
        && pool[2].then == .pauseChew && pool[3].action == .tableSlouch && pool[4].action == .sweep
}
check("an idle meal can end in the onigiri frown with her own words, then she stands again") {
    let m=PetBehavior(now:0, randomUnit:{ 0.12 }); m.setBase("idle",now:0); _ = m.presentation(now:0.1)
    var t = 0.1; var meal: PetPresentation? = nil
    while t < 400, meal == nil { t += 1; let p = m.presentation(now:t); if p.node == "idle_meal" { meal = p } }
    guard meal != nil else { return false }
    let frown = m.presentation(now:t + 8.1), after = m.presentation(now:t + 10.6)
    return frown.node == "idle_meal_frown" && frown.usesAnnoyedArt && frown.artwork == .eating && PetLines.mealFrown.contains(frown.caption)
        && m.presentation(now:t + 8.1, motionAllowed:false).usesAnnoyedArt == false && after.node == "idle_relaxed"
}
let idleAngry=PetBehavior(now:0); idleAngry.setBase("idle",now:0); for t in [1.0,1.1,1.2,1.3] { idleAngry.click(now:t) }
check("four clicks while standing never claim she was eating") {
    let p=idleAngry.presentation(now:1.4); return p.node == "react_annoyed" && p.caption == "啧，再闹就退治你"
}
let waiting=PetBehavior(now:0); waiting.setBase("needs_input",now:0); waiting.click(now:1)
check("a click while a session waits for input points at the confirmation") {
    let p=waiting.presentation(now:1.1); return p.artwork == .standing && p.caption == "那边等你确认哦"
}
let rotate=PetBehavior(now:0); rotate.setBase("idle",now:0); rotate.click(now:1)
let firstLine=rotate.presentation(now:1.1).caption; rotate.click(now:5)
check("idle lines rotate in order without a random draw") { firstLine == "嗯？来参拜的？" && rotate.presentation(now:5.1).caption == "赛钱箱在那边哦" }
let unloaded=PetBehavior(now:0); unloaded.setWorkStatus("working",activeTaskCount:4,now:0)
_ = unloaded.presentation(now:0,availableWorkTiers:[2]); unloaded.click(now:1)
check("a missing tier package falls back to the standing work line") {
    let p=unloaded.presentation(now:1.1,availableWorkTiers:[2]); return p.artwork == .standing && p.caption == "异变处理中，别吵"
}
let reducedPoke=eatingAt(5); reducedPoke.click(now:1)
check("reduced motion keeps the meal still and the words visible") {
    let p=reducedPoke.presentation(now:1.3,motionAllowed:false,availableWorkTiers:all)
    return p.artwork == .workEatingTier5 && p.frame == 0 && p.caption == "这顿算异变报酬"
}
let recount=eatingAt(1); recount.click(now:1); recount.setWorkStatus("working",activeTaskCount:3,now:1.1)
check("a count change during a held reaction never shows the stale tier") {
    recount.presentation(now:1.2,availableWorkTiers:all).artwork != .workEatingTier1
}
check("the newest count is shown once that reaction ends") { recount.presentation(now:1.8,availableWorkTiers:all).artwork == .workEatingTier3 }
let mealClick=PetBehavior(now:0); mealClick.setBase("idle",now:0); mealClick.feed(now:1); mealClick.click(now:2)
check("interrupting a fed onigiri is acknowledged as an unfinished meal") { mealClick.presentation(now:2.1).caption == "嗯？供品还没吃完" }
// Idle is plain standing when the host turns self-started idle activity off.
let plainIdle=PetBehavior(now:0,randomUnit:{0}); plainIdle.idleAutonomy=false; plainIdle.setBase("idle",now:0)
check("idle with self-started activity off only ever stands") {
    [61.0,120,400,1000,5000].allSatisfy { let p=plainIdle.presentation(now:$0); return p.node == "idle_relaxed" && p.artwork == .standing } && plainIdle.action == nil
}
check("the same clock and roll do start a meal when idle activity is on") {
    let m=PetBehavior(now:0,randomUnit:{0}); m.setBase("idle",now:0); return m.presentation(now:61).artwork == .eating
}
plainIdle.feed(now:5001)
check("manual feeding still works while idle activity is off") { let p=plainIdle.presentation(now:5001.5); return p.node == "eat_onigiri" && p.caption == "供品我收下了" }
check("every reaction line fits the nine-character bubble") {
    PetLines.all.count > 90 && PetLines.all.allSatisfy { $0.count <= 9 && !$0.isEmpty }
}
// Third click, scene rotation, carried/landing/feeding lines.
let ladder=PetBehavior(now:0); ladder.setBase("idle",now:0)
ladder.click(now:1); ladder.click(now:1.1); ladder.click(now:1.2)
check("a third quick click earns the half-lidded stare") {
    let p=ladder.presentation(now:1.3); return p.node == "react_stare" && p.artwork == .standing && p.frame == 96 && p.caption == "……你很闲吗"
}
check("the stare opens its eyes again before it ends") { ladder.presentation(now:2.25).frame == 0 && ladder.presentation(now:2.31).node == "idle_relaxed" }
let ladder4=PetBehavior(now:0); ladder4.setBase("idle",now:0)
for t in [1.0,1.1,1.2,1.3] { ladder4.click(now:t) }
check("a fourth click still escalates past the stare") { ladder4.presentation(now:1.35).node == "react_annoyed" }
let stareMeal=eatingAt(4); for t in [1.0,1.1,1.2] { stareMeal.click(now:t) }
check("staring over a bowl keeps the bowl on screen") {
    let p=stareMeal.presentation(now:1.3,availableWorkTiers:all); return p.node == "react_stare" && p.artwork == .workEatingTier4 && p.caption == "……让我好好吃"
}
let stillStare=PetBehavior(now:0); stillStare.setBase("idle",now:0); for t in [1.0,1.1,1.2] { stillStare.click(now:t) }
check("reduced motion keeps the stare as words only") { let p=stillStare.presentation(now:1.3,motionAllowed:false); return p.frame == 0 && p.caption == "……你很闲吗" }
let perScene=PetBehavior(now:0); perScene.setBase("idle",now:0)
perScene.click(now:1); perScene.setBase("needs_input",now:3); perScene.click(now:5)
check("each scene starts from its own first line") { perScene.presentation(now:5.1).caption == "那边等你确认哦" }
perScene.setBase("idle",now:7); perScene.click(now:9)
check("and resumes where that scene left off") { perScene.presentation(now:9.1).caption == "赛钱箱在那边哦" }
let carried=PetBehavior(now:0); carried.setBase("idle",now:0)
carried.beginDrag(now:1); let firstCarry=carried.presentation(now:1.1).caption; carried.endDrag(now:2)
let firstLanding=carried.presentation(now:2.1).caption
carried.beginDrag(now:5); let secondCarry=carried.presentation(now:5.1).caption; carried.endDrag(now:6)
check("being carried and set down rotate their own lines") {
    firstCarry == "喂，要带我去哪" && secondCarry == "我自己会飞啦" && firstLanding == "站好了" && carried.presentation(now:6.1).caption == "就这儿吧"
}
let fedTwice=PetBehavior(now:0); fedTwice.setBase("idle",now:0); fedTwice.feed(now:1)
let firstFed=fedTwice.presentation(now:1.5).caption; _=fedTwice.presentation(now:6); fedTwice.feed(now:400)
check("a second offering gets a different thank-you") { firstFed == "供品我收下了" && fedTwice.presentation(now:400.5).caption == "谢了，正好饿了" }
let seasonal=PetBehavior(now:0); seasonal.clock={ PetClock(hour:15,month:11,day:11) }; seasonal.setBase("idle",now:0)
var heard=[String]()
for i in 0..<8 { seasonal.click(now:Double(10+i*5)); heard.append(seasonal.presentation(now:Double(10+i*5)+0.1).caption) }
check("standing idle she notices the hour and the season") { heard[6] == "下午茶时间到" && heard[7] == "落叶又得扫了" }
check("new year outranks the season") { PetLines.seasonLine(PetClock(hour:9,month:1,day:2)) == "新年参拜这边请" && PetLines.greeting(PetClock(hour:9,month:1,day:2)) == "新年好！来参拜" }

// Remarks on real work events.
func talker(_ trace: Trace? = nil) -> PetBehavior {
    let m=PetBehavior(now:0); m.remarksEnabled=true
    trace?.attach(m)
    return m
}
let silent=PetBehavior(now:0); silent.setBase("idle",now:0); silent.setBase("working",now:10)
check("remarks stay off unless the host enables them") { silent.presentation(now:10.1).caption.isEmpty }
let talk=talker(); talk.setBase("idle",now:0); talk.setWorkStatus("working",activeTaskCount:2,now:10)
check("starting work gets one line over the meal she sits down to") {
    let p=talk.presentation(now:10.5,availableWorkTiers:all); return p.node == "work_eating_task_2" && p.artwork == .workEatingTier2 && p.caption == "又有异变？麻烦"
}
check("the line clears and the loop was never restarted") {
    let p=talk.presentation(now:13,availableWorkTiers:all); return p.caption.isEmpty && p.frame == 30 % 16
}
talk.setWorkStatus("working",activeTaskCount:3,now:20)
check("a routine remark keeps its two-minute gap") { talk.presentation(now:20.5,availableWorkTiers:all).caption.isEmpty }
talk.setWorkStatus("working",activeTaskCount:4,now:140)
check("more work after the gap is remarked on") { talk.presentation(now:140.5,availableWorkTiers:all).caption == "还加？饭要加量" }
talk.setWorkStatus("working",activeTaskCount:5,now:300)
check("the capped tier has its own line") { talk.presentation(now:300.5,availableWorkTiers:all).caption == "看来得认真点了" }
talk.setWorkStatus("working",activeTaskCount:2,now:500)
check("less work is a relief") { talk.presentation(now:500.5,availableWorkTiers:all).caption == "活少了，省点心" }
talk.setWorkStatus("round_ended",activeTaskCount:0,now:520)
check("a finished round is announced without claiming success") {
    let p=talk.presentation(now:520.2); return p.node == "idle_relaxed" && p.caption == "这一轮收工了" && p.frame == 97
}
check("reduced motion keeps the remark as words only") { let p=talk.presentation(now:520.2,motionAllowed:false); return p.frame == 0 && p.caption == "这一轮收工了" }
check("the breath out ends on open eyes") { talk.presentation(now:521.2).frame == 0 && talk.presentation(now:523).caption.isEmpty }
let quick=talker(); quick.setBase("idle",now:0); quick.setBase("working",now:10); quick.setBase("round_ended",now:20)
check("a round too short to notice passes in silence") { quick.presentation(now:20.2).caption.isEmpty }
let ask=talker(); ask.setBase("working",now:0); ask.setBase("needs_input",now:5)
check("a request for the user always speaks and blinks twice") {
    let p=ask.presentation(now:5.06); return p.node == "needs_input" && p.caption == "喂，等你确认呢" && p.frame == 97 && p.wantsAnimation
}
check("the waiting pose is still again once she has spoken") { let p=ask.presentation(now:9); return p.frame == 0 && !p.wantsAnimation && p.caption.isEmpty }
ask.setBase("working",now:20); ask.setBase("needs_input",now:30)
check("a second request rotates the line") { ask.presentation(now:30.1).caption == "这个得你来定" }
ask.click(now:30.5)
check("a click answers instead of the remark") { ask.presentation(now:30.6).caption == "那边等你确认哦" }
check("and the remark does not come back afterwards") { ask.presentation(now:31.2).caption.isEmpty }
let broke=talker(); broke.setBase("working",now:0); broke.setBase("failed",now:5)
check("a failure is admitted with a wince") { let p=broke.presentation(now:5.1); return p.node == "failed" && p.caption == "啧，出岔子了" && p.frame == 97 }
let halted=talker(); halted.setBase("working",now:0); halted.setBase("interrupted",now:5)
check("an interruption is noticed") { halted.presentation(now:5.1).caption == "欸？这就停了？" }
let launch=talker(); launch.clock={ PetClock(hour:23,month:11,day:11) }; launch.setBase("working",now:0); launch.greet(now:0.1)
check("launching into running work greets instead of announcing it") { launch.presentation(now:0.2).caption == "这么晚还不睡？" }
let plainGreeting=talker(); plainGreeting.greet(now:0)
check("without a clock the greeting is season-free") { plainGreeting.presentation(now:0.1).caption == "哟，来了啊" }
let long=talker(); long.setBase("idle",now:0); long.setBase("working",now:10)
check("no tea reminder before fifty minutes") { long.presentation(now:3009).caption.isEmpty }
check("fifty minutes of work earns a tea reminder") { long.presentation(now:3010.5).caption == "歇会儿喝口茶吧" && long.presentation(now:3013).caption == "歇会儿喝口茶吧" }
long.setBase("round_ended",now:3100); long.setBase("working",now:3200)
check("a short break does not restart the sitting") { _=long.presentation(now:3300); return long.presentation(now:6011).caption == "坐太久会腰疼哦" }
let rested=talker(); rested.setBase("working",now:0); rested.setBase("idle",now:2000); rested.setBase("working",now:2400)
check("a real break does") { rested.presentation(now:3100).caption.isEmpty && rested.presentation(now:5400.5).caption == "歇会儿喝口茶吧" }
let remarkTrace=Trace(); let logged=talker(remarkTrace); logged.setBase("working",now:0); logged.setBase("needs_input",now:5)
check("every remark is written to the behaviour log") {
    let r=remarkTrace.all("remark"); return r.count == 1 && r[0]["event"] == "needsInput" && r[0]["line"] == "喂，等你确认呢"
}
let undisturbed=PetBehavior(now:0,randomUnit:{0.9}); undisturbed.remarksEnabled=true; undisturbed.setBase("idle",now:0)
let etaBefore=undisturbed.mealEta(now:1); undisturbed.greet(now:1)
check("a remark never resets the quiet clock") { undisturbed.mealEta(now:1) == etaBefore }

// Manga balloons: the shape follows how the line is said; breaks only follow punctuation.
check("ordinary lines get the oval speech balloon") { ladder4.presentation(now:100).balloon == .speech && BalloonStyle.pick(text:"赛钱箱在那边哦",node:"react_notice") == .speech }
check("shouting gets the burst") { BalloonStyle.pick(text:"先让我吃完！",node:"react_annoyed") == .shout && BalloonStyle.pick(text:"面汤要洒了！",node:"react_poke") == .shout }
check("the stare and trailing-off lines get the thought cloud") {
    BalloonStyle.pick(text:"盯——",node:"react_stare") == .thought && BalloonStyle.pick(text:"就一个饭团…唉",node:"react_notice") == .thought
}
check("being carried and failures get the hard-edged panel") {
    BalloonStyle.pick(text:"喂，要带我去哪",node:"drag_float") == .flat && BalloonStyle.pick(text:"啧，出岔子了",node:"failed") == .flat
}
check("a presentation carries the balloon for its own words") { let m=PetBehavior(now:0); m.setBase("idle",now:0); for t in [1.0,1.1,1.2] { m.click(now:t) }; return m.presentation(now:1.3).balloon == .thought }
check("long lines break after punctuation and drop the comma") {
    BalloonStyle.wrap("异变处理中，别吵") == ["异变处理中","别吵"] && BalloonStyle.wrap("谢了，正好饿了") == ["谢了","正好饿了"] && BalloonStyle.wrap("别戳，饭团就一个") == ["别戳","饭团就一个"] && BalloonStyle.wrap("啧，再闹就退治你") == ["啧，再闹就退治你"]
}
check("a word is never split and a leading pause stays attached") {
    BalloonStyle.wrap("有饭吃就是好日子") == ["有饭吃就是好日子"] && BalloonStyle.wrap("……让我好好吃") == ["……让我好好吃"] && BalloonStyle.wrap("嗯？供品还没吃完") == ["嗯？供品还没吃完"] && BalloonStyle.wrap("盯——") == ["盯——"]
}
check("every line wraps to at most two lines of at most eight characters") {
    PetLines.all.allSatisfy { let w=BalloonStyle.wrap($0); return w.count <= 2 && w.allSatisfy { !$0.isEmpty && $0.count <= 8 } }
}

// Tea break: after a round of work she stays at the table with a cup of tea.
func afterRound(_ tea: Bool = true) -> PetBehavior { let m=PetBehavior(now:0); m.remarksEnabled=true; m.setBase("idle",now:0); m.setWorkStatus("working",activeTaskCount:3,now:10); m.setBase("round_ended",now:100); return m }
let tea=afterRound()
check("a finished round sits down to tea when the drawing is available") {
    let p=tea.presentation(now:100.5,availableWorkTiers:all,teaAllowed:true); return p.node == "tea_break" && p.artwork == .teaBreak && p.frame == 5 && p.caption == "这一轮收工了" && p.wantsAnimation
}
check("the tea loop runs its 48 frames and wraps") { tea.presentation(now:104.7,availableWorkTiers:all,teaAllowed:true).frame == 47 && tea.presentation(now:104.85,availableWorkTiers:all,teaAllowed:true).frame == 0 }
check("reduced motion holds the tea rest pose") { let p=tea.presentation(now:103,motionAllowed:false,availableWorkTiers:all,teaAllowed:true); return p.artwork == .teaBreak && p.frame == 0 && !p.wantsAnimation }
check("without the drawing a finished round stands as before") { let p=afterRound().presentation(now:100.5,availableWorkTiers:all); return p.node == "idle_relaxed" && p.artwork == .standing && p.frame == 97 }
tea.click(now:110)
check("a click during tea is answered over the cup") {
    let p=tea.presentation(now:110.2,availableWorkTiers:all,teaAllowed:true); return p.node == "react_notice" && p.artwork == .teaBreak && p.caption == "嗯？喝茶呢" && p.frame == 102 % 48
}
tea.click(now:110.3)
check("a poke during tea keeps the cup too") { let p=tea.presentation(now:110.4,availableWorkTiers:all,teaAllowed:true); return p.node == "react_poke" && p.artwork == .teaBreak && p.caption == "茶要洒了啦" }
check("tea resumes after the reaction") { tea.presentation(now:112,availableWorkTiers:all,teaAllowed:true).node == "tea_break" }
tea.setBase("idle",now:130)
check("tea ends when the round-ended window closes") { let p=tea.presentation(now:130.5,availableWorkTiers:all,teaAllowed:true); return p.node == "idle_relaxed" && p.artwork == .standing }
let nextRound=afterRound(); nextRound.setWorkStatus("working",activeTaskCount:2,now:110)
check("new work during tea goes straight back to the meal") { nextRound.presentation(now:110.5,availableWorkTiers:all,teaAllowed:true).node == "work_eating_task_2" }
nextRound.setBase("needs_input",now:120); nextRound.setBase("round_ended",now:125)
check("a round that did not end from work does not pour tea") { nextRound.presentation(now:125.5,availableWorkTiers:all,teaAllowed:true).node == "idle_relaxed" }
let coldStart=PetBehavior(now:0); coldStart.setBase("round_ended",now:1)
check("launching into a finished round stands") { coldStart.presentation(now:1.5,teaAllowed:true).node == "idle_relaxed" }
let teaFed=afterRound(); teaFed.feed(now:101)
check("an offering during tea still plays and tea returns") { teaFed.presentation(now:102,teaAllowed:true).node == "eat_onigiri" && teaFed.presentation(now:105.5,teaAllowed:true).node == "tea_break" }

// Standing yawn: a sleepy answer to a click, or the greeting at sleepy hours.
func standingIdle(hour: Int? = nil) -> PetBehavior {
    let m=PetBehavior(now:0); m.remarksEnabled=true; if let hour { m.clock={ PetClock(hour:hour,month:11,day:11) } }
    m.setBase("idle",now:0); _=m.presentation(now:0.1,yawnAllowed:true); return m
}
let dozer=standingIdle(); dozer.click(now:1300)
check("a click after a long undisturbed stand finds her yawning") {
    let p=dozer.presentation(now:1300.2,yawnAllowed:true); return p.node == "react_yawn" && p.artwork == .yawn && p.frame == 1 && p.caption == "哈啊…嗯？" && p.balloon == .thought
}
check("the yawn holds the covered-mouth pose, then lowers the hand and stands") {
    dozer.presentation(now:1300.35,yawnAllowed:true).frame == 2 && dozer.presentation(now:1301,yawnAllowed:true).frame == 3 &&
    dozer.presentation(now:1301.75,yawnAllowed:true).frame == 2 && dozer.presentation(now:1301.85,yawnAllowed:true).frame == 1 &&
    dozer.presentation(now:1302.1,yawnAllowed:true).frame == 0 && dozer.presentation(now:1302.4,yawnAllowed:true).node == "idle_relaxed"
}
dozer.click(now:1310)
check("once awake the next click is an ordinary answer") { let p=dozer.presentation(now:1310.1,yawnAllowed:true); return p.node == "react_notice" && p.caption == "嗯？来参拜的？" }
let alert=standingIdle(); alert.click(now:600)
check("a shorter stand does not yawn") { alert.presentation(now:600.1,yawnAllowed:true).node == "react_notice" }
let noArt=PetBehavior(now:0); noArt.setBase("idle",now:0); _=noArt.presentation(now:0.1); noArt.click(now:1300)
check("without the yawn drawing she answers as before") { noArt.presentation(now:1300.1).node == "react_notice" }
let stillYawn=standingIdle(); stillYawn.click(now:1300)
check("reduced motion keeps the yawn as words on the standing still") { let p=stillYawn.presentation(now:1300.5,motionAllowed:false,yawnAllowed:true); return p.artwork == .standing && p.frame == 0 && p.caption == "哈啊…嗯？" }
let cutShort=standingIdle(); cutShort.click(now:1300); cutShort.click(now:1300.3)
check("a second click cuts the yawn short with a poke") { cutShort.presentation(now:1300.4,yawnAllowed:true).node == "react_poke" }
let lateOwl=standingIdle(hour:1); var lateHeard=[(String,String)]()
for i in 0..<8 { let t=Double(10+i*5); lateOwl.click(now:t); let p=lateOwl.presentation(now:t+0.2,yawnAllowed:true); lateHeard.append((p.node,p.caption)); _=lateOwl.presentation(now:t+3,yawnAllowed:true) }
check("late at night the late-hour line comes with a yawn, the others do not") {
    lateHeard[6].0 == "react_yawn" && lateHeard[6].1 == "这么晚，妖怪出没" && lateHeard.enumerated().allSatisfy { $0.offset == 6 || $0.element.0 == "react_notice" } && lateHeard[7].1 == "落叶又得扫了"
}
let dayOwl=standingIdle(hour:15); var dayNodes=[String]()
for i in 0..<8 { let t=Double(10+i*5); dayOwl.click(now:t); dayNodes.append(dayOwl.presentation(now:t+0.2,yawnAllowed:true).node) }
check("in the afternoon the hour line is just a line") { dayNodes.allSatisfy { $0 == "react_notice" } }
let nightLaunch=standingIdle(hour:2); nightLaunch.greet(now:1,yawn:true)
check("a launch at night yawns the greeting") { let p=nightLaunch.presentation(now:1.6,yawnAllowed:true); return p.node == "react_yawn" && p.frame == 3 && p.caption == "这么晚还不睡？" }
let dayLaunch=standingIdle(hour:14); dayLaunch.greet(now:1,yawn:true)
check("a launch in the afternoon greets without a yawn") { let p=dayLaunch.presentation(now:1.2,yawnAllowed:true); return p.node == "idle_relaxed" && p.caption == "下午好，喝茶吗" }
let workLaunch=PetBehavior(now:0); workLaunch.remarksEnabled=true; workLaunch.clock={ PetClock(hour:2,month:11,day:11) }; workLaunch.setWorkStatus("working",activeTaskCount:2,now:0); workLaunch.greet(now:0.1,yawn:true)
check("a launch into work at night keeps the meal and only greets") { let p=workLaunch.presentation(now:0.3,availableWorkTiers:all,yawnAllowed:true); return p.node == "work_eating_task_2" && p.caption == "这么晚还不睡？" }
let teaNoYawn=afterRound(); _=teaNoYawn.presentation(now:100.1,availableWorkTiers:all,teaAllowed:true,yawnAllowed:true); teaNoYawn.click(now:1500)
check("she does not yawn over her tea") { teaNoYawn.presentation(now:1500.1,availableWorkTiers:all,teaAllowed:true,yawnAllowed:true).node == "react_notice" }

// Display bridge: smoke covers a change of pose family; it is timing only.
func shown(_ node: String, _ artwork: PetArtwork) -> PetPresentation { PetPresentation(node:node,frame:0,caption:"",wantsAnimation:true,artwork:artwork) }
check("standing to a work meal is bridged, in both directions") {
    DisplayBridge.covers(from:shown("idle_relaxed",.standing),to:shown("work_eating_task_2",.workEatingTier2)) &&
    DisplayBridge.covers(from:shown("tea_break",.teaBreak),to:shown("idle_relaxed",.standing))
}
check("an offering is bridged on the way down and back up") {
    DisplayBridge.covers(from:shown("idle_relaxed",.standing),to:shown("eat_onigiri",.eating)) && DisplayBridge.covers(from:shown("eat_onigiri",.eating),to:shown("idle_relaxed",.standing))
}
check("poses of one family switch directly as before") {
    !DisplayBridge.covers(from:shown("work_eating_task_2",.workEatingTier2),to:shown("work_eating_task_4",.workEatingTier4)) &&
    !DisplayBridge.covers(from:shown("work_eating_task_3",.workEatingTier3),to:shown("tea_break",.teaBreak)) &&
    !DisplayBridge.covers(from:shown("idle_relaxed",.standing),to:shown("react_yawn",.yawn))
}
check("clicks, drags and failure are never put behind smoke") {
    !DisplayBridge.covers(from:shown("work_eating_task_2",.workEatingTier2),to:shown("react_annoyed",.eating)) &&
    !DisplayBridge.covers(from:shown("react_notice",.standing),to:shown("eat_onigiri",.eating)) &&
    !DisplayBridge.covers(from:shown("work_eating_task_2",.workEatingTier2),to:shown("drag_float",.standing)) &&
    !DisplayBridge.covers(from:shown("drag_land",.standing),to:shown("work_eating_task_2",.workEatingTier2)) &&
    !DisplayBridge.covers(from:shown("work_eating_task_2",.workEatingTier2),to:shown("failed",.standing))
}
check("the swap happens under the full cloud and the bridge lasts 0.4 s") {
    let s={ (t:Double) in DisplayBridge.step(at:t) }
    return s(0)! == (true,0) && s(0.08)! == (true,1) && s(0.16)! == (false,1) && s(0.24)! == (false,2) && s(0.32)! == (false,3) && s(0.4) == nil && s(-0.1) == nil && abs(DisplayBridge.duration-0.4)<0.000_001
}
// Waiting for the user's answer: chin in her hands at the low table instead of the idle stance.
let hold=PetBehavior(now:0); hold.setBase("working",now:0); hold.setBase("needs_input",now:5)
check("waiting for input rests her chin at the table") {
    let p=hold.presentation(now:6,waitSlouchAllowed:true); return p.node == "needs_input" && p.artwork == .slouch && p.frame == 20 && p.wantsAnimation
}
check("the waiting loop wraps at 140 frames") { hold.presentation(now:12.5,waitSlouchAllowed:true).frame == 10 }
check("reduced motion holds the waiting pose at the table") {
    let p=hold.presentation(now:6,motionAllowed:false,waitSlouchAllowed:true); return p.node == "needs_input" && p.artwork == .slouch && p.frame == 0 && !p.wantsAnimation
}
check("without the slouch clip she waits standing as before") { let p=hold.presentation(now:6); return p.node == "needs_input" && p.artwork == .standing }
hold.click(now:20)
check("a click while waiting is answered from the table") {
    let p=hold.presentation(now:20.2,waitSlouchAllowed:true)
    return p.node == "react_notice" && p.artwork == .slouch && p.caption == "那边等你确认哦" && p.frame == Int(15.2*20) % 140 && p.wantsAnimation
}
check("after the answer she is still waiting at the table") { let p=hold.presentation(now:23,waitSlouchAllowed:true); return p.node == "needs_input" && p.artwork == .slouch }
hold.setBase("idle",now:30)
check("once the user has answered she stands again") { hold.presentation(now:31,waitSlouchAllowed:true).artwork == .standing }
let idleOnly=PetBehavior(now:0); idleOnly.setBase("idle",now:0)
check("the waiting pose never shows while idle") { idleOnly.presentation(now:50,waitSlouchAllowed:true).artwork == .standing }
check("smoke covers standing to waiting, not the work table to waiting") {
    DisplayBridge.covers(from:shown("idle_relaxed",.standing),to:shown("needs_input",.slouch)) &&
    DisplayBridge.covers(from:shown("needs_input",.slouch),to:shown("idle_relaxed",.standing)) &&
    !DisplayBridge.covers(from:shown("work_eating_task_2",.workEatingTier2),to:shown("needs_input",.slouch)) &&
    !DisplayBridge.covers(from:shown("needs_input",.slouch),to:shown("react_notice",.slouch))
}
// A failure: she hangs her head and sighs once, then stands again.
let upset=talker(); upset.setBase("working",now:0); upset.setBase("failed",now:10)
check("a failure starts on the standing pose and sinks into the droop") {
    let a=upset.presentation(now:10.05,droopAllowed:true), b=upset.presentation(now:10.2,droopAllowed:true)
    return a.node == "failed" && a.artwork == .droop && a.frame == 0 && b.frame == 1 && b.wantsAnimation && b.caption == "啧，出岔子了"
}
check("her head sinks through the half-sagged pose and the sigh is held with the head down") {
    upset.presentation(now:10.35,droopAllowed:true).frame == 2 && [10.6,1.0+10,11.9].allSatisfy { upset.presentation(now:$0,droopAllowed:true).frame == 3 }
}
check("the head comes back up through the half pose") {
    upset.presentation(now:12.1,droopAllowed:true).frame == 2 && upset.presentation(now:12.25,droopAllowed:true).frame == 1 && upset.presentation(now:12.45,droopAllowed:true).frame == 0
}
check("after the sigh a failure is the standing pose again") {
    let p=upset.presentation(now:12.6,droopAllowed:true); return p.node == "failed" && p.artwork == .standing && p.frame == 0
}
check("the droop does not replay while the failure lasts, even after a drag") {
    upset.beginDrag(now:20); upset.endDrag(now:21)
    return upset.presentation(now:21.5,droopAllowed:true).artwork == .standing && upset.presentation(now:60,droopAllowed:true).artwork == .standing
}
upset.setBase("working",now:70); upset.setBase("failed",now:80)
check("a new failure droops again") { let p=upset.presentation(now:81,droopAllowed:true); return p.artwork == .droop && p.frame == 3 }
check("reduced motion keeps a failure on the standing pose") {
    let p=upset.presentation(now:81,motionAllowed:false,droopAllowed:true); return p.node == "failed" && p.artwork == .standing && p.frame == 0
}
check("without the droop drawings a failure keeps the eyelid wince") {
    let fresh=talker(); fresh.setBase("working",now:0); fresh.setBase("failed",now:10)
    let p=fresh.presentation(now:10.2); return p.artwork == .standing && p.frame == 97 && p.wantsAnimation
}
check("a muted pet still droops") {
    let quiet=PetBehavior(now:0); quiet.setBase("working",now:0); quiet.setBase("failed",now:10)
    let p=quiet.presentation(now:11,droopAllowed:true); return p.artwork == .droop && p.frame == 3 && p.caption.isEmpty
}
check("the droop belongs to the standing family and never draws smoke") {
    PoseFamily(.droop) == .standing && !DisplayBridge.covers(from:shown("work_eating_task_2",.workEatingTier2),to:shown("failed",.droop))
}
// Night sleep: late at night, nothing to do and nobody touching her for twenty minutes.
func nightModel(hour: Int = 1, _ trace: Trace? = nil) -> (PetBehavior, () -> Void) {
    var h = hour
    let m = PetBehavior(now:0); m.remarksEnabled = true; m.clock = { PetClock(hour:h,month:11,day:11) }; trace?.attach(m)
    m.idleAutonomy = false   // the shipped default: idle is plain standing
    m.setBase("idle",now:0); _ = m.presentation(now:0.1,nightSleepAllowed:true)
    return (m, { h = 9 })
}
func nightShow(_ m: PetBehavior, _ t: Double, motion: Bool = true, allowed: Bool = true) -> PetPresentation {
    m.presentation(now:t,motionAllowed:motion,nightSleepAllowed:allowed)
}
let (nsDozer, nsDawn) = nightModel()
check("she stays standing until twenty quiet minutes have passed") { let p=nightShow(nsDozer,1199); return p.artwork == .standing && p.node == "idle_relaxed" }
check("then she sits down awake, says she is sleepy, yawns and droops") {
    let a=nightShow(nsDozer,1200), b=nightShow(nsDozer,1201.5), c=nightShow(nsDozer,1202.5)
    return a.node == "night_sleep" && a.artwork == .sleeping && a.frame == 1 && a.caption == "困了…睡会儿" && a.wantsAnimation
        && b.frame == 2 && c.frame == 3 && c.caption.isEmpty
}
check("she nods off once before she sleeps") { nightShow(nsDozer,1203.5).frame == 0 && nightShow(nsDozer,1204.1).frame == 3 && nightShow(nsDozer,1204.9).frame == 0 }
check("asleep she shows Zzz for a few seconds, then nothing, and stops animating") {
    let a=nightShow(nsDozer,1206), b=nightShow(nsDozer,1210)
    return a.caption == "呼…" && a.balloon == .thought && a.wantsAnimation && b.frame == 0 && b.caption.isEmpty && !b.wantsAnimation
}
check("she sleeps for hours without a timer") { let p=nightShow(nsDozer,8998.3); return p.node == "night_sleep" && p.artwork == .sleeping && p.frame == 0 && !p.wantsAnimation }
check("asleep she breathes in for 1.6 seconds of every four") {
    nightShow(nsDozer,1206).frame == 0 && nightShow(nsDozer,1207.3).frame == 4 && nightShow(nsDozer,1208.7).frame == 4 && nightShow(nsDozer,1208.9).frame == 0 && nightShow(nsDozer,1211.3).frame == 4
}
nsDozer.click(now:9001)
check("a click wakes her: drowsy, a yawn, eyes open, with a sleepy line") {
    let a=nightShow(nsDozer,9001.1), b=nightShow(nsDozer,9002), c=nightShow(nsDozer,9003)
    return a.node == "night_wake" && a.artwork == .sleeping && a.frame == 3 && a.caption == "嗯…谁啊" && b.frame == 2 && c.frame == 1
}
check("a second click while she is getting up changes nothing") { nsDozer.click(now:9002.2); return nightShow(nsDozer,9002.3).node == "night_wake" }
check("then she stands, and the quiet time starts over") {
    let p=nightShow(nsDozer,9003.5); return p.artwork == .standing && p.node == "idle_relaxed" && nightShow(nsDozer,9003.5+1199).artwork == .standing
        && nightShow(nsDozer,9003.5+1201).artwork == .sleeping
}
check("daybreak wakes her with a morning line") {
    nsDawn(); let p=nightShow(nsDozer,12000); return p.node == "night_wake" && p.caption == "呼啊…天亮了" && nightShow(nsDozer,12003).artwork == .standing
}
check("by day she nsNever goes to sleep") { nightShow(nsDozer,20000).artwork == .standing }
let (nsWorker, _) = nightModel()
_ = nightShow(nsWorker,1300)
check("real work wakes her at once, straight to the work table") {
    nsWorker.setWorkStatus("working",activeTaskCount:2,now:1400); let p=nightShow(nsWorker,1400.1); return p.artwork == .workEatingTier2 || p.node.hasPrefix("work_")
}
let (nsAsker, _) = nightModel(); _ = nightShow(nsAsker,1300); nsAsker.setBase("needs_input",now:1400)
check("a question for the user wakes her too") { !nsAsker.isSleeping && nightShow(nsAsker,1400.1).node == "needs_input" }
let (nsBroken, _) = nightModel(); _ = nightShow(nsBroken,1300); nsBroken.setBase("failed",now:1400)
check("a failure wakes her") { !nsBroken.isSleeping && nightShow(nsBroken,1400.1).node == "failed" }
let (nsSettled, _) = nightModel(); _ = nightShow(nsSettled,1300); nsSettled.setBase("disconnected",now:1400)
check("Codex closing for the night does not wake her") { nsSettled.isSleeping && nightShow(nsSettled,1500).artwork == .sleeping }
let (nsDragged, _) = nightModel(); _ = nightShow(nsDragged,1300); nsDragged.beginDrag(now:1400)
check("dragging lifts her out of sleep at once") { !nsDragged.isSleeping && nightShow(nsDragged,1400.1).node == "drag_float" }
let (nsFed, _) = nightModel(); _ = nightShow(nsFed,1300); nsFed.feed(now:1400)
check("an offering wakes her to eat") { let p=nightShow(nsFed,1400.5); return !nsFed.isSleeping && p.artwork == .eating }
let (nsOff, _) = nightModel(); _ = nightShow(nsOff,1300)
check("turning the switch nsOff, or pausing, stands her up; without the switch she nsNever sleeps") {
    let p=nightShow(nsOff,1400,allowed:false); let (nsNever, _) = nightModel()
    return p.artwork == .standing && !nsOff.isSleeping && nsNever.presentation(now:5000).artwork == .standing
}
let (nsStill, _) = nightModel()
check("reduced motion goes straight to the sleep pose and wakes without the poses in between") {
    _ = nightShow(nsStill,5,motion:false)   // the switch to reduced motion itself restarts the quiet time
    let a=nightShow(nsStill,1206,motion:false); nsStill.click(now:1300); let b=nightShow(nsStill,1300.5,motion:false)
    return a.artwork == .sleeping && a.frame == 0 && !a.wantsAnimation && b.node == "night_wake" && b.frame == 1 && b.caption == "嗯…谁啊"
}
let (nsBusy, _) = nightModel(); nsBusy.setBase("working",now:10)
check("she does not fall asleep while work is going on or waiting for an answer") {
    let a=nightShow(nsBusy,5000).artwork; nsBusy.setBase("needs_input",now:5001); return a != .sleeping && nightShow(nsBusy,9000).artwork != .sleeping
}
let (nsPoked, _) = nightModel(); nsPoked.click(now:1000); _ = nightShow(nsPoked,1001)
check("a click restarts the twenty minutes") { nightShow(nsPoked,1300).artwork == .standing && nightShow(nsPoked,2201).artwork == .sleeping }
let (nsMute, _) = nightModel(); nsMute.remarksEnabled = false
check("a muted pet sleeps without words") { nightShow(nsMute,1200).caption.isEmpty && nightShow(nsMute,1206).caption.isEmpty && nightShow(nsMute,1206).artwork == .sleeping }
check("smoke covers standing to the sleep table and back, and nsNever a click reaction") {
    DisplayBridge.covers(from:shown("idle_relaxed",.standing),to:shown("night_sleep",.sleeping)) &&
    DisplayBridge.covers(from:shown("night_wake",.sleeping),to:shown("idle_relaxed",.standing)) &&
    !DisplayBridge.covers(from:shown("night_sleep",.sleeping),to:shown("night_wake",.sleeping)) &&
    !DisplayBridge.covers(from:shown("night_sleep",.sleeping),to:shown("work_eating_task_2",.workEatingTier2))
}
let nsSleepLog=Trace(); let (nsLogged2, _) = nightModel(hour:1, nsSleepLog); _ = nightShow(nsLogged2,1300)
check("falling asleep is traced with the hour") { nsSleepLog.first("night_sleep")?["hour"] == "1" }
// The gohei: the fourth click on her standing pose.
let gzCross=PetBehavior(now:0); gzCross.setBase("idle",now:0); _ = gzCross.presentation(now:0.1,goheiAllowed:true)
for t in [1.0,1.1,1.2,1.3] { gzCross.click(now:t) }
check("the fourth click on her standing pose draws the gohei, then brandishes it") {
    let a=gzCross.presentation(now:1.4,goheiAllowed:true), b=gzCross.presentation(now:1.9,goheiAllowed:true)
    return a.node == "react_gohei" && a.artwork == .gohei && a.frame == 1 && gzCross.presentation(now:1.55,goheiAllowed:true).frame == 2 && b.frame == 3 && !b.usesAnnoyedArt
        && a.caption == "啧，再闹就退治你" && a.balloon == .shout
}
check("the gohei is put away and clicks rest for a moment, as after the frown") {
    let p=gzCross.presentation(now:2.8,goheiAllowed:true); gzCross.click(now:3)
    return p.artwork == .standing && p.node == "idle_relaxed" && gzCross.presentation(now:3.1,goheiAllowed:true).node == "idle_relaxed"
}
check("reduced motion answers the fourth click from the standing pose") {
    let m=PetBehavior(now:0); m.setBase("idle",now:0); _ = m.presentation(now:0.1,motionAllowed:false,goheiAllowed:true)
    for t in [1.0,1.1,1.2,1.3] { m.click(now:t) }
    let p=m.presentation(now:1.5,motionAllowed:false,goheiAllowed:true); return p.node == "react_gohei" && p.artwork == .standing && p.frame == 0
}
// The execution: now and then the fourth quick click on her standing pose ends in the Fantasy Seal.
final class Rolls { var queue: [Double]; init(_ q: [Double]) { queue = q } }
func executioner(_ rolls: [Double], motion: Bool = true) -> PetBehavior {
    let box = Rolls(rolls)
    let m = PetBehavior(now:0, executionUnit: { box.queue.isEmpty ? 0.99 : box.queue.removeFirst() })
    m.setBase("idle",now:0); _ = m.presentation(now:0.1,motionAllowed:motion,goheiAllowed:true,executionAllowed:true); return m
}
func poke4(_ m: PetBehavior, at t: Double) { for d in [0.0,0.1,0.2,0.3] { m.click(now:t + d) } }
func ex(_ m: PetBehavior, _ t: Double, motion: Bool = true) -> PetPresentation { m.presentation(now:t,motionAllowed:motion,goheiAllowed:true,executionAllowed:true) }
check("a low roll on the fourth quick click casts the Fantasy Seal: gohei, spell, burst with a shake, job done, standing") {
    let m = executioner([0.2]); poke4(m, at:1); let s = 1.3
    let draw = ex(m,s+0.05), spell = ex(m,s+1.5), burst = ex(m,s+2.05), late = ex(m,s+2.45), done = ex(m,s+3.0), after = ex(m,s+4.2)
    return draw.node == "react_execution" && draw.artwork == .execution && draw.frame == 1 && draw.caption == PetLines.executionDraw[0] && draw.balloon == .shout
        && spell.frame == 4 && spell.caption == PetLines.executionSpell && burst.frame == 5 && burst.shake != 0 && late.shake == 0
        && done.frame == 6 && done.caption == PetLines.executionDone[0] && done.shake == 0
        && after.node == "idle_relaxed" && after.artwork == .standing
}
check("a high roll keeps the plain gohei; poked that far again within three minutes the chance rises to 0.6") {
    let m = executioner([0.3, 0.3]); poke4(m, at:1)
    let first = ex(m,1.4); poke4(m, at:10); let second = ex(m,10.4)
    return first.node == "react_gohei" && second.node == "react_execution"
}
check("after three quiet minutes the chance is back to a quarter") {
    let m = executioner([0.3, 0.3]); poke4(m, at:1); _ = ex(m,1.4); poke4(m, at:200)
    return ex(m,200.4).node == "react_gohei"
}
check("the execution is locked and clicks rest two seconds after it") {
    let m = executioner([0.0]); poke4(m, at:1); m.click(now:2); let held = ex(m,2.1)
    m.click(now:6.5); let rested = ex(m,6.6); m.click(now:7.6)
    return held.node == "react_execution" && rested.node == "idle_relaxed" && ex(m,7.7).node == "react_notice"
}
check("without the switch or the drawings there is no roll and the gohei plays") {
    let m = PetBehavior(now:0, executionUnit: { 0 }); m.setBase("idle",now:0); _ = m.presentation(now:0.1,goheiAllowed:true)
    for t in [1.0,1.1,1.2,1.3] { m.click(now:t) }
    return m.presentation(now:1.4,goheiAllowed:true).node == "react_gohei"
}
check("under reduced motion the execution keeps the standing pose and its words, without a shake") {
    let m = executioner([0.0], motion:false); poke4(m, at:1)
    let a = ex(m,1.35,motion:false), b = ex(m,3.35,motion:false), c = ex(m,4.4,motion:false)
    return a.node == "react_execution" && a.artwork == .standing && a.frame == 0 && b.shake == 0 && b.caption == PetLines.executionSpell
        && c.caption == PetLines.executionDone[0]
}
check("at the work table the fourth click is still the eating frown, never the execution") {
    let m = PetBehavior(now:0, executionUnit: { 0 }); m.setWorkStatus("working",activeTaskCount:2,now:0)
    _ = m.presentation(now:0.1,availableWorkTiers:[2],goheiAllowed:true,executionAllowed:true)
    for t in [1.0,1.1,1.2,1.3] { m.click(now:t) }
    return m.presentation(now:1.4,availableWorkTiers:[2],goheiAllowed:true,executionAllowed:true).node == "react_annoyed"
}
check("without the gohei drawings the fourth click keeps the old frown") {
    let m=PetBehavior(now:0); m.setBase("idle",now:0); for t in [1.0,1.1,1.2,1.3] { m.click(now:t) }
    return m.presentation(now:1.5).node == "react_annoyed"
}
check("at the work table the fourth click is still the eating frown") {
    let m=PetBehavior(now:0); m.setWorkStatus("working",activeTaskCount:2,now:0); _ = m.presentation(now:0.1,goheiAllowed:true)
    for t in [1.0,1.1,1.2,1.3] { m.click(now:t) }
    return m.presentation(now:1.5,goheiAllowed:true).node == "react_annoyed"
}
// Floating while she is dragged.
let gzCarried=PetBehavior(now:0); gzCarried.setBase("idle",now:0); gzCarried.beginDrag(now:10)
check("dragged, she floats and her cloth flutters between two drawings") {
    let a=gzCarried.presentation(now:10.1,floatAllowed:true), b=gzCarried.presentation(now:10.4,floatAllowed:true), c=gzCarried.presentation(now:10.7,floatAllowed:true)
    return a.node == "drag_float" && a.artwork == .float && a.frame == 1 && b.frame == 2 && c.frame == 1 && a.wantsAnimation && !a.caption.isEmpty
}
check("reduced motion holds one floating drawing") {
    let p=gzCarried.presentation(now:10.4,motionAllowed:false,floatAllowed:true); return p.artwork == .float && p.frame == 1 && !p.wantsAnimation
}
check("without the float drawings a drag keeps the standing pose") { let p=gzCarried.presentation(now:10.4); return p.artwork == .standing && p.frame == 0 }
gzCarried.endDrag(now:12)
check("put down, she lands on her feet") { let p=gzCarried.presentation(now:12.1,floatAllowed:true); return p.node == "drag_land" && p.artwork == .standing }
check("a failure outranks the float") {
    let m=PetBehavior(now:0); m.setBase("failed",now:0); m.beginDrag(now:5); return m.presentation(now:5.1,floatAllowed:true).node == "failed"
}
// Sweeping: the morning greeting, and an idle activity when those are switched on.
func gzKeeper(hour: Int, month: Int = 11) -> PetBehavior {
    let m=PetBehavior(now:0); m.remarksEnabled = true; m.clock = { PetClock(hour:hour,month:month,day:11) }; m.idleAutonomy = false; m.setBase("idle",now:0)
    _ = m.presentation(now:0.1,sweepAllowed:true); return m
}
let gzMorning=gzKeeper(hour:9); gzMorning.greet(now:1,sweep:true)
check("a morning launch finds her sweeping, with a greeting that says so") {
    let a=gzMorning.presentation(now:1.3,sweepAllowed:true), b=gzMorning.presentation(now:1.7,sweepAllowed:true)
    return a.node == "idle_sweep" && a.artwork == .sweep && a.frame == 1 && b.frame == 2 && a.caption == "早，正扫地呢"
}
check("four strokes, then she stands again") { gzMorning.presentation(now:4.2,sweepAllowed:true).frame == 2 && gzMorning.presentation(now:4.5,sweepAllowed:true).artwork == .standing }
check("at other hours the greeting is the ordinary one") {
    let m=gzKeeper(hour:15); m.greet(now:1,sweep:true); let p=m.presentation(now:1.3,sweepAllowed:true); return p.artwork == .standing && p.caption == "下午好，喝茶吗"
}
check("a click while she sweeps is answered standing") {
    let m=gzKeeper(hour:9); m.greet(now:1,sweep:true); m.click(now:2); let p=m.presentation(now:2.1,sweepAllowed:true); return p.node == "react_notice" && p.artwork == .standing
}
check("idle sweeping needs idle activities switched on and the drawings") {
    let off=PetBehavior(now:0,randomUnit:{0.31}); off.idleAutonomy = false; off.setBase("idle",now:0)
    let none=PetBehavior(now:0,randomUnit:{0.31}); none.setBase("idle",now:0)
    return (0...400).allSatisfy { off.presentation(now:Double($0),sweepAllowed:true).artwork != .sweep }
        && (0...400).allSatisfy { none.presentation(now:Double($0)).artwork != .sweep }
}
check("with idle activities on she sometimes sweeps, and says a sweeping line") {
    let m=PetBehavior(now:0,randomUnit:{0.31}); m.remarksEnabled = true; m.setBase("idle",now:0)
    let seen=(0...400).map { m.presentation(now:Double($0),sweepAllowed:true) }.first { $0.artwork == .sweep }
    return seen?.node == "idle_sweep" && seen?.caption == "扫完再喝茶"
}
check("adding the sweep leaves the meal and slouch draws where they were") {
    let meal=PetBehavior(now:0,randomUnit:{0.10}); meal.setBase("idle",now:0)
    let rest=PetBehavior(now:0,randomUnit:{0.27}); rest.setBase("idle",now:0)
    return (0...400).contains { meal.presentation(now:Double($0),sweepAllowed:true).artwork == .eating }
        && (0...400).contains { rest.presentation(now:Double($0),sweepAllowed:true).artwork == .slouch }
}
check("in autumn the sweep's share of the draw doubles") {
    let fall=PetBehavior(now:0,randomUnit:{0.40}); fall.clock = { PetClock(hour:14,month:10,day:11) }; fall.setBase("idle",now:0)
    let spring=PetBehavior(now:0,randomUnit:{0.40}); spring.clock = { PetClock(hour:14,month:4,day:11) }; spring.setBase("idle",now:0)
    return (0...400).contains { fall.presentation(now:Double($0),sweepAllowed:true).artwork == .sweep }
        && !(0...400).contains { spring.presentation(now:Double($0),sweepAllowed:true).artwork == .sweep }
}
check("the three new poses belong to the standing family") { [PetArtwork.gohei,.float,.sweep].allSatisfy { PoseFamily($0) == .standing } }
// Sitting down and getting up inside the display bridge.
func poses(_ plan: [DisplayBridge.Step]) -> [DisplayBridge.Pose] { plan.map(\.pose) }
func puffs(_ plan: [DisplayBridge.Step]) -> [Int?] { plan.map(\.puff) }
let sitDown=DisplayBridge.plan(from:.standing,to:.table,authored:true), getUp=DisplayBridge.plan(from:.table,to:.standing,authored:true)
check("leaving the standing pose she bends, crouches, and the smoke takes her as she kneels") {
    poses(sitDown) == [.bend,.bend,.crouch,.crouch,.kneel,.kneel,.incoming,.incoming,.incoming] && puffs(sitDown) == [nil,nil,nil,nil,0,1,1,2,3]
}
check("arriving at the standing pose the smoke clears on her kneeling, and she gets up") {
    poses(getUp) == [.outgoing,.outgoing,.kneel,.kneel,.kneel,.crouch,.crouch,.bend] && puffs(getUp) == [0,1,1,2,3,nil,nil,nil]
}
check("the swap to the new drawing still happens under the full cloud") {
    sitDown[5].puff == 1 && sitDown[6].puff == 1 && sitDown[5].pose != sitDown[6].pose && getUp[1].puff == 1 && getUp[2].puff == 1 && getUp[1].pose != getUp[2].pose
}
check("sitting on the floor to eat uses the same drawings") { poses(DisplayBridge.plan(from:.standing,to:.floor,authored:true)) == poses(sitDown) && poses(DisplayBridge.plan(from:.floor,to:.standing,authored:true)) == poses(getUp) }
check("between the floor and the table there is only smoke") { poses(DisplayBridge.plan(from:.floor,to:.table,authored:true)) == [.outgoing,.outgoing,.incoming,.incoming,.incoming] }
check("without the sit drawings every bridge is the five smoke steps it was") {
    let plain=DisplayBridge.plan(from:.standing,to:.table,authored:false)
    return poses(plain) == [.outgoing,.outgoing,.incoming,.incoming,.incoming] && puffs(plain) == [0,1,1,2,3] && poses(DisplayBridge.plan(from:.table,to:.standing,authored:false)) == poses(plain)
}
check("a bridge step is found by time and ends with its plan") {
    DisplayBridge.step(at:0,in:sitDown)?.pose == .bend && DisplayBridge.step(at:0.33,in:sitDown)?.puff == 0 && DisplayBridge.step(at:0.49,in:sitDown)?.pose == .incoming
        && DisplayBridge.step(at:0.72,in:sitDown) == nil && DisplayBridge.step(at:0.63,in:getUp)?.pose == .bend && DisplayBridge.step(at:0.64,in:getUp) == nil
}
check("a click, a drag or a failure drops a bridge that is on screen; a settled pose does not") {
    DisplayBridge.interrupts(shown("react_notice",.standing)) && DisplayBridge.interrupts(shown("drag_float",.float)) && DisplayBridge.interrupts(shown("failed",.droop))
        && !DisplayBridge.interrupts(shown("work_eating_task_2",.workEatingTier2)) && !DisplayBridge.interrupts(shown("idle_relaxed",.standing))
}
check("the sit drawings belong to the standing family") { PoseFamily(.sit) == .standing }

// The stretch: on her feet again after a round of real work.
func stWorker(_ sitting: Double, remarks: Bool = false) -> PetBehavior {
    let m=PetBehavior(now:0); m.idleAutonomy=false; m.remarksEnabled=remarks
    m.setWorkStatus("working",activeTaskCount:1,now:0); _ = m.presentation(now:1,teaAllowed:true,stretchAllowed:true)
    m.setBase("round_ended",now:sitting); _ = m.presentation(now:sitting+1,teaAllowed:true,stretchAllowed:true); return m
}
func stShow(_ m: PetBehavior, _ now: Double, motion: Bool = true, tea: Bool = true, stretch: Bool = true) -> PetPresentation {
    m.presentation(now:now,motionAllowed:motion,teaAllowed:tea,stretchAllowed:stretch)
}
check("after a three-minute sitting and her tea she stands up and stretches once") {
    let m=stWorker(200); let tea=stShow(m,229); m.setBase("idle",now:230)
    let rest=stShow(m,230.4), fists=stShow(m,230.85), half=stShow(m,231.05), wide=stShow(m,231.8), down=stShow(m,232.75), after=stShow(m,233.3)
    return tea.artwork == .teaBreak && rest.node == "idle_stretch" && rest.artwork == .stretch && rest.frame == 0
        && fists.frame == 1 && half.frame == 2 && wide.frame == 3 && down.frame == 2 && after.node == "idle_relaxed" && after.artwork == .standing
}
check("the stretch waits out the stand-up bridge on the standing still") {
    guard case .table(let frames, let fps) = PetAction.production[.stretch]!.frames else { return false }
    let lead = Double(frames.prefix { $0 == 0 }.count) / fps
    return lead >= DisplayBridge.frameSeconds * Double(DisplayBridge.plan(from:.table,to:.standing,authored:true).count) && frames.last == 0
        && abs(Double(frames.count) / fps - PetAction.production[.stretch]!.duration!) < 0.001
}
check("a short round earns no stretch") {
    let m=stWorker(120); m.setBase("idle",now:150); return stShow(m,151.5).node == "idle_relaxed"
}
check("she stretches only once per sitting") {
    let m=stWorker(200); m.setBase("idle",now:230); _ = stShow(m,234); m.setBase("round_ended",now:240); m.setBase("idle",now:270)
    return stShow(m,271.5).node == "idle_relaxed"
}
check("without the stretch drawings she simply stands") {
    let m=stWorker(200); _ = stShow(m,229,stretch:false); m.setBase("idle",now:230); return stShow(m,231.5,stretch:false).node == "idle_relaxed"
}
check("with no tea drawn she stretches as the round ends") {
    let m=PetBehavior(now:0); m.idleAutonomy=false; m.setWorkStatus("working",activeTaskCount:1,now:0); _ = stShow(m,1,tea:false)
    m.setBase("round_ended",now:200); let wide=stShow(m,201.8,tea:false); m.setBase("idle",now:230)
    return wide.node == "idle_stretch" && wide.frame == 3 && stShow(m,231.5,tea:false).node == "idle_relaxed"
}
check("work that resumes during the tea forfeits the stretch, and new work ends one in progress") {
    let a=stWorker(200); a.setWorkStatus("working",activeTaskCount:1,now:210); a.setBase("round_ended",now:215); a.setBase("needs_input",now:220); a.setBase("idle",now:230)
    let b=stWorker(200); b.setBase("idle",now:230); _ = stShow(b,231.8); b.setWorkStatus("working",activeTaskCount:1,now:232)
    return stShow(a,231.5).node == "idle_relaxed" && stShow(b,232.1).node.hasPrefix("work_")
}
check("a click outranks the stretch") {
    let m=stWorker(200); m.setBase("idle",now:230); _ = stShow(m,231.8); m.click(now:232); return stShow(m,232.1).node == "react_notice"
}
check("reduced motion keeps her standing through the stretch, with its words") {
    let m=stWorker(200,remarks:true); m.setBase("idle",now:230); let p=stShow(m,231.8,motion:false)
    return p.artwork == .standing && p.frame == 0 && PetLines.stretch.contains(p.caption)
}
check("the stretch has its own words and they rotate") {
    let m=stWorker(200,remarks:true); m.setBase("idle",now:230); let first=stShow(m,231.8).caption
    _ = stShow(m,234); m.setWorkStatus("working",activeTaskCount:1,now:1000); _ = stShow(m,1001); m.setBase("round_ended",now:1300); _ = stShow(m,1301); m.setBase("idle",now:1330)
    return first == PetLines.stretch[0] && stShow(m,1331.8).caption == PetLines.stretch[1]
}
check("the stretch belongs to the standing family and never drops a bridge") {
    PoseFamily(.stretch) == .standing && !DisplayBridge.interrupts(PetPresentation(node:"idle_stretch",frame:0,caption:"",wantsAnimation:true,artwork:.stretch))
}

// Left waiting on the user, she reminds twice and then lets it be.
func wnWaiter() -> PetBehavior {
    let m=PetBehavior(now:0); m.idleAutonomy=false; m.remarksEnabled=true
    m.setWorkStatus("working",activeTaskCount:1,now:0); _ = m.presentation(now:1,waitSlouchAllowed:true); m.setBase("needs_input",now:10); return m
}
func wnSaid(_ m: PetBehavior, _ now: Double) -> String { m.presentation(now:now,waitSlouchAllowed:true).caption }
check("three minutes into a wait she reminds the user once, from the table") {
    let m=wnWaiter(); let first=wnSaid(m,11), quiet=wnSaid(m,150), nag=m.presentation(now:191,waitSlouchAllowed:true)
    return PetLines.events[.needsInput]!.contains(first) && quiet.isEmpty && nag.caption == PetLines.events[.waitNag]![0] && nag.artwork == .slouch
        && wnSaid(m,194).count > 0 && wnSaid(m,196).isEmpty && wnSaid(m,400).isEmpty
}
check("ten minutes in she says so once more, and never a third time") {
    let m=wnWaiter(); _ = wnSaid(m,191); let long=wnSaid(m,611)
    return long == PetLines.events[.waitLong]![0] && wnSaid(m,1300).isEmpty && wnSaid(m,4000).isEmpty
}
check("a click during the wait does not restart the reminder clock") {
    let m=wnWaiter(); m.click(now:100); _ = wnSaid(m,100.1); _ = wnSaid(m,102); return wnSaid(m,191) == PetLines.events[.waitNag]![0]
}
check("a new wait starts its reminders over, and the lines rotate") {
    let m=wnWaiter(); _ = wnSaid(m,191); m.setWorkStatus("working",activeTaskCount:1,now:200); m.setBase("needs_input",now:300)
    return wnSaid(m,470).isEmpty && wnSaid(m,481) == PetLines.events[.waitNag]![1]
}
check("with remarks muted the wait stays silent") {
    let m=wnWaiter(); m.remarksEnabled=false; return wnSaid(m,191).isEmpty && wnSaid(m,611).isEmpty
}

// Dated occasions of the shrine's year.
check("dated occasions have a line, ordinary days do not") {
    PetLines.occasionLine(PetClock(hour:9,month:2,day:3)) == "撒豆子？萃香要哭" && PetLines.occasionLine(PetClock(hour:9,month:12,day:31)) == "明天该有香火钱吧"
        && PetLines.occasionLine(PetClock(hour:9,month:7,day:7)) != nil && PetLines.occasionLine(PetClock(hour:9,month:7,day:8)) == nil
        && PetLines.occasionLine(PetClock(hour:9,month:11,day:11)) == nil && PetLines.occasionLine(PetClock(hour:9,month:4,day:5)) == PetLines.occasionLine(PetClock(hour:9,month:3,day:28))
}
check("no two occasions overlap and every date is real") {
    var seen=Set<Int>()
    for o in PetLines.occasions { for d in o.days { if !(1...31).contains(d) || !(1...12).contains(o.month) || !seen.insert(o.month*100+d).inserted { return false } } }
    return !seen.isEmpty && !(1...3).contains { seen.contains(100+$0) }
}
check("on an occasion her idle notice rotation gains that line, and only then") {
    let plain=PetLines.lines(for:.notice,scene:.idle,clock:PetClock(hour:9,month:11,day:11))
    let eve=PetLines.lines(for:.notice,scene:.idle,clock:PetClock(hour:9,month:12,day:31))
    return eve.count == plain.count + 1 && eve.last == "明天该有香火钱吧" && !PetLines.lines(for:.notice,scene:.working,clock:PetClock(hour:9,month:12,day:31)).contains("除夕，等着敲钟")
}

// Winter: the break after work is spent in the kotatsu.
func ktWorker(month: Int, sitting: Double = 200, remarks: Bool = true, kotatsu: Bool = true) -> PetBehavior {
    let m=PetBehavior(now:0, breakUnit: { 0 }); m.idleAutonomy=false; m.remarksEnabled=remarks; m.clock = { PetClock(hour:15,month:month,day:15) }
    m.setWorkStatus("working",activeTaskCount:1,now:0); _ = m.presentation(now:1,teaAllowed:true,stretchAllowed:true,kotatsuAllowed:kotatsu)
    m.setBase("round_ended",now:sitting); return m
}
func ktShow(_ m: PetBehavior, _ now: Double, motion: Bool = true, kotatsu: Bool = true) -> PetPresentation {
    m.presentation(now:now,motionAllowed:motion,teaAllowed:true,stretchAllowed:true,kotatsuAllowed:kotatsu)
}
check("December to February count as winter, the other months do not") {
    [12,1,2].allSatisfy { PetClock(hour:9,month:$0,day:10).isWinter } && (3...11).allSatisfy { !PetClock(hour:9,month:$0,day:10).isWinter }
}
check("in winter a finished round puts her in the kotatsu, and says so") {
    let m=ktWorker(month:1); let p=ktShow(m,201.25)
    return p.node == "kotatsu_break" && p.artwork == .kotatsu && p.frame == 12 && PetLines.roundEndedWinter.contains(p.caption)
}
check("in the other seasons, without a clock, or without the drawings it is the tea break") {
    let summer=ktShow(ktWorker(month:7),201.25), missing=ktShow(ktWorker(month:1,kotatsu:false),201.25,kotatsu:false)
    let m=PetBehavior(now:0); m.idleAutonomy=false; m.setWorkStatus("working",activeTaskCount:1,now:0); _ = ktShow(m,1); m.setBase("round_ended",now:200)
    return summer.artwork == .teaBreak && PetLines.events[.roundEnded]!.contains(summer.caption) && missing.artwork == .teaBreak
        && PetLines.events[.roundEnded]!.contains(missing.caption) && ktShow(m,201.25).artwork == .teaBreak
}
check("clicked in the kotatsu she answers from inside it, in its own words") {
    let m=ktWorker(month:12); _ = ktShow(m,204); m.click(now:205); let p=ktShow(m,205.1)
    m.click(now:205.3); let q=ktShow(m,205.4)
    return p.node == "react_notice" && p.artwork == .kotatsu && PetLines.notice[.kotatsu]!.contains(p.caption)
        && q.artwork == .kotatsu && PetLines.poke[.kotatsu]!.contains(q.caption)
}
check("reduced motion keeps her in the kotatsu on its first drawing") {
    let p=ktShow(ktWorker(month:2),201.25,motion:false); return p.artwork == .kotatsu && p.frame == 0 && !p.wantsAnimation
}
check("after the kotatsu she stands up and stretches with the winter words") {
    let m=ktWorker(month:1); _ = ktShow(m,201); m.setBase("idle",now:230); let wide=ktShow(m,231.8)
    let t=ktWorker(month:7); _ = ktShow(t,201); t.setBase("idle",now:230)
    return wide.node == "idle_stretch" && wide.frame == 3 && wide.caption == PetLines.stretchWinter[0]
        && PetLines.stretchWinter.contains("真不想出被炉") && !PetLines.stretchWinter.contains("茶也喝完了") && ktShow(t,231.8).caption == PetLines.stretch[0]
}
check("the kotatsu belongs to the table family and is held like the tea") {
    PoseFamily(.kotatsu) == .table && PetScene.kotatsu.heldArtwork == .kotatsu && PetScene.kotatsu.heldFrameCount == 48 && !PetScene.kotatsu.isEating
}

// The shrine's tally: each finished round of real work is one visitor today.
final class TallyDay { var month = 6, day = 15, hour = 15 }
func tlKeeper(_ d: TallyDay, remarks: Bool = true) -> PetBehavior {
    let m=PetBehavior(now:0); m.idleAutonomy=false; m.remarksEnabled=remarks; m.clock = { PetClock(hour:d.hour,month:d.month,day:d.day) }
    m.setBase("idle",now:0); _ = tlShow(m,0.1); return m
}
func tlShow(_ m: PetBehavior, _ now: Double, motion: Bool = true, delight: Bool = true) -> PetPresentation {
    m.presentation(now:now,motionAllowed:motion,teaAllowed:true,nightSleepAllowed:true,stretchAllowed:true,delightAllowed:delight)
}
/// One round of work from `start`, lasting `length`, then the tea and back to idle; returns the time she is standing again.
func tlRound(_ m: PetBehavior, from start: Double, length: Double = 200) -> Double {
    m.setWorkStatus("working",activeTaskCount:1,now:start); _ = tlShow(m,start+1)
    m.setBase("round_ended",now:start+length); _ = tlShow(m,start+length+1); m.setBase("idle",now:start+length+30); return start+length+30
}
check("each finished round of real work counts one visitor, a brief one does not") {
    let d=TallyDay(), m=tlKeeper(d); _ = tlRound(m,from:10); _ = tlRound(m,from:400,length:30); _ = tlRound(m,from:600,length:50)
    return m.visitorCount() == 2
}
check("work that is interrupted, fails or waits for the user is no visitor") {
    let d=TallyDay(), m=tlKeeper(d)
    for (i, end) in ["interrupted","failed","needs_input"].enumerated() {
        m.setWorkStatus("working",activeTaskCount:1,now:Double(i)*500+10); m.setBase(end,now:Double(i)*500+300); m.setBase("idle",now:Double(i)*500+400)
    }
    return m.visitorCount() == 0
}
check("the first, the fifth and every tenth visitor are milestones") {
    (1...40).filter(PetLines.isMilestone) == [1,5,10,20,30,40] && PetLines.milestone(1) == "今天第一位参拜客" && PetLines.milestone(5) == "五位了，难得热闹"
        && PetLines.milestone(10) == "十位！要发财了" && PetLines.milestone(30) == "30位！别忘赛钱" && PetLines.milestone(300).count <= 9
}
check("the first visitor of the day makes her light up once she is standing again") {
    let d=TallyDay(), m=tlKeeper(d); let up=tlRound(m,from:10)
    let rest=tlShow(m,up+0.4), wide=tlShow(m,up+0.85), half=tlShow(m,up+1.05), lit=tlShow(m,up+1.85), after=tlShow(m,up+3.2)
    return rest.node == "idle_delight" && rest.artwork == .delight && rest.frame == 0 && wide.frame == 1 && half.frame == 2 && lit.frame == 3
        && lit.caption == "今天第一位参拜客" && after.node == "idle_relaxed" && after.artwork == .standing
}
check("an ordinary visitor gets the stretch, and the fifth the delight again") {
    let d=TallyDay(), m=tlKeeper(d); var t = 10.0, nodes = [String]()
    for _ in 1...5 { let up=tlRound(m,from:t); nodes.append(tlShow(m,up+1.85).node); _ = tlShow(m,up+4); t = up+10 }
    return nodes == ["idle_delight","idle_stretch","idle_stretch","idle_stretch","idle_delight"] && m.visitorCount() == 5
}
check("a short first round still lights her up, though it earns no stretch") {
    let d=TallyDay(), m=tlKeeper(d); let up=tlRound(m,from:10,length:60); return tlShow(m,up+1.85).node == "idle_delight"
}
check("without the delight drawings a milestone round is an ordinary one") {
    let d=TallyDay(), m=tlKeeper(d); _ = tlShow(m,1,delight:false); m.setWorkStatus("working",activeTaskCount:1,now:10); _ = tlShow(m,11,delight:false)
    m.setBase("round_ended",now:210); _ = tlShow(m,211,delight:false); m.setBase("idle",now:240)
    return tlShow(m,241.85,delight:false).node == "idle_stretch" && m.visitorCount() == 1
}
check("work that resumes during the tea forfeits the delight but keeps the count") {
    let d=TallyDay(), m=tlKeeper(d); m.setWorkStatus("working",activeTaskCount:1,now:10); m.setBase("round_ended",now:210)
    m.setWorkStatus("working",activeTaskCount:1,now:220); m.setBase("interrupted",now:230); m.setBase("idle",now:260)
    return tlShow(m,261.85).node == "idle_relaxed" && m.visitorCount() == 1
}
check("a click outranks the delight, and reduced motion keeps her standing with the words") {
    let d=TallyDay(), a=tlKeeper(d); let up=tlRound(a,from:10); _ = tlShow(a,up+1.85); a.click(now:up+2)
    let b=tlKeeper(d); let up2=tlRound(b,from:10); let still=tlShow(b,up2+1.85,motion:false)
    return tlShow(a,up+2.1).node == "react_notice" && still.artwork == .standing && still.frame == 0 && still.caption == "今天第一位参拜客"
}
check("the tally starts over on a new day") {
    let d=TallyDay(), m=tlKeeper(d); _ = tlRound(m,from:10); _ = tlRound(m,from:400); let before=m.visitorCount()
    d.day = 16; let fresh=m.visitorCount(); let up=tlRound(m,from:1000)
    return before == 2 && fresh == 0 && m.visitorCount() == 1 && tlShow(m,up+1.85).node == "idle_delight"
}
check("the host is told every change and can restore the same day's count") {
    let d=TallyDay(), m=tlKeeper(d); var saved = [(Int, Int)](); m.onTally = { saved.append(($0, $1)) }
    _ = tlRound(m,from:10); _ = tlRound(m,from:400)
    let again=tlKeeper(d); again.restoreTally(day:saved.last!.0,visitors:saved.last!.1); let same=again.visitorCount()
    d.day = 16; let stale=tlKeeper(d); stale.restoreTally(day:saved.last!.0,visitors:saved.last!.1)
    return saved.map { $0.1 } == [1,2] && saved.last!.0 == 615 && same == 2 && stale.visitorCount() == 0
}
check("nodding off at night she counts the day's visitors, and on an empty day says the usual") {
    let d=TallyDay(); d.hour = 23
    let busy=tlKeeper(d); _ = tlRound(busy,from:10); _ = tlRound(busy,from:400); _ = tlShow(busy,700); let asleep=tlShow(busy,700+1300), words=tlShow(busy,700+1300.5)
    let empty=tlKeeper(d); _ = tlShow(empty,10); _ = tlShow(empty,1300); let usual=tlShow(empty,1300.5)
    return asleep.node == "night_sleep" && words.caption == "今天来了2位…" && PetLines.nightDoze.contains(usual.caption) && PetLines.nightTally(250).count <= 9
}
check("the delight belongs to the standing family and never drops a bridge") {
    PoseFamily(.delight) == .standing && !DisplayBridge.interrupts(PetPresentation(node:"idle_delight",frame:0,caption:"",wantsAnimation:true,artwork:.delight))
}

// A silent session elsewhere: after her break the observed state is "unknown", not idle.
check("when the break gives way to an unknown state she still stretches") {
    let m=stWorker(200); m.setBase("unknown",now:230); let wide=stShow(m,231.85)
    return wide.node == "idle_stretch" && wide.frame == 3 && stShow(m,234).artwork == .standing
}
check("and still lights up at a milestone visitor") {
    let d=TallyDay(), m=tlKeeper(d); m.setWorkStatus("working",activeTaskCount:1,now:10); _ = tlShow(m,11)
    m.setBase("round_ended",now:210); _ = tlShow(m,211); m.setBase("unknown",now:240)
    return tlShow(m,241.85).node == "idle_delight" && m.visitorCount() == 1
}
check("a stretch in progress is not cut short when the state turns unknown, but is by new work") {
    let a=stWorker(200); a.setBase("idle",now:230); _ = stShow(a,231.85); a.setBase("unknown",now:232)
    let b=stWorker(200); b.setBase("unknown",now:230); _ = stShow(b,231.85); b.setWorkStatus("working",activeTaskCount:1,now:232)
    return stShow(a,232.2).node == "idle_stretch" && stShow(b,232.2).node.hasPrefix("work_")
}
// Her own idle actions must not keep her awake at night.
check("with idle activities on she still falls asleep after twenty undisturbed minutes") {
    var rolls = [0.0, 0.0]; let m=PetBehavior(now:0, randomUnit: { rolls.isEmpty ? 0.99 : rolls.removeFirst() })
    m.clock = { PetClock(hour:23,month:6,day:15) }; m.setBase("idle",now:0)
    var meals = 0; m.onTrace = { kind, detail in if kind == "action_start", detail["action"] == "idle_meal" { meals += 1 } }
    var t = 0.5; var asleepAt: Double?
    while t < 1500 { let p = m.presentation(now:t,nightSleepAllowed:true); if p.node == "night_sleep", asleepAt == nil { asleepAt = t }; t += 0.5 }
    return meals >= 1 && asleepAt != nil && asleepAt! >= 1200 && asleepAt! < 1300
}
check("a click still restarts the twenty minutes") {
    let m=PetBehavior(now:0); m.idleAutonomy=false; m.clock = { PetClock(hour:23,month:6,day:15) }; m.setBase("idle",now:0)
    _ = m.presentation(now:1,nightSleepAllowed:true); m.click(now:900); _ = m.presentation(now:902,nightSleepAllowed:true)
    return m.presentation(now:1300,nightSleepAllowed:true).node != "night_sleep" && m.presentation(now:2200,nightSleepAllowed:true).node == "night_sleep"
}
check("she sweeps by daylight only") {
    func swept(hour: Int) -> Bool {
        let m=PetBehavior(now:0, randomUnit: { 0.999 }, pool: [PoolEntry(action: .sweep, weight: 1.0)])
        m.clock = { PetClock(hour:hour,month:6,day:15) }; m.setBase("idle",now:0)
        var t = 0.5; while t < 300 { if m.presentation(now:t,sweepAllowed:true).node == "idle_sweep" { return true }; t += 0.5 }
        return false
    }
    return swept(hour:10) && swept(hour:18) && !swept(hour:19) && !swept(hour:23) && !swept(hour:5)
}
// The break after work has a form for each season, chosen by chance when the round ends.
func sbWorker(month: Int, roll: Double, allowed: Set<SeasonalBreak> = Set(SeasonalBreak.allCases), remarks: Bool = true) -> PetBehavior {
    let m=PetBehavior(now:0, breakUnit: { roll }); m.idleAutonomy=false; m.remarksEnabled=remarks; m.clock = { PetClock(hour:15,month:month,day:15) }
    m.setWorkStatus("working",activeTaskCount:1,now:0); _ = sbShow(m,1,allowed:allowed); m.setBase("round_ended",now:200); return m
}
func sbShow(_ m: PetBehavior, _ now: Double, motion: Bool = true, allowed: Set<SeasonalBreak> = Set(SeasonalBreak.allCases)) -> PetPresentation {
    m.presentation(now:now,motionAllowed:motion,teaAllowed:true,stretchAllowed:true,seasonalAllowed:allowed)
}
check("every month belongs to exactly one seasonal break") {
    (1...12).allSatisfy { month in SeasonalBreak.allCases.filter { $0.months.contains(month) }.count == 1 }
        && SeasonalBreak.inSeason(PetClock(hour:9,month:4,day:1)) == .dango && SeasonalBreak.inSeason(PetClock(hour:9,month:7,day:1)) == .ice
        && SeasonalBreak.inSeason(PetClock(hour:9,month:11,day:12)) == .potato && SeasonalBreak.inSeason(PetClock(hour:9,month:1,day:1)) == .kotatsu
}
check("a low roll picks the season's break, with its own drawing, node and round-end words") {
    [(4, SeasonalBreak.dango), (7, .ice), (11, .potato), (1, .kotatsu)].allSatisfy { month, kind in
        let p=sbShow(sbWorker(month:month,roll:0.1),201.25)
        return p.node == kind.node && p.artwork == kind.artwork && p.frame == 12 && PetLines.roundEndedSeasonal[kind]!.contains(p.caption)
    }
}
check("a roll above the season's chance is the plain tea with the plain words") {
    [(4, 0.5), (7, 0.6), (11, 0.5), (1, 0.7)].allSatisfy { month, roll in
        let p=sbShow(sbWorker(month:month,roll:roll),201.25)
        return p.node == "tea_break" && p.artwork == .teaBreak && PetLines.events[.roundEnded]!.contains(p.caption)
    } && sbShow(sbWorker(month:11,roll:0.49),201.25).artwork == .breakPotato && sbShow(sbWorker(month:1,roll:0.69),201.25).artwork == .kotatsu
}
check("a season whose drawings are missing never rolls and stays the tea") {
    let p=sbShow(sbWorker(month:11,roll:0.0,allowed:[.kotatsu,.ice]),201.25,allowed:[.kotatsu,.ice]); return p.artwork == .teaBreak
}
check("the pick holds for the whole break and is made again for the next round") {
    var rolls = [0.1, 0.9]; let m=PetBehavior(now:0, breakUnit: { rolls.removeFirst() }); m.idleAutonomy=false; m.clock = { PetClock(hour:15,month:11,day:12) }
    m.setWorkStatus("working",activeTaskCount:1,now:0); _ = sbShow(m,1); m.setBase("round_ended",now:200)
    let a=sbShow(m,201.25), b=sbShow(m,225.05); m.setWorkStatus("working",activeTaskCount:1,now:240); m.setBase("round_ended",now:400)
    return a.artwork == .breakPotato && b.artwork == .breakPotato && sbShow(m,401.25).artwork == .teaBreak && rolls.isEmpty
}
check("clicked over a seasonal snack she answers from the table in its words") {
    [(4, SeasonalBreak.dango), (7, .ice), (11, .potato)].allSatisfy { month, kind in
        let m=sbWorker(month:month,roll:0); _ = sbShow(m,204); m.click(now:205); let p=sbShow(m,205.1); m.click(now:205.3); let q=sbShow(m,205.4)
        return p.artwork == kind.artwork && PetLines.notice[.seasonal(kind)]!.contains(p.caption) && q.artwork == kind.artwork && PetLines.poke[.seasonal(kind)]!.contains(q.caption)
    }
}
check("the stretch after a seasonal break names what she has just finished") {
    [(4, "团子吃完了"), (7, "凉快多了"), (11, "红薯吃完了"), (1, "真不想出被炉")].allSatisfy { month, third in
        let lines = PetLines.stretchLines(after: SeasonalBreak.inSeason(PetClock(hour:9,month:month,day:15)))
        return lines.count == 3 && lines[2] == third && lines[0] == PetLines.stretch[0]
    } && PetLines.stretchLines(after: nil) == PetLines.stretch
}
check("after a seasonal break she stands up and stretches, and after the tea too") {
    let a=sbWorker(month:11,roll:0); _ = sbShow(a,201); a.setBase("idle",now:230)
    let b=sbWorker(month:11,roll:0.9); _ = sbShow(b,201); b.setBase("idle",now:230)
    return sbShow(a,231.85).node == "idle_stretch" && sbShow(b,231.85).node == "idle_stretch"
}
check("reduced motion holds a seasonal break on its first drawing, and every seasonal drawing sits in the table family") {
    let p=sbShow(sbWorker(month:7,roll:0),201.25,motion:false)
    return p.artwork == .breakIce && p.frame == 0 && !p.wantsAnimation && SeasonalBreak.allCases.allSatisfy { PoseFamily($0.artwork) == .table && PetScene.seasonal($0).heldFrameCount == 48 }
}
check("each choice is traced for the behavior log") {
    let m=PetBehavior(now:0, breakUnit: { 0.42 }); m.idleAutonomy=false; m.clock = { PetClock(hour:15,month:11,day:12) }
    var seen = [[String: String]](); m.onTrace = { kind, detail in if kind == "break" { seen.append(detail) } }
    m.setWorkStatus("working",activeTaskCount:1,now:0); _ = sbShow(m,1); m.setBase("round_ended",now:200)
    return seen.count == 1 && seen[0]["season"] == "potato" && seen[0]["picked"] == "potato"
}
// The evening drink: from seven until midnight the first part of the same roll is a flask of sake.
func skWorker(hour: Int, month: Int = 11, roll: Double, allowed: Set<SeasonalBreak> = Set(SeasonalBreak.allCases)) -> PetBehavior {
    let m=PetBehavior(now:0, breakUnit: { roll }); m.idleAutonomy=false; m.remarksEnabled=true; m.clock = { PetClock(hour:hour,month:month,day:15) }
    m.setWorkStatus("working",activeTaskCount:1,now:0); _ = sbShow(m,1,allowed:allowed); m.setBase("round_ended",now:200); return m
}
check("in the evening a low roll is the sake, with its own drawing, node and round-end words") {
    let p=sbShow(skWorker(hour:21,roll:0.39),201.25)
    return p.node == "sake_break" && p.artwork == .breakSake && p.frame == 12 && PetLines.roundEndedSeasonal[.sake]!.contains(p.caption)
        && SeasonalBreak.sake.months.isEmpty && SeasonalBreak.inSeason(PetClock(hour:21,month:11,day:15)) == .potato
}
check("the evening runs from seven until midnight, and outside it the sake never comes up") {
    [19, 21, 23].allSatisfy { sbShow(skWorker(hour:$0,roll:0.0),201.25).artwork == .breakSake }
        && [0, 2, 7, 12, 15, 18].allSatisfy { sbShow(skWorker(hour:$0,roll:0.0),201.25).artwork == .breakPotato }
}
check("past the sake the rest of the roll is stretched over the season's break, then the tea") {
    // 0.4 sake; of the remaining 0.6, autumn's half (0.4 ..< 0.7) is the potato; winter's 0.7 (0.4 ..< 0.82) is the kotatsu.
    sbShow(skWorker(hour:21,roll:0.4),201.25).artwork == .breakPotato && sbShow(skWorker(hour:21,roll:0.69),201.25).artwork == .breakPotato
        && sbShow(skWorker(hour:21,roll:0.71),201.25).artwork == .teaBreak
        && sbShow(skWorker(hour:21,month:1,roll:0.81),201.25).artwork == .kotatsu && sbShow(skWorker(hour:21,month:1,roll:0.83),201.25).artwork == .teaBreak
}
check("without the sake drawings the evening is rolled exactly like the day") {
    let day=sbShow(skWorker(hour:15,roll:0.45,allowed:[.potato]),201.25,allowed:[.potato]), evening=sbShow(skWorker(hour:21,roll:0.45,allowed:[.potato]),201.25,allowed:[.potato])
    return day.artwork == .breakPotato && evening.artwork == .breakPotato
        && sbShow(skWorker(hour:21,roll:0.55,allowed:[.potato]),201.25,allowed:[.potato]).artwork == .teaBreak
}
check("with only the sake drawings the evening still rolls, and the day does not") {
    var rolls = 0; let m=PetBehavior(now:0, breakUnit: { rolls += 1; return 0.1 }); m.idleAutonomy=false; m.clock = { PetClock(hour:15,month:11,day:15) }
    m.setWorkStatus("working",activeTaskCount:1,now:0); _ = sbShow(m,1,allowed:[.sake]); m.setBase("round_ended",now:200)
    return sbShow(m,201.25,allowed:[.sake]).artwork == .teaBreak && rolls == 0
        && sbShow(skWorker(hour:21,roll:0.1,allowed:[.sake]),201.25,allowed:[.sake]).artwork == .breakSake
        && sbShow(skWorker(hour:21,roll:0.5,allowed:[.sake]),201.25,allowed:[.sake]).artwork == .teaBreak
}
check("clicked over her sake she answers from the table in its words, and the stretch names it") {
    let m=skWorker(hour:21,roll:0); _ = sbShow(m,204); m.click(now:205); let p=sbShow(m,205.1); m.click(now:205.3); let q=sbShow(m,205.4)
    return p.artwork == .breakSake && PetLines.notice[.seasonal(.sake)]!.contains(p.caption) && q.artwork == .breakSake && PetLines.poke[.seasonal(.sake)]!.contains(q.caption)
        && PetLines.stretchLines(after: .sake)[2] == "酒也喝完了"
}
check("the evening roll is traced with the season, the evening and the pick") {
    let m=PetBehavior(now:0, breakUnit: { 0.42 }); m.idleAutonomy=false; m.clock = { PetClock(hour:22,month:11,day:12) }
    var seen = [[String: String]](); m.onTrace = { kind, detail in if kind == "break" { seen.append(detail) } }
    m.setWorkStatus("working",activeTaskCount:1,now:0); _ = sbShow(m,1); m.setBase("round_ended",now:200)
    return seen.count == 1 && seen[0]["season"] == "potato" && seen[0]["evening"] == "true" && seen[0]["picked"] == "potato"
}
// The yin-yang orbs: out beside her when the work grows to four tasks or more.
func obWorker(roll: Double = 0.0, tasks: Int = 1, orbs: Bool = true) -> PetBehavior {
    let m=PetBehavior(now:0, orbUnit: { roll }); m.idleAutonomy=false; m.remarksEnabled=true
    m.setBase("idle",now:0); _ = obShow(m,1,orbs:orbs); m.setWorkStatus("working",activeTaskCount:tasks,now:10); return m
}
func obShow(_ m: PetBehavior, _ now: Double, motion: Bool = true, orbs: Bool = true) -> PetPresentation {
    m.presentation(now:now,motionAllowed:motion,availableWorkTiers:[1,2,3,4,5],orbsAllowed:orbs)
}
check("at three tasks nothing floats; growing to four brings the orbs out on a low roll, fading in, with their own line") {
    let m=obWorker(roll:0.49,tasks:3); let before=obShow(m,11)
    m.setWorkStatus("working",activeTaskCount:4,now:200)
    let first=obShow(m,200.25), mid=obShow(m,200.55), full=obShow(m,201.25)
    return before.orbFrame == nil && m.orbsOut && first.artwork == .workEatingTier4 && first.orbFrame == 0 && first.orbAlpha == 0
        && mid.orbFrame == 3 && abs(mid.orbAlpha - 0.6) < 0.001 && full.orbFrame == 10 && full.orbAlpha == 1
        && PetLines.events[.orbs]!.contains(first.caption)
}
check("at four tasks a roll of one half or more leaves them in, with the ordinary line; five tasks always bring them out") {
    let m=obWorker(roll:0.5,tasks:3); _ = obShow(m,11); m.setWorkStatus("working",activeTaskCount:4,now:200)
    let four=obShow(m,200.25); m.setWorkStatus("working",activeTaskCount:5,now:400); let five=obShow(m,400.25)
    return four.orbFrame == nil && PetLines.events[.workGrew]!.contains(four.caption)
        && five.artwork == .workEatingTier5 && five.orbFrame == 0 && PetLines.events[.orbs]!.contains(five.caption)
}
check("they are rolled once, stay while the work holds at four or more, and leave when it eases") {
    var rolls = [0.1, 0.9]; let m=PetBehavior(now:0, orbUnit: { rolls.removeFirst() }); m.idleAutonomy=false
    m.setBase("idle",now:0); _ = obShow(m,1); m.setWorkStatus("working",activeTaskCount:4,now:10); _ = obShow(m,10.25)
    m.setWorkStatus("working",activeTaskCount:5,now:20); let up=obShow(m,20.25)
    m.setWorkStatus("working",activeTaskCount:4,now:30); let down=obShow(m,30.25)
    m.setWorkStatus("working",activeTaskCount:4,now:40); let same=obShow(m,40.25)
    m.setWorkStatus("working",activeTaskCount:3,now:50); let eased=obShow(m,50.25)
    m.setWorkStatus("working",activeTaskCount:4,now:60); let again=obShow(m,60.25)
    return up.orbFrame != nil && down.orbFrame != nil && same.orbFrame != nil && eased.orbFrame == nil && !m.orbsOut
        && again.orbFrame == nil && rolls.isEmpty
}
check("work that starts at five tasks brings them out with their line instead of the work-started one, and they go when the round ends") {
    let m=obWorker(roll:0.99,tasks:5); let p=obShow(m,10.5); m.setBase("round_ended",now:100)
    return p.orbFrame != nil && PetLines.events[.orbs]!.contains(p.caption) && obShow(m,100.5).orbFrame == nil && !m.orbsOut
}
check("without the orb drawings nothing is rolled and nothing floats") {
    var rolls = 0; let m=PetBehavior(now:0, orbUnit: { rolls += 1; return 0 }); m.idleAutonomy=false
    m.setBase("idle",now:0); _ = obShow(m,1,orbs:false); m.setWorkStatus("working",activeTaskCount:5,now:10)
    return obShow(m,10.5,orbs:false).orbFrame == nil && rolls == 0 && !m.orbsOut
}
check("reduced motion shows the orbs whole and still, and their loop wraps after 48 frames") {
    let still=obShow(obWorker(tasks:5),10.5,motion:false)
    let m=obWorker(tasks:5); _ = obShow(m,11); let last=obShow(m,15.75), wrapped=obShow(m,15.85)
    return still.orbFrame == 0 && still.orbAlpha == 1 && last.orbFrame == 47 && wrapped.orbFrame == 0 && PetBehavior.orbLoopFrames == 48
}
check("clicked at the busy table she answers from it and the orbs stay beside her") {
    let m=obWorker(tasks:5); _ = obShow(m,11); m.click(now:12); let p=obShow(m,12.25)
    return p.artwork == .workEatingTier5 && p.orbFrame != nil
}
check("every orb decision is traced") {
    let m=PetBehavior(now:0, orbUnit: { 0.3 }); m.idleAutonomy=false; var seen = [[String: String]](); m.onTrace = { kind, detail in if kind == "orbs" { seen.append(detail) } }
    m.setBase("idle",now:0); _ = obShow(m,1); m.setWorkStatus("working",activeTaskCount:4,now:10); m.setWorkStatus("working",activeTaskCount:2,now:20)
    return seen.count == 2 && seen[0]["tier"] == "4" && seen[0]["roll"] == "0.300" && seen[0]["out"] == "true" && seen[1]["out"] == "false"
}
// The day's fortune: the first click of the day on her standing pose.
func fxKeeper(_ d: TallyDay, roll: Double = 0.0) -> PetBehavior {
    let m=PetBehavior(now:0, fortuneUnit: { roll }); m.idleAutonomy=false; m.clock = { PetClock(hour:d.hour,month:d.month,day:d.day) }
    m.setBase("idle",now:0); _ = fxShow(m,0.1); return m
}
func fxShow(_ m: PetBehavior, _ now: Double, motion: Bool = true, omikuji: Bool = true) -> PetPresentation {
    m.presentation(now:now,motionAllowed:motion,teaAllowed:true,omikujiAllowed:omikuji)
}
check("the fortune weights add up, and the New Year box is kinder") {
    abs(Fortune.weights(newYear:false).reduce(0,+) - 1) < 1e-9 && abs(Fortune.weights(newYear:true).reduce(0,+) - 1) < 1e-9
        && Fortune.weights(newYear:true)[0] > Fortune.weights(newYear:false)[0] && Fortune.weights(newYear:true)[4] < Fortune.weights(newYear:false)[4]
}
check("a roll maps onto the five fortunes in order") {
    Fortune.draw(roll:0.0,newYear:false) == .daikichi && Fortune.draw(roll:0.119,newYear:false) == .daikichi && Fortune.draw(roll:0.12,newYear:false) == .chukichi
        && Fortune.draw(roll:0.5,newYear:false) == .shokichi && Fortune.draw(roll:0.7,newYear:false) == .suekichi && Fortune.draw(roll:0.88,newYear:false) == .kyo
        && Fortune.draw(roll:0.999,newYear:false) == .kyo && Fortune.draw(roll:0.2,newYear:true) == .daikichi
}
check("the first click of the day draws a fortune: she shakes the box, then shows the slip") {
    let d=TallyDay(), m=fxKeeper(d,roll:0.0); m.click(now:10)
    let shake=fxShow(m,10.05), tilt=fxShow(m,10.25), slip=fxShow(m,11.5), last=fxShow(m,12.95), after=fxShow(m,13.3)
    return shake.node == "react_omikuji" && shake.artwork == .omikuji && shake.frame == 1 && shake.caption == PetLines.fortuneShake && tilt.frame == 2
        && slip.frame == 3 && slip.caption == "大吉，运气不错" && last.frame == 3 && after.node == "idle_relaxed" && m.todayFortune() == .daikichi
}
check("the draw cannot be interrupted by more clicks, and the second click of the day is an ordinary one") {
    let d=TallyDay(), m=fxKeeper(d,roll:0.5); m.click(now:10); m.click(now:10.2); m.click(now:10.4)
    let still=fxShow(m,11.5); _ = fxShow(m,13.5); m.click(now:20)
    return still.node == "react_omikuji" && still.caption == PetLines.fortune[.shokichi]![0] && fxShow(m,20.1).node == "react_notice" && m.todayFortune() == .shokichi
}
check("a new day brings a new draw, and the lines of one fortune rotate") {
    let d=TallyDay(), m=fxKeeper(d,roll:0.99); m.click(now:10); let first=fxShow(m,11.5).caption; _ = fxShow(m,14)
    d.day = 16; let none=m.todayFortune(); m.click(now:100); let second=fxShow(m,101.5).caption
    return first == PetLines.fortune[.kyo]![0] && none == nil && second == PetLines.fortune[.kyo]![1] && m.todayFortune() == .kyo
}
check("no fortune is drawn while she works, waits, has her break, has no clock, or lacks the drawings") {
    let d=TallyDay()
    let working=fxKeeper(d); working.setWorkStatus("working",activeTaskCount:1,now:5); working.click(now:10)
    let waiting=fxKeeper(d); waiting.setBase("needs_input",now:5); waiting.click(now:10)
    let tea=fxKeeper(d); tea.setWorkStatus("working",activeTaskCount:1,now:5); tea.setBase("round_ended",now:100); _ = fxShow(tea,101); tea.click(now:102)
    let clockless=PetBehavior(now:0); clockless.idleAutonomy=false; clockless.setBase("idle",now:0); _ = fxShow(clockless,0.1); clockless.click(now:10)
    let bare=fxKeeper(d); _ = fxShow(bare,1,omikuji:false); bare.click(now:10)
    return [working, waiting, tea, clockless].allSatisfy { fxShow($0,10.3).node != "react_omikuji" && fxShow($0,102.2).node != "react_omikuji" }
        && fxShow(bare,10.1,omikuji:false).node == "react_notice" && bare.todayFortune() == nil && tea.todayFortune() == nil
}
check("the host is told the draw and can restore the same day's fortune") {
    let d=TallyDay(), m=fxKeeper(d,roll:0.3); var saved = [(Int, String)](); m.onFortune = { saved.append(($0, $1)) }; m.click(now:10)
    let again=fxKeeper(d); again.restoreFortune(day:saved[0].0,name:saved[0].1); again.click(now:10)
    let kept = again.todayFortune() == .chukichi && fxShow(again,10.1).node == "react_notice"
    d.day = 16; let stale=fxKeeper(d); stale.restoreFortune(day:saved[0].0,name:saved[0].1)
    return saved.count == 1 && saved[0].0 == 615 && saved[0].1 == "chukichi" && kept && stale.todayFortune() == nil
}
check("reduced motion shows the result on the standing pose, and the omikuji sits in the standing family") {
    let d=TallyDay(), m=fxKeeper(d,roll:0.0); m.click(now:10); let p=fxShow(m,10.1,motion:false)
    return p.artwork == .standing && p.frame == 0 && p.caption == "大吉，运气不错" && PoseFamily(.omikuji) == .standing
}
check("on New Year's Day the same roll is luckier") {
    let d=TallyDay(); d.month = 1; d.day = 1; let m=fxKeeper(d,roll:0.2); m.click(now:10); return m.todayFortune() == .daikichi
}
// Trying again: work that restarts soon after a failure.
func rbFailed(roll: Double = 0.0, failures: Int = 1, remarks: Bool = true) -> PetBehavior {
    let m=PetBehavior(now:0, rebattleUnit: { roll }); m.idleAutonomy=false; m.remarksEnabled=remarks
    var t = 0.0
    for _ in 0..<failures { m.setWorkStatus("working",activeTaskCount:1,now:t); _ = rbShow(m,t+1); m.setBase("failed",now:t+100); _ = rbShow(m,t+101); m.setBase("idle",now:t+130); t += 200 }
    return m
}
func rbShow(_ m: PetBehavior, _ now: Double, motion: Bool = true, rebattle: Bool = true) -> PetPresentation {
    m.presentation(now:now,motionAllowed:motion,droopAllowed:true,rebattleAllowed:rebattle)
}
check("work restarting soon after a failure draws the talismans before she sits down") {
    let m=rbFailed(roll:0.1); m.setWorkStatus("working",activeTaskCount:1,now:250)
    let drawn=rbShow(m,250.05), half=rbShow(m,250.25), fanned=rbShow(m,250.85), back=rbShow(m,251.75), seated=rbShow(m,251.9)
    return drawn.node == "work_rebattle" && drawn.artwork == .rebattle && drawn.frame == 1 && half.frame == 2 && fanned.frame == 3
        && PetLines.rebattle.contains(fanned.caption) && back.frame == 1 && seated.node.hasPrefix("work_") && seated.artwork != .rebattle
}
check("after one failure it is a matter of chance, after two in a row it is certain and sterner") {
    let missed=rbFailed(roll:0.7); missed.setWorkStatus("working",activeTaskCount:1,now:250)
    let hit=rbFailed(roll:0.69); hit.setWorkStatus("working",activeTaskCount:1,now:250)
    let twice=rbFailed(roll:0.99,failures:2); twice.setWorkStatus("working",activeTaskCount:1,now:450)
    let p=rbShow(twice,450.85)
    return rbShow(missed,250.85).node.hasPrefix("work_eating") || rbShow(missed,250.85).node.hasPrefix("work_fallback")
        ? rbShow(hit,250.85).node == "work_rebattle" && p.node == "work_rebattle" && PetLines.rebattleSerious.contains(p.caption) : false
}
check("a miss says the ordinary work-started line, a hit replaces it") {
    let missed=rbFailed(roll:0.9); missed.setWorkStatus("working",activeTaskCount:1,now:250)
    return PetLines.events[.workStarted]!.contains(rbShow(missed,250.5).caption)
}
check("only the first restart counts, and only within ten minutes of the failure") {
    let again=rbFailed(roll:0); again.setWorkStatus("working",activeTaskCount:1,now:250); _ = rbShow(again,253)
    again.setBase("idle",now:300); again.setWorkStatus("working",activeTaskCount:1,now:310)
    let late=rbFailed(roll:0); late.setWorkStatus("working",activeTaskCount:1,now:100+601)
    return rbShow(again,310.85).node != "work_rebattle" && rbShow(late,701.85).node != "work_rebattle"
}
check("work the user stopped half way counts like a failure: picking it up again soon is trying again") {
    let m=PetBehavior(now:0, rebattleUnit: { 0.1 }); m.idleAutonomy=false; m.remarksEnabled=true
    m.setWorkStatus("working",activeTaskCount:1,now:0); _ = rbShow(m,1); m.setBase("interrupted",now:100); _ = rbShow(m,101); m.setBase("idle",now:130)
    m.setWorkStatus("working",activeTaskCount:1,now:250); let p=rbShow(m,250.85)
    // Stopped while idle is no setback, and a failure followed by an interruption is two in a row.
    let idle=PetBehavior(now:0, rebattleUnit: { 0.1 }); idle.idleAutonomy=false; idle.setBase("idle",now:0); _ = rbShow(idle,1); idle.setBase("interrupted",now:100); idle.setBase("idle",now:130)
    idle.setWorkStatus("working",activeTaskCount:1,now:250)
    let twice=rbFailed(roll:0.99); twice.setWorkStatus("working",activeTaskCount:1,now:250); _ = rbShow(twice,253); twice.setBase("interrupted",now:300); _ = rbShow(twice,301); twice.setBase("idle",now:330)
    twice.setWorkStatus("working",activeTaskCount:1,now:400); let q=rbShow(twice,400.85)
    return p.node == "work_rebattle" && PetLines.rebattle.contains(p.caption) && rbShow(idle,250.85).node != "work_rebattle"
        && q.node == "work_rebattle" && PetLines.rebattleSerious.contains(q.caption)
}
check("a round that ends properly clears the run of failures") {
    let m=rbFailed(roll:0.99,failures:1); m.setWorkStatus("working",activeTaskCount:1,now:250); m.setBase("round_ended",now:400); m.setBase("idle",now:430)
    m.setWorkStatus("working",activeTaskCount:1,now:500); _ = rbShow(m,501); m.setBase("failed",now:600); m.setBase("idle",now:630)
    m.setWorkStatus("working",activeTaskCount:1,now:650)
    return rbShow(m,650.85).node != "work_rebattle" // one failure again, and the roll of 0.99 misses
}
check("without the talisman drawings, or with no failure before, work starts as usual") {
    let bare=rbFailed(roll:0); _ = rbShow(bare,240,rebattle:false); bare.setWorkStatus("working",activeTaskCount:1,now:250)
    let clean=PetBehavior(now:0, rebattleUnit: { 0 }); clean.idleAutonomy=false; clean.setBase("idle",now:0); _ = rbShow(clean,1); clean.setWorkStatus("working",activeTaskCount:1,now:10)
    return rbShow(bare,250.85,rebattle:false).node != "work_rebattle" && rbShow(clean,10.85).node != "work_rebattle"
}
check("the talismans cannot be clicked away, reduced motion keeps her standing with the words, and every roll is traced") {
    let m=rbFailed(roll:0.2); var seen = [[String: String]](); m.onTrace = { kind, detail in if kind == "rebattle" { seen.append(detail) } }
    m.setWorkStatus("working",activeTaskCount:1,now:250); m.click(now:250.5)
    let held=rbShow(m,250.85), still=rbShow(m,250.85,motion:false)
    return held.node == "work_rebattle" && still.artwork == .standing && PetLines.rebattle.contains(still.caption)
        && seen.count == 1 && seen[0]["streak"] == "1" && seen[0]["picked"] == "true" && PoseFamily(.rebattle) == .standing
}

// Flying back to her corner on her own.
check("sent to her corner she flies there in her own words and lands as after being carried") {
    let m=PetBehavior(now:0); m.idleAutonomy=false; m.setBase("idle",now:0); _ = m.presentation(now:0.1,floatAllowed:true)
    m.beginFlight(now:1); let a=m.presentation(now:1.1,floatAllowed:true), b=m.presentation(now:1.4,floatAllowed:true)
    m.endFlight(now:1.8); let landed=m.presentation(now:1.9,floatAllowed:true)
    m.beginDrag(now:10); let carried=m.presentation(now:10.1,floatAllowed:true)
    return a.node == "fly_home" && a.artwork == .float && a.frame == 1 && b.frame == 2 && PetLines.flight.contains(a.caption)
        && landed.node == "drag_land" && PetLines.landing.contains(landed.caption) && carried.node == "drag_float" && PetLines.drag.contains(carried.caption)
}
check("a flight is treated like a carry by the display bridge and gets an ordinary balloon") {
    let p=PetPresentation(node:"fly_home",frame:1,caption:"回老地方",wantsAnimation:true,artwork:.float)
    return DisplayBridge.interrupts(p) && !DisplayBridge.covers(from:p,to:PetPresentation(node:"tea_break",frame:0,caption:"",wantsAnimation:true,artwork:.teaBreak))
        && p.balloon == .speech
}
// The first guest: Marisa drops in on the tea after work, by chance, once a day.
func gsBreak(roll: Double = 0.1, hour: Int = 15, day: Int = 12, remarks: Bool = true, guest: Bool = true) -> PetBehavior {
    let m=PetBehavior(now:0, breakUnit: { 0.99 }, guestUnit: { roll }); m.idleAutonomy=false; m.remarksEnabled=remarks
    m.clock = { PetClock(hour:hour,month:11,day:day) }
    m.setBase("idle",now:0); _ = gsShow(m,1,guest:guest); m.setWorkStatus("working",activeTaskCount:1,now:10); m.setBase("round_ended",now:100); return m
}
func gsShow(_ m: PetBehavior, _ now: Double, motion: Bool = true, guest: Bool = true) -> PetPresentation {
    m.presentation(now:now,motionAllowed:motion,teaAllowed:true,guestAllowed:guest)
}
check("a low roll when the break begins brings Marisa six seconds in: she flies in, sits, gets her cup poured, sips and flies off in 14 s") {
    let m=gsBreak(); let early=gsShow(m,105.9), first=gsShow(m,106.0), landing=gsShow(m,108.1), landed=gsShow(m,108.35), seated=gsShow(m,110)
    let pouring=gsShow(m,113.0), sipping=gsShow(m,116.5), leaving=gsShow(m,117.75), last=gsShow(m,119.95), after=gsShow(m,120.05)
    return early.guestFrame == nil && first.guestFrame == 1 && first.artwork == .teaBreak && landing.guestFrame == 22 && landed.guestFrame == 24
        && seated.guestFrame == GuestVisit.seated && pouring.guestFrame == GuestVisit.pour
        && sipping.guestFrame == GuestVisit.sip && leaving.guestFrame == 29 && last.guestFrame == GuestVisit.flyOut.upperBound
        && after.guestFrame == nil && after.artwork == .teaBreak && PetBehavior.guestChance == 0.25 && GuestVisit.packageFrames == 53
}
check("the frames that hold the whole scene (seated, pouring, sipping, under the puffs) replace the tea; the flight lies over it") {
    let whole = (0..<GuestVisit.packageFrames).filter(GuestVisit.isWholeScene)
    return whole == [0, 22, 23, 24, 25, 26, 27, 28, 52]
}
check("while she is there the tea scene under her holds its first frame; after she leaves it moves again") {
    let m=gsBreak(); let visiting=(0..<40).map { gsShow(m,106.0 + Double($0) * 0.3).frame }
    let later=(0..<20).map { gsShow(m,121.0 + Double($0) * 0.3).frame }
    return visiting.allSatisfy { $0 == 0 } && Set(later).count > 1
}
check("the two take turns: Reimu notices, Marisa asks, Reimu pours, Marisa approves, Reimu has the last word after she has gone") {
    let m=gsBreak(); var t=106.0; var seen = [(Double, String, String?)]()
    while t < 122 { let s=gsShow(m,t); seen.append((t, s.caption, s.guestLine)); t += 0.1 }
    func at(_ x: Double) -> (String, String?) { let e=seen.min { abs($0.0 - x) < abs($1.0 - x) }!; return (e.1, e.2) }
    let notice=at(109.5), asks=at(111.5), pours=at(113.5), thanks=at(116.0), bye=at(119.0), quiet=at(121.5)
    let lines=[notice.0, asks.1 ?? "", pours.0, thanks.1 ?? "", bye.0]
    let neverBoth = seen.allSatisfy { $0.1.isEmpty || $0.2 == nil }
    return PetLines.guest.contains(notice.0) && notice.1 == nil && asks.0.isEmpty && PetLines.guestAsks.contains(asks.1 ?? "")
        && PetLines.guestPours.contains(pours.0) && pours.1 == nil && thanks.0.isEmpty && PetLines.guestThanks.contains(thanks.1 ?? "")
        && PetLines.guestBye.contains(bye.0) && quiet.0.isEmpty && quiet.1 == nil && neverBoth && lines.allSatisfy { $0.count <= 9 }
}
check("with remarks off nobody speaks, and a seasonal break has no seat for her: no roll at all") {
    let mute=gsBreak(remarks:false); var said = false
    for k in 0..<160 { let s=gsShow(mute,106.0 + Double(k) * 0.1); if !s.caption.isEmpty || s.guestLine != nil { said = true } }
    var rolls = 0
    let m=PetBehavior(now:0, breakUnit: { 0.0 }, guestUnit: { rolls += 1; return 0.0 }); m.idleAutonomy=false; m.clock = { PetClock(hour:15,month:11,day:12) }
    let seasonal = { (t: Double) in m.presentation(now:t,teaAllowed:true,seasonalAllowed:[.potato],guestAllowed:true) }
    m.setBase("idle",now:0); _ = seasonal(1); m.setWorkStatus("working",activeTaskCount:1,now:10); m.setBase("round_ended",now:100)
    let potato=seasonal(108)
    return !said && potato.artwork == .breakPotato && potato.guestFrame == nil && rolls == 0
}
check("a roll at or over the chance, the small hours, a missing drawing or reduced motion mean nobody comes") {
    let miss=gsBreak(roll:0.25), night=gsBreak(hour:23), early=gsBreak(hour:8), bare=gsBreak(guest:false), still=gsBreak()
    return gsShow(miss,108).guestFrame == nil && gsShow(night,108).guestFrame == nil && gsShow(early,108).guestFrame == nil
        && gsShow(bare,108,guest:false).guestFrame == nil && gsShow(still,108,motion:false).guestFrame == nil && gsShow(still,108).guestFrame == nil
}
check("a visit that really happened uses up the day; one dropped under reduced motion does not, and the next day she may come again") {
    var day = 12; var rolls = 0
    let m=PetBehavior(now:0, breakUnit: { 0.99 }, guestUnit: { rolls += 1; return 0.1 }); m.idleAutonomy=false
    m.clock = { PetClock(hour:15,month:11,day:day) }; var saved = [Int](); m.onGuest = { saved.append($0) }
    m.setBase("idle",now:0); _ = gsShow(m,1); m.setWorkStatus("working",activeTaskCount:1,now:10); m.setBase("round_ended",now:100)
    _ = gsShow(m,107,motion:false)
    m.setBase("idle",now:200); m.setWorkStatus("working",activeTaskCount:1,now:300); m.setBase("round_ended",now:400)
    let second=gsShow(m,408)
    m.setBase("idle",now:500); m.setWorkStatus("working",activeTaskCount:1,now:600); m.setBase("round_ended",now:700)
    let third=gsShow(m,708)
    day = 13; m.setBase("idle",now:800); m.setWorkStatus("working",activeTaskCount:1,now:900); m.setBase("round_ended",now:1000)
    let nextDay=gsShow(m,1008)
    return second.guestFrame != nil && third.guestFrame == nil && nextDay.guestFrame != nil && saved == [1112, 1113] && rolls == 3
}
check("a day restored from the preferences counts; the break ending cuts the visit; clicks answer from the tea with her still there") {
    let restored=PetBehavior(now:0, breakUnit: { 0.99 }, guestUnit: { 0.1 }); restored.idleAutonomy=false; restored.clock = { PetClock(hour:15,month:11,day:12) }
    restored.restoreGuest(day:1112); restored.setBase("idle",now:0); _ = gsShow(restored,1)
    restored.setWorkStatus("working",activeTaskCount:1,now:10); restored.setBase("round_ended",now:100)
    let cut=gsBreak(); _ = gsShow(cut,107); cut.setBase("idle",now:107.5); let gone=gsShow(cut,107.6)
    let clicked=gsBreak(); _ = gsShow(clicked,107); clicked.click(now:107.2); let answer=gsShow(clicked,107.3)
    return gsShow(restored,108).guestFrame == nil && gone.guestFrame == nil && answer.artwork == .teaBreak && answer.guestFrame != nil
        && PetLines.notice[.tea]!.contains(answer.caption)
}
check("every guest roll and visit is traced") {
    let m=PetBehavior(now:0, breakUnit: { 0.99 }, guestUnit: { 0.2 }); m.idleAutonomy=false; m.clock = { PetClock(hour:15,month:11,day:12) }
    var seen = [String](); m.onTrace = { kind, detail in if kind.hasPrefix("guest") { seen.append(kind + ":" + (detail["picked"] ?? detail["start"] ?? detail["end"] ?? "")) } }
    m.setBase("idle",now:0); _ = gsShow(m,1); m.setWorkStatus("working",activeTaskCount:1,now:10); m.setBase("round_ended",now:100)
    _ = gsShow(m,106); _ = gsShow(m,121)
    return seen == ["guest:true", "guest_visit:true", "guest_visit:completed"]
}
// Light work, now and then: an interlude at the table instead of the meal.
func wiWork(rolls: [Double] = [0.1, 0.1], hour: Int = 15, tasks: Int = 1, allowed: Bool = true) -> PetBehavior {
    var k = 0
    let m=PetBehavior(now:0, interludeUnit: { defer { k += 1 }; return rolls[min(k, rolls.count - 1)] }); m.remarksEnabled=true
    m.clock = { PetClock(hour:hour,month:11,day:12) }
    m.setBase("idle",now:0); _ = wiShow(m,1,allowed:allowed); m.setWorkStatus("working",activeTaskCount:tasks,now:10); return m
}
func wiShow(_ m: PetBehavior, _ now: Double, motion: Bool = true, allowed: Bool = true) -> PetPresentation {
    m.presentation(now:now,motionAllowed:motion,availableWorkTiers:[1,2,3,4,5],interludeAllowed:allowed)
}
check("90 s into light work a low roll starts an interlude; by day a low second roll writes talismans for 6 s, then the meal again") {
    let m=wiWork(); let before=wiShow(m,99.9), start=wiShow(m,100.0), up=wiShow(m,104), after=wiShow(m,106.1)
    return before.node == "work_eating_task_1" && start.node == "work_talisman" && start.artwork == .workInterlude && start.frame == 1
        && up.frame == 3 && PetLines.interlude[.workTalisman]!.contains(up.caption) && after.node == "work_eating_task_1"
        && PetBehavior.interludeChance == 0.3 && PetBehavior.interludeTiers == 1...3
}
check("a middling second roll counts the offerings and speaks once the coins are out; at night she mostly nods off and wakes with a start") {
    let coins=wiWork(rolls:[0.1, 0.5]); _ = wiShow(coins,100); let shaking=wiShow(coins,100.5), few=wiShow(coins,103)
    let doze=wiWork(rolls:[0.1, 0.1], hour:2); _ = wiShow(doze,100); let nodding=wiShow(doze,101), awake=wiShow(doze,104.5)
    let dayDoze=wiWork(rolls:[0.1, 0.95]), nightCoins=wiWork(rolls:[0.1, 0.95], hour:2)
    return shaking.node == "work_coins" && [4, 5].contains(shaking.frame) && shaking.caption.isEmpty
        && few.frame == 6 && PetLines.interlude[.workCoins]!.contains(few.caption)
        && nodding.node == "work_doze" && nodding.frame == 7 && nodding.caption == PetLines.dozing
        && awake.frame == 9 && PetLines.interlude[.workDoze]!.contains(awake.caption)
        && wiShow(dayDoze,100).node == "work_doze" && wiShow(nightCoins,100).node == "work_coins"
}
check("a miss rolls again a minute later; after an interlude the next waits four minutes") {
    var seen = 0
    let miss=wiWork(rolls:[0.5]); miss.onTrace = { kind, _ in if kind == "work_interlude" { seen += 1 } }
    _ = wiShow(miss,100); _ = wiShow(miss,130); let early=seen; _ = wiShow(miss,160.0)
    let m=wiWork(); _ = wiShow(m,100); _ = wiShow(m,106.1)
    return early == 1 && seen == 2 && wiShow(miss,161).node == "work_eating_task_1"
        && wiShow(m,339).node == "work_eating_task_1" && wiShow(m,340).node == "work_talisman"
}
check("four or more tasks, no drawings, reduced motion or her autonomy off mean no interlude") {
    let busy=wiWork(tasks:4), bare=wiWork(allowed:false), still=wiWork(), off=wiWork(); off.idleAutonomy=false
    return wiShow(busy,100).node == "work_eating_task_4" && wiShow(bare,100,allowed:false).node == "work_eating_task_1"
        && wiShow(still,100,motion:false).node == "work_eating_task_1" && wiShow(off,100).node == "work_eating_task_1"
}
check("the work ending, the drawings going or motion being reduced cuts an interlude; a click outranks it") {
    var ends = [String]()
    let over=wiWork(); over.onTrace = { kind, detail in if kind == "action_end" { ends.append(detail["reason"] ?? "") } }
    _ = wiShow(over,100); over.setBase("round_ended",now:101); let gone=wiShow(over,101.1)
    let hidden=wiWork(); _ = wiShow(hidden,100); let unseen=wiShow(hidden,101,allowed:false)
    let calmed=wiWork(); _ = wiShow(calmed,100); let held=wiShow(calmed,101,motion:false)
    let clicked=wiWork(); _ = wiShow(clicked,100); clicked.click(now:101); let answer=wiShow(clicked,101.1)
    return !gone.node.hasPrefix("work_t") && ends.contains("work_over") && unseen.node == "work_eating_task_1"
        && held.node == "work_eating_task_1" && answer.node.hasPrefix("react_")
}
check("an interlude is its own pose family, so the meal and the interlude change under the smoke") {
    let m=wiWork(); let meal=wiShow(m,99), interlude=wiShow(m,100)
    return DisplayBridge.covers(from: meal, to: interlude) && DisplayBridge.covers(from: interlude, to: meal)
        && PoseFamily(.workInterlude) == .desk
}
// One table for every chance outside the idle pool; the day's slip leans on the pleasant surprises.
check("the chance table: pleasant surprises follow the slip, setbacks and the orbs do not, and nothing becomes certain") {
    let g = PetBehavior.guestChance
    return abs(Chance.guest.probability(g, fortune: .daikichi) - 0.35) < 1e-9 && abs(Chance.guest.probability(g, fortune: .kyo) - 0.175) < 1e-9
        && Chance.guest.probability(g, fortune: nil) == g && Chance.guest.probability(g, fortune: .shokichi) == g
        && Chance.orbs.probability(PetBehavior.orbChance, fortune: .daikichi) == PetBehavior.orbChance
        && Chance.rebattle.probability(PetBehavior.rebattleChance, fortune: .kyo) == PetBehavior.rebattleChance
        && Chance.season.probability(SeasonalBreak.kotatsu.chance, fortune: .daikichi) == 0.95
        && abs(Chance.sake.probability(SeasonalBreak.sake.chance, fortune: .chukichi) - 0.48) < 1e-9
        && Chance.allCases.filter(\.followsLuck) == [.season, .sake, .guest]
}
func chKeeper(_ fortune: String?, breakRoll: Double = 0.99, guestRoll: Double = 0.99, orbRoll: Double = 0.99, hour: Int = 15) -> PetBehavior {
    let m=PetBehavior(now:0, breakUnit: { breakRoll }, orbUnit: { orbRoll }, guestUnit: { guestRoll }); m.idleAutonomy=false
    m.clock = { PetClock(hour:hour,month:11,day:12) }
    if let fortune { m.restoreFortune(day:1112, name:fortune) }
    m.setBase("idle",now:0); _ = chShow(m,1); m.setWorkStatus("working",activeTaskCount:1,now:10); return m
}
func chShow(_ m: PetBehavior, _ now: Double) -> PetPresentation {
    m.presentation(now:now,availableWorkTiers:[1,2,3,4,5],teaAllowed:true,seasonalAllowed:[.potato],orbsAllowed:true,guestAllowed:true)
}
check("on a 大吉 day a guest roll of 0.3 brings Marisa, on an ordinary day it does not; yesterday's slip counts for nothing") {
    let lucky=chKeeper("daikichi", guestRoll:0.3); lucky.setBase("round_ended",now:100)
    let plain=chKeeper(nil, guestRoll:0.3); plain.setBase("round_ended",now:100)
    let stale=PetBehavior(now:0, breakUnit: { 0.99 }, guestUnit: { 0.3 }); stale.idleAutonomy=false; stale.clock = { PetClock(hour:15,month:11,day:12) }
    stale.restoreFortune(day:1111, name:"daikichi"); stale.setBase("idle",now:0); _ = chShow(stale,1); stale.setWorkStatus("working",activeTaskCount:1,now:10); stale.setBase("round_ended",now:100)
    return chShow(lucky,108).guestFrame != nil && chShow(plain,108).guestFrame == nil && chShow(stale,108).guestFrame == nil
}
check("on a 凶 day the autumn potato needs a lower roll; the orbs' half chance is the same on any day") {
    let unlucky=chKeeper("kyo", breakRoll:0.4); unlucky.setBase("round_ended",now:100)
    let plain=chKeeper(nil, breakRoll:0.4); plain.setBase("round_ended",now:100)
    let lucky=chKeeper("daikichi", orbRoll:0.6); lucky.setWorkStatus("working",activeTaskCount:4,now:20)
    return chShow(unlucky,101).artwork == .teaBreak && chShow(plain,101).artwork == .breakPotato && chShow(lucky,20.5).orbFrame == nil
}
check("the break, orbs and guest traces carry the probability the roll was held against and the day's luck (a tea break, so the guest is rolled)") {
    let m=chKeeper("chukichi", breakRoll:0.7, guestRoll:0.5, orbRoll:0.5); var seen = [String: [String: String]]()
    m.onTrace = { kind, detail in if ["break", "orbs", "guest"].contains(kind) { seen[kind] = detail } }
    m.setWorkStatus("working",activeTaskCount:4,now:20); m.setBase("round_ended",now:100)
    return seen["break"]?["p_season"] == "0.600" && seen["break"]?["luck"] == "chukichi" && seen["break"]?["p_sake"] == "-"
        && seen["orbs"]?["p"] == "0.500" && seen["guest"]?["p"] == "0.300" && seen["guest"]?["luck"] == "chukichi"
}
// Standing up after a long sitting in the small hours.
func suWorker(hour: Int, roll: Double, yawn: Bool = true, remarks: Bool = true) -> PetBehavior {
    let m=PetBehavior(now:0, standUpUnit: { roll }); m.idleAutonomy=false; m.remarksEnabled=remarks; m.clock = { PetClock(hour:hour,month:11,day:12) }
    m.setWorkStatus("working",activeTaskCount:1,now:0); _ = suShow(m,1,yawn:yawn); m.setBase("round_ended",now:200); _ = suShow(m,201,yawn:yawn)
    m.setBase("idle",now:230); return m
}
func suShow(_ m: PetBehavior, _ now: Double, motion: Bool = true, yawn: Bool = true) -> PetPresentation {
    m.presentation(now:now,motionAllowed:motion,teaAllowed:true,yawnAllowed:yawn,stretchAllowed:true)
}
check("in the small hours a low roll makes the stand-up a yawn that waits out the bridge on the standing still, with a sleepy line") {
    let m=suWorker(hour:2, roll:0.3); let rest=suShow(m,230.4), mouth=suShow(m,232.0), done=suShow(m,233.1)
    return rest.node == "idle_sleepy_yawn" && rest.artwork == .yawn && rest.frame == 0 && mouth.frame == 3
        && PetLines.sleepyStandUp.contains(rest.caption) && done.node == "idle_relaxed" && PetBehavior.sleepyStandUpChance == 0.5
}
check("a high roll at night, any hour of the day, or no yawn drawing keeps the stretch; a day stand-up rolls nothing") {
    var rolls = 0; let day=PetBehavior(now:0, standUpUnit: { rolls += 1; return 0 }); day.idleAutonomy=false; day.clock = { PetClock(hour:15,month:11,day:12) }
    day.setWorkStatus("working",activeTaskCount:1,now:0); _ = suShow(day,1); day.setBase("round_ended",now:200); _ = suShow(day,201); day.setBase("idle",now:230)
    return suShow(suWorker(hour:2, roll:0.5),230.4).node == "idle_stretch" && suShow(day,230.4).node == "idle_stretch" && rolls == 0
        && suShow(suWorker(hour:2, roll:0.1, yawn:false),230.4,yawn:false).node == "idle_stretch"
}
check("the sleepy yawn gives way to work and to any click, holds the standing still under reduced motion, and is traced") {
    let m=suWorker(hour:2, roll:0.2); var seen = [[String: String]](); m.onTrace = { kind, detail in if kind == "stand_up" { seen.append(detail) } }
    let worked=suWorker(hour:2, roll:0.2); worked.setWorkStatus("working",activeTaskCount:1,now:231)
    let clicked=suWorker(hour:2, roll:0.2); clicked.click(now:231)
    let still=suShow(suWorker(hour:2, roll:0.2),231.5,motion:false)
    let traced=PetBehavior(now:0, standUpUnit: { 0.2 }); traced.idleAutonomy=false; traced.clock = { PetClock(hour:2,month:11,day:12) }
    traced.onTrace = { kind, detail in if kind == "stand_up" { seen.append(detail) } }
    traced.setWorkStatus("working",activeTaskCount:1,now:0); _ = suShow(traced,1); traced.setBase("round_ended",now:200); _ = suShow(traced,201); traced.setBase("idle",now:230)
    return suShow(worked,231.1).node != "idle_sleepy_yawn" && suShow(clicked,231.1).node == "react_notice" && still.artwork == .standing
        && seen.count == 1 && seen[0]["picked"] == "yawn" && seen[0]["p"] == "0.500" && PetBehavior.selfStarted.contains(.sleepyYawn) && m.action == .sleepyYawn
}
// Nobody drew today's slip: she draws her own when she stands up after work.
func soWorker(roll: Double = 0.0, hour: Int = 15, drawn: String? = nil, omikuji: Bool = true, visitors: Int = 3) -> PetBehavior {
    let m=PetBehavior(now:0, fortuneUnit: { roll }, standUpUnit: { 0.99 }); m.idleAutonomy=false; m.remarksEnabled=true
    m.clock = { PetClock(hour:hour,month:11,day:12) }; m.restoreTally(day:1112, visitors:visitors)
    if let drawn { m.restoreFortune(day:1112, name:drawn) }
    m.setWorkStatus("working",activeTaskCount:1,now:0); _ = soShow(m,1,omikuji:omikuji); m.setBase("round_ended",now:200); _ = soShow(m,201,omikuji:omikuji)
    m.setBase("idle",now:230); return m
}
func soShow(_ m: PetBehavior, _ now: Double, motion: Bool = true, omikuji: Bool = true) -> PetPresentation {
    m.presentation(now:now,motionAllowed:motion,teaAllowed:true,yawnAllowed:true,stretchAllowed:true,delightAllowed:true,omikujiAllowed:omikuji)
}
check("with no slip drawn today she draws her own on standing up: still for the bridge, shaking with her own words, then the result") {
    let m=soWorker(roll:0.0)
    let rest=soShow(m,230.4), shake=soShow(m,231.0), slip=soShow(m,233.0), done=soShow(m,234.1)
    return rest.node == "idle_self_omikuji" && rest.artwork == .omikuji && rest.frame == 0 && shake.frame == 2
        && rest.caption == PetLines.fortuneSelf && shake.caption == PetLines.fortuneSelf
        && slip.frame == 3 && PetLines.fortune[.daikichi]!.contains(slip.caption)
        && m.todayFortune() == .daikichi && done.node == "idle_relaxed"
}
check("a slip already drawn today, no omikuji drawings, or a milestone visitor keep the ordinary stand-up") {
    let drawn=soWorker(drawn:"kyo"), bare=soWorker(omikuji:false)
    let first=soWorker(visitors:0)  // this round is the day's first visitor: the delight comes first
    return soShow(drawn,230.4).node == "idle_stretch" && soShow(bare,230.4,omikuji:false).node == "idle_stretch"
        && soShow(first,230.4).node != "idle_self_omikuji"
}
check("the self-drawn slip leans on the next break's chances, is traced as her own and leaves at once when work comes") {
    let m=soWorker(roll:0.0); var seen = [[String: String]](); m.onTrace = { kind, detail in if kind == "fortune" { seen.append(detail) } }
    let other=soWorker(roll:0.99); other.setWorkStatus("working",activeTaskCount:1,now:231)
    let traced=PetBehavior(now:0, fortuneUnit: { 0.5 }); traced.idleAutonomy=false; traced.clock = { PetClock(hour:15,month:11,day:12) }; traced.restoreTally(day:1112, visitors:3)
    traced.onTrace = { kind, detail in if kind == "fortune" { seen.append(detail) } }
    traced.setWorkStatus("working",activeTaskCount:1,now:0); _ = soShow(traced,1); traced.setBase("round_ended",now:200); _ = soShow(traced,201); traced.setBase("idle",now:230)
    return m.todayFortune() == .daikichi && Chance.luck(m.todayFortune()) == 1.4 && soShow(other,231.1).node != "idle_self_omikuji"
        && other.todayFortune() == .kyo && seen.count == 1 && seen[0]["by"] == "self" && seen[0]["fortune"] == "shokichi"
}
// Work that starts between 23:00 and 07:59 gets its own grumble.
check("in the small hours the work-started remark comes from the night set, by day from the usual one, each on its own rotation") {
    func started(_ hour: Int, _ m: PetBehavior? = nil) -> (PetBehavior, String) {
        let b = m ?? { let x=PetBehavior(now:0); x.idleAutonomy=false; x.remarksEnabled=true; x.setBase("idle",now:0); return x }()
        b.clock = { PetClock(hour:hour,month:11,day:12) }
        let t = Double(b === m ? 1000 : 10)
        b.setWorkStatus("working",activeTaskCount:1,now:t); return (b, b.presentation(now:t+0.1,availableWorkTiers:[1,2,3,4,5]).caption)
    }
    let (m, night) = started(2); m.setBase("idle",now:500); let (_, day) = started(15, m)
    return night == PetLines.workStartedNight[0] && day == PetLines.events[.workStarted]![1] && started(7).1 == PetLines.workStartedNight[0]
        && started(8).1 == PetLines.events[.workStarted]![0] && PetLines.workStartedNight.allSatisfy { $0.count <= 9 }
}
check("the menu can tell whether Marisa came today; a new day forgets it") {
    var day = 12
    let m=PetBehavior(now:0, breakUnit: { 0.99 }, guestUnit: { 0.1 }); m.idleAutonomy=false; m.clock = { PetClock(hour:15,month:11,day:day) }
    m.setBase("idle",now:0); _ = gsShow(m,1); let before = m.guestCameToday()
    m.setWorkStatus("working",activeTaskCount:1,now:10); m.setBase("round_ended",now:100); _ = gsShow(m,106.5)
    let after = m.guestCameToday(); day = 13
    return !before && after && !m.guestCameToday()
}
// MacOps news: she tells the user, and never changes the scene for it.
check("a MacOps warning while she stands idle brings out the gohei, and the words outlast it") {
    let m=PetBehavior(now:0); m.idleAutonomy=false; m.setBase("idle",now:0); _ = m.presentation(now:0.5,goheiAllowed:true)
    m.alert("额度快用完了！", level:1, now:1)
    let a=m.presentation(now:1.6,goheiAllowed:true), b=m.presentation(now:5,goheiAllowed:true), c=m.presentation(now:9.5,goheiAllowed:true)
    return a.node == "react_gohei" && a.artwork == .gohei && a.caption == "额度快用完了！" && a.balloon == .shout
        && b.node == "idle_relaxed" && b.caption == "额度快用完了！" && c.caption.isEmpty
}
check("a MacOps warning while she eats at work is said over the bowl") {
    let m=eatingAt(3); m.alert("磁盘快满了！", level:1, now:1)
    let p=m.presentation(now:2,availableWorkTiers:all,goheiAllowed:true)
    return p.node == "work_eating_task_3" && p.artwork == .workEatingTier3 && p.caption == "磁盘快满了！"
}
check("MacOps information is a short plain line, even with the work remarks switched off") {
    let m=PetBehavior(now:0); m.idleAutonomy=false; m.remarksEnabled=false; m.setBase("idle",now:0); _ = m.presentation(now:0.5,goheiAllowed:true)
    m.alert("有条新消息", level:0, now:1)
    let p=m.presentation(now:2,goheiAllowed:true)
    return p.node == "idle_relaxed" && p.caption == "有条新消息" && p.balloon == .speech && m.presentation(now:6.5,goheiAllowed:true).caption.isEmpty
}
check("a MacOps warning wakes her from night sleep; information lets her sleep") {
    let m=PetBehavior(now:0); m.idleAutonomy=false; m.clock = { PetClock(hour:2,month:6,day:15) }; m.setBase("idle",now:0)
    var t = 0.5; while t < 1300 { _ = m.presentation(now:t,nightSleepAllowed:true); t += 1 }
    let asleep = m.presentation(now:1300,nightSleepAllowed:true).node == "night_sleep"
    m.alert("有条新消息", level:0, now:1301); let still = m.presentation(now:1302,nightSleepAllowed:true).node == "night_sleep"
    m.alert("额度见底了！", level:2, now:1303); let woke = m.presentation(now:1303.5,nightSleepAllowed:true)
    return asleep && still && woke.node == "night_wake" && woke.caption == "额度见底了！"
}
check("MacOps lines and batches fit the balloon") {
    PetLines.macops.values.joined().allSatisfy { $0.count <= 9 } && PetLines.macops.count == 4 && PetLines.macops["session_emergency"]?[1] == "这步做完就收尾！"
        && PetLines.macopsBatch(3, critical: true) == "3条提醒，有急的！" && PetLines.macopsBatch(12, critical: false) == "攒了好多提醒！"
}
// Dot's messages: announced in her words, like MacOps news, under their own trace.
check("Dot's lines and batches fit the balloon") {
    PetLines.dot.count == 3 && PetLines.dot.allSatisfy { $0.count <= 9 }
        && [2, 9, 10, 42].allSatisfy { PetLines.dotBatch($0, critical: false).count <= 9 && PetLines.dotBatch($0, critical: true).count <= 9 }
        && PetLines.dotBatch(3, critical: false) == "Dot留了3条话" && PetLines.dotBatch(12, critical: true) == "一堆话，有急的！"
}
check("a message from Dot is said over the bowl without changing the scene, and is traced as dot_alert") {
    let m=eatingAt(3); var traced=[String]()
    m.onTrace = { kind, detail in if kind.hasSuffix("_alert") { traced.append(kind + ":" + (detail["shown"] ?? "")) } }
    m.alert(PetLines.dot[0], level:0, now:1, source:"dot")
    let p=m.presentation(now:2,availableWorkTiers:all,goheiAllowed:true)
    m.alert("磁盘快满了！", level:1, now:20)
    return p.node == "work_eating_task_3" && p.artwork == .workEatingTier3 && p.caption == "Dot捎话来了" && traced == ["dot_alert:remark", "macops_alert:remark"]
}
check("an ordinary message from Dot lets her sleep; an urgent one wakes her") {
    let m=PetBehavior(now:0); m.idleAutonomy=false; m.clock = { PetClock(hour:2,month:6,day:15) }; m.setBase("idle",now:0)
    var t = 0.5; while t < 1300 { _ = m.presentation(now:t,nightSleepAllowed:true); t += 1 }
    m.alert(PetLines.dot[0], level:0, now:1301, source:"dot"); let still = m.presentation(now:1302,nightSleepAllowed:true).node == "night_sleep"
    m.alert(PetLines.dot[2], level:2, now:1303, source:"dot"); let woke = m.presentation(now:1303.5,nightSleepAllowed:true)
    return still && woke.node == "night_wake" && woke.caption == "Dot说有急事！"
}
check("a standing notice fills the silence until it is cleared, and never changes the scene") {
    let m=PetBehavior(now:0); m.idleAutonomy=false; m.remarksEnabled=true; m.setBase("idle",now:0); _ = m.presentation(now:0.5,goheiAllowed:true)
    m.alert(PetLines.dot[0], level:0, now:1, source:"dot"); m.standingNotice = PetLines.dot[0]
    let said=m.presentation(now:2,goheiAllowed:true), later=m.presentation(now:600,goheiAllowed:true)
    m.click(now:601); let poked=m.presentation(now:601.2,goheiAllowed:true), after=m.presentation(now:640,goheiAllowed:true)
    m.standingNotice = nil; let gone=m.presentation(now:641,goheiAllowed:true)
    return said.caption == "Dot捎话来了" && later.caption == "Dot捎话来了" && later.node == said.node && later.artwork == said.artwork
        && !poked.caption.isEmpty && poked.caption != "Dot捎话来了" && after.caption == "Dot捎话来了" && gone.caption.isEmpty
}
check("a standing notice waits while she eats and says something else, and while she sleeps") {
    let m=eatingAt(3); m.standingNotice = "Dot留了2条话"
    let quiet=m.presentation(now:2,availableWorkTiers:all); m.alert("磁盘快满了！", level:1, now:3)
    let other=m.presentation(now:4,availableWorkTiers:all), back=m.presentation(now:20,availableWorkTiers:all)
    let s=PetBehavior(now:0); s.idleAutonomy=false; s.clock = { PetClock(hour:2,month:6,day:15) }; s.setBase("idle",now:0)
    var t = 0.5; while t < 1300 { _ = s.presentation(now:t,nightSleepAllowed:true); t += 1 }
    s.standingNotice = PetLines.dot[0]; let asleep = s.presentation(now:1302,nightSleepAllowed:true)
    return quiet.node == "work_eating_task_3" && quiet.caption == "Dot留了2条话" && other.caption == "磁盘快满了！" && back.caption == "Dot留了2条话"
        && asleep.node == "night_sleep" && asleep.caption != PetLines.dot[0]
}
print("Dialogue, remark, balloon, tea, yawn, bridge, waiting, droop, night sleep, gohei, float, sweep, sitting, stretch, wait reminder, occasion, kotatsu and tally checks passed; total \(checks.count)")
print(String(data:try JSONSerialization.data(withJSONObject:["status":"pass","count":checks.count,"checks":checks],options:[.prettyPrinted,.sortedKeys]),encoding:.utf8)!)
