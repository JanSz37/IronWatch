import Toybox.Lang;

//! Workout plans loaded from plan.json at build time.
module Plan {
    const STEP_KG = 0.25;    // smallest change, the unit of all stored weights
    const MAX_STEPS = 3995;  // 998.75 kg

    //! All plans in the file. A file with a single plan is accepted too.
    function list(raw as Dictionary) as Array<Dictionary> {
        return raw.hasKey("plans") ? raw["plans"] as Array<Dictionary> : [raw] as Array<Dictionary>;
    }

    //! Returns a user-facing error, or null when the file is valid.
    function problem(raw as Object?) as String? {
        if (!(raw instanceof Dictionary)) { return "Not a JSON object."; }
        if (!isOne(raw["version"] as Object?)) { return "version must be 1."; }
        if (raw.hasKey("plans") && (!(raw["plans"] instanceof Array) || (raw["plans"] as Array).size() == 0)) {
            return "plans must be a non-empty list.";
        }
        var watchHand = raw["watchHand"] as Object?;
        if (watchHand != null && !watchHand.equals("left") && !watchHand.equals("right")) { return "watchHand: left or right."; }
        var plans = list(raw);
        var planNames = {} as Dictionary<String, Boolean>;
        var exerciseNames = {} as Dictionary<String, String>;
        for (var i = 0; i < plans.size(); i++) {
            var error = planProblem(plans[i] as Object?, planNames, exerciseNames);
            if (error != null) { return error; }
        }
        return null;
    }

    //! The usual exercises, then the extra ones that are done only now and then.
    function exercisesOf(plan as Dictionary) as Array<Dictionary> {
        var all = (plan["exercises"] as Array<Dictionary>).slice(null, null);
        if (plan.hasKey("extra")) { all.addAll(plan["extra"] as Array<Dictionary>); }
        return all;
    }

    function planProblem(plan as Object?, planNames as Dictionary<String, Boolean>, exerciseNames as Dictionary<String, String>) as String? {
        if (!(plan instanceof Dictionary)) { return "Not a JSON object."; }
        var exercises = plan["exercises"] as Object?;
        if (!isText(plan["name"] as Object?) || !(exercises instanceof Array) || exercises.size() == 0) {
            return "A plan needs name and exercises.";
        }
        if (plan.hasKey("extra") && !(plan["extra"] instanceof Array)) { return "extra must be a list."; }
        exercises = exercisesOf(plan);
        var planName = plan["name"] as String;
        if (planNames.hasKey(planName)) { return "Duplicate plan: " + planName; }
        planNames.put(planName, true);
        var seen = {} as Dictionary<String, Boolean>;
        for (var i = 0; i < exercises.size(); i++) {
            var e = exercises[i] as Object?;
            if (!(e instanceof Dictionary) || !isText(e["id"] as Object?) || !isText(e["name"] as Object?)) {
                return planName + ", exercise " + (i + 1) + ": no id or name.";
            }
            var id = e["id"] as String;
            var name = e["name"] as String;
            if (seen.hasKey(id)) { return "Duplicate id: " + id; }
            seen.put(id, true);
            // One id must mean one exercise, because history is matched by id.
            var known = exerciseNames[id];
            if (known != null && !known.equals(name)) { return "Id " + id + " has two names."; }
            exerciseNames.put(id, name);
            var oneHanded = e["oneHanded"] as Object?;
            if (oneHanded != null && !(oneHanded instanceof Boolean)) { return name + ": oneHanded must be true or false."; }
            var insteadOf = e["insteadOf"] as Object?;
            if (insteadOf != null && (i < (plan["exercises"] as Array).size() || !isUsual(plan, insteadOf))) { return name + ": insteadOf has a wrong id."; }
            if (toSteps(e["startKg"] as Object?) == null) {
                return name + ": weight 0-998.75 in 0.25 kg steps.";
            }
        }
        return null;
    }

    //! True when the id belongs to the usual exercises of the plan.
    function isUsual(plan as Dictionary, id as Object) as Boolean {
        var exercises = plan["exercises"] as Array<Dictionary>;
        for (var i = 0; i < exercises.size(); i++) {
            if (id.equals(exercises[i]["id"] as Object?)) { return true; }
        }
        return false;
    }

    //! Converts kg to whole 0.25 kg steps. A missing weight is 0, an invalid one is null.
    function toSteps(kg as Object?) as Number? {
        if (kg == null) { return 0; }
        if (!(kg instanceof Number || kg instanceof Float || kg instanceof Double)) { return null; }
        var steps = (kg as Numeric) / STEP_KG;
        if (steps < 0 || steps > MAX_STEPS || steps != steps.toNumber()) { return null; }
        return steps.toNumber();
    }

    function toKg(steps as Number) as Float {
        return steps * STEP_KG;
    }

    function isOne(value as Object?) as Boolean {
        return value instanceof Number && value == 1;
    }

    function isText(value as Object?) as Boolean {
        if (!(value instanceof String)) { return false; }
        var chars = value.toCharArray();
        for (var i = 0; i < chars.size(); i++) {
            if (chars[i] != ' ' && chars[i] != '\t' && chars[i] != '\n') { return true; }
        }
        return false;
    }
}
