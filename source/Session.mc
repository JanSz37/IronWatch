import Toybox.Application;
import Toybox.Lang;

//! BOTH is a normal set. A one-handed set starts with RIGHT and continues with LEFT.
enum Hand { BOTH, RIGHT, LEFT }

//! One set. Times are epoch seconds, endedAt is null while the set is running.
//! In a one-handed set reps and detected belong to the right hand.
class WorkSet {
    var exercise as Number;
    var steps as Number;
    var reps as Number = 0;
    var detected as Number? = null;
    var startedAt as Number;
    var endedAt as Number? = null;
    var hand as Number = BOTH;
    var left as Number? = null;
    var detectedLeft as Number? = null;
    //! Start of the current hand, for the clock on the screen. Not stored.
    var partStartedAt as Number;

    function initialize(exercise_ as Number, steps_ as Number, startedAt_ as Number) {
        exercise = exercise_;
        steps = steps_;
        startedAt = startedAt_;
        partStartedAt = startedAt_;
    }

    function totalReps() as Number {
        var l = left;
        return l == null ? reps : reps + l;
    }

    //! Reps of the hand that is working or being corrected.
    function currentReps() as Number {
        var l = left;
        return hand == LEFT && l != null ? l : reps;
    }

    function setCurrentReps(value as Number) as Void {
        if (hand == LEFT) { left = value; } else { reps = value; }
    }

    //! Reading and result of the hand that wears the watch: [detected or null, corrected].
    function reading() as [Number?, Number] {
        var l = left;
        return detectedLeft != null && l != null ? [detectedLeft, l] : [detected, reps];
    }

    function pack() as Array<Number?> {
        var packed = [exercise, steps, reps, detected, startedAt, endedAt] as Array<Number?>;
        if (hand != BOTH) { packed.addAll([hand, left, detectedLeft] as Array<Number?>); }
        return packed;
    }

    static function unpack(a as Array<Number?>) as WorkSet {
        var s = new WorkSet(a[0] as Number, a[1] as Number, a[4] as Number);
        s.reps = a[2] as Number;
        s.detected = a[3];
        s.endedAt = a[5];
        if (a.size() > 6) {
            s.hand = a[6] as Number;
            s.left = a[7];
            s.detectedLeft = a[8];
        }
        return s;
    }
}

module Sets {
    //! More weight wins, then more reps.
    function isBetter(a as WorkSet, b as WorkSet) as Boolean {
        return a.steps > b.steps || (a.steps == b.steps && a.totalReps() > b.totalReps());
    }

    //! Expects at least one set.
    function best(sets as Array<WorkSet>) as WorkSet {
        var top = sets[0];
        for (var i = 1; i < sets.size(); i++) {
            if (isBetter(sets[i], top)) { top = sets[i]; }
        }
        return top;
    }
}

//! One training session with its own copy of the plan. Set order is the position in sets, from 1.
class Session {
    var id as Number;
    var name as String = "";
    var exerciseIds as Array<String> = [] as Array<String>;
    var exerciseNames as Array<String> = [] as Array<String>;
    var startSteps as Array<Number> = [] as Array<Number>;
    var weights as Array<Number> = [] as Array<Number>;
    var oneHanded as Array<Boolean> = [] as Array<Boolean>;
    //! Exercises from this position on are extra ones.
    var extraFrom as Number = 0;
    //! Position of the exercise that is replaced by this one, or its own position.
    var slots as Array<Number> = [] as Array<Number>;
    //! True when start weights were already taken from history.
    var hinted as Boolean = false;
    var current as Number = 0;
    var sets as Array<WorkSet> = [] as Array<WorkSet>;
    var draft as WorkSet? = null;
    var savedAt as Number = 0;
    //! Left out of every comparison, for example after a workout on other machines.
    var isSkipped as Boolean = false;

    function initialize(id_ as Number) {
        id = id_;
    }

    //! Expects a plan that passed Plan.problem().
    static function fromPlan(id as Number, plan as Dictionary) as Session {
        var s = new Session(id);
        s.name = plan["name"] as String;
        var exercises = Plan.exercisesOf(plan);
        s.extraFrom = (plan["exercises"] as Array).size();
        for (var i = 0; i < exercises.size(); i++) {
            var steps = Plan.toSteps(exercises[i]["startKg"] as Object?) as Number;
            s.exerciseIds.add(exercises[i]["id"] as String);
            s.exerciseNames.add(exercises[i]["name"] as String);
            s.startSteps.add(steps);
            s.weights.add(steps);
            s.oneHanded.add(exercises[i]["oneHanded"] as Boolean? == true);
            var insteadOf = exercises[i]["insteadOf"] as String?;
            s.slots.add(insteadOf == null ? i : s.exerciseIds.indexOf(insteadOf));
        }
        return s;
    }

    //! Adds one more extra exercise at the end, so positions used by saved sets do not change.
    function addExercise(from as Session, position as Number) as Void {
        var slot = from.slots[position];
        var replaced = slot == position ? -1 : exerciseIds.indexOf(from.exerciseIds[slot]);
        slots.add(replaced < 0 ? exerciseIds.size() : replaced);
        exerciseIds.add(from.exerciseIds[position]);
        exerciseNames.add(from.exerciseNames[position]);
        startSteps.add(from.startSteps[position]);
        weights.add(from.startSteps[position]);
        oneHanded.add(from.oneHanded[position]);
    }

    function isEmpty() as Boolean {
        return sets.size() == 0 && draft == null;
    }

    function samePlan(other as Session) as Boolean {
        return [name, exerciseIds, exerciseNames, startSteps, slots].toString()
            .equals([other.name, other.exerciseIds, other.exerciseNames, other.startSteps, other.slots].toString());
    }

    //! Order numbers of sets saved for one exercise, oldest first.
    function ordersFor(exercise as Number) as Array<Number> {
        var orders = [] as Array<Number>;
        for (var i = 0; i < sets.size(); i++) {
            if (sets[i].exercise == exercise) { orders.add(i + 1); }
        }
        return orders;
    }

    //! One-handed and normal sets are kept apart, because their weights cannot be compared.
    function setsOf(exerciseId as String, isOneHanded as Boolean) as Array<WorkSet> {
        var result = [] as Array<WorkSet>;
        var exercise = exerciseIds.indexOf(exerciseId);
        for (var i = 0; i < sets.size(); i++) {
            if (sets[i].exercise == exercise && (sets[i].hand != BOTH) == isOneHanded) { result.add(sets[i]); }
        }
        return result;
    }

    //! Exercises with at least one saved set, in plan order.
    function trained() as Array<Number> {
        var result = [] as Array<Number>;
        for (var i = 0; i < exerciseIds.size(); i++) {
            if (ordersFor(i).size() > 0) { result.add(i); }
        }
        return result;
    }

    //! True when this exercise, or one done instead of it, has a saved set.
    function isCovered(exercise as Number) as Boolean {
        for (var i = 0; i < sets.size(); i++) {
            if (slots[sets[i].exercise] == slots[exercise]) { return true; }
        }
        return false;
    }

    //! Sum of weight times reps, in kg.
    function volume() as Number {
        var quarters = 0;
        for (var i = 0; i < sets.size(); i++) { quarters += sets[i].steps * sets[i].totalReps(); }
        return (quarters + 2) / 4;
    }

    function totalReps() as Number {
        var reps = 0;
        for (var i = 0; i < sets.size(); i++) { reps += sets[i].totalReps(); }
        return reps;
    }

    //! Time from the first start to the last stop.
    function minutes() as Number {
        if (sets.size() == 0) { return 0; }
        return ((sets[sets.size() - 1].endedAt as Number) - sets[0].startedAt + 30) / 60;
    }

    function pack() as Dictionary<Application.Storage.KeyType, Application.Storage.ValueType> {
        var packed = [] as Array<Application.Storage.ValueType>;
        for (var i = 0; i < sets.size(); i++) {
            packed.add(sets[i].pack() as Application.Storage.ValueType);
        }
        var d = draft;
        return {
            "v" => 2, "id" => id, "name" => name,
            "ids" => exerciseIds, "names" => exerciseNames, "start" => startSteps,
            "weights" => weights, "oneHanded" => oneHanded,
            "extraFrom" => extraFrom, "slots" => slots, "hinted" => hinted, "current" => current, "sets" => packed,
            "draft" => d == null ? null : d.pack(), "savedAt" => savedAt, "skipped" => isSkipped
        } as Dictionary<Application.Storage.KeyType, Application.Storage.ValueType>;
    }

    //! Version 1 stored weights in 1.25 kg steps.
    function convertFromV1() as Void {
        for (var i = 0; i < weights.size(); i++) {
            weights[i] *= 5;
            startSteps[i] *= 5;
        }
        for (var i = 0; i < sets.size(); i++) { sets[i].steps *= 5; }
        var d = draft;
        if (d != null) { d.steps *= 5; }
    }

    static function unpack(p as Dictionary) as Session {
        var s = new Session(p["id"] as Number);
        s.name = p["name"] as String;
        s.exerciseIds = p["ids"] as Array<String>;
        s.exerciseNames = p["names"] as Array<String>;
        s.startSteps = p["start"] as Array<Number>;
        s.weights = p["weights"] as Array<Number>;
        s.current = p["current"] as Number;
        var extraFrom = p["extraFrom"] as Number?;
        s.extraFrom = extraFrom == null ? s.exerciseIds.size() : extraFrom;
        var slots = p["slots"] as Array<Number>?;
        for (var i = 0; i < s.exerciseIds.size(); i++) { s.slots.add(slots == null ? i : slots[i]); }
        s.hinted = p["hinted"] as Boolean? == true;
        var oneHanded = p["oneHanded"] as Array<Boolean>?;
        for (var i = 0; i < s.exerciseIds.size(); i++) { s.oneHanded.add(oneHanded != null && oneHanded[i]); }
        s.savedAt = p["savedAt"] as Number;
        s.isSkipped = p["skipped"] as Boolean? == true;
        var packed = p["sets"] as Array<Array<Number?> >;
        for (var i = 0; i < packed.size(); i++) {
            s.sets.add(WorkSet.unpack(packed[i]));
        }
        var d = p["draft"] as Array<Number?>?;
        s.draft = d == null ? null : WorkSet.unpack(d);
        if (p["v"] == 1) { s.convertFromV1(); }
        return s;
    }
}
