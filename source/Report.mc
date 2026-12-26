import Toybox.Lang;

//! Turns a finished session into parameters for the report page, docs/report.html:
//! p plan name, t start, m minutes, v and w volume and start of the last session with this plan,
//! x exercises split by "|", each as name~sets~start of the last time~sets of the last time.
//! n is present when the session is not compared.
//! A set is quarters of a kilogram, "x", reps, and "/" with the left hand for a one-handed one: 210x10 or 40x8/10.
module Report {
    function params(s as Session, history as History) as Dictionary<String, String> {
        var exercises = "" as String;
        var trained = s.trained();
        for (var i = 0; i < trained.size(); i++) {
            var id = s.exerciseIds[trained[i]];
            var orders = s.ordersFor(trained[i]);
            var sets = [] as Array<WorkSet>;
            for (var k = 0; k < orders.size(); k++) { sets.add(s.sets[orders[k] - 1]); }
            var isOneHanded = sets[sets.size() - 1].hand != BOTH;
            var older = history.before(s, id, isOneHanded);
            exercises += (i == 0 ? "" : "|") + Custom.encode(s.exerciseNames[trained[i]]) + "~" + list(sets) + "~"
                + (older.size() == 0 ? "~" : older[0].sets[0].startedAt + "~" + list(older[0].setsOf(id, isOneHanded)));
        }
        var result = { "p" => Custom.encode(s.name), "t" => s.sets[0].startedAt.toString(), "m" => s.minutes().toString(),
            "x" => exercises } as Dictionary<String, String>;
        if (s.isSkipped) { result.put("n", "1"); }
        var last = history.samePlan(s);
        if (last != null) {
            result.put("v", last.volume().toString());
            result.put("w", last.sets[0].startedAt.toString());
        }
        return result;
    }

    function list(sets as Array<WorkSet>) as String {
        var text = "" as String;
        for (var i = 0; i < sets.size(); i++) {
            var left = sets[i].left;
            text += (i == 0 ? "" : ",") + sets[i].steps + "x" + sets[i].reps;
            if (sets[i].hand != BOTH) { text += "/" + (left == null ? 0 : left); }
        }
        return text;
    }
}
