import Toybox.Application;
import Toybox.Lang;
import Toybox.StringUtil;

//! Exercises added on the phone. They join the extra exercises of a plan from plan.json.
//! On the way to and from the phone they are one text: items split by "|", fields split by "~":
//! id ~ plan position ~ position of the exercise it replaces or -1 ~ kg ~ 1 for one-handed ~ name, see encode()
module Custom {
    const MAX_ITEMS = 40;
    const MAX_NAME = 40;
    const MARKS = "|~^";

    //! Stored as [id, plan name, replaced id or null, steps, one-handed, name].
    function load() as Array<Array> {
        var stored = Application.Storage.getValue("custom") as Array<Array>?;
        return stored == null ? [] as Array<Array> : stored;
    }

    function save(items as Array<Array>) as Boolean {
        return Store.put("custom", items as Application.Storage.ValueType);
    }

    //! Plans from the file with the added exercises. Items that no longer fit are left out, but stay stored.
    function merge(plans as Array<Dictionary>, items as Array<Array>) as Array<Dictionary> {
        var result = [] as Array<Dictionary>;
        for (var i = 0; i < plans.size(); i++) {
            var extra = (plans[i].hasKey("extra") ? plans[i]["extra"] as Array<Dictionary> : [] as Array<Dictionary>).slice(null, null);
            for (var k = 0; k < items.size(); k++) {
                var item = items[k];
                if (!(item[1] as String).equals(plans[i]["name"] as Object?) || hasId(plans, item[0] as String)) { continue; }
                var e = { "id" => item[0], "name" => item[5], "startKg" => Plan.toKg(item[3] as Number), "oneHanded" => item[4] } as Dictionary;
                var replaced = item[2] as String?;
                if (replaced != null && Plan.isUsual(plans[i], replaced)) { e.put("insteadOf", replaced); }
                extra.add(e);
            }
            result.add({ "name" => plans[i]["name"], "exercises" => plans[i]["exercises"], "extra" => extra } as Dictionary);
        }
        return result;
    }

    function hasId(plans as Array<Dictionary>, id as String) as Boolean {
        for (var i = 0; i < plans.size(); i++) {
            var exercises = Plan.exercisesOf(plans[i]);
            for (var k = 0; k < exercises.size(); k++) {
                if (id.equals(exercises[k]["id"] as Object?)) { return true; }
            }
        }
        return false;
    }

    //! What the page needs: plan names, usual exercises of every plan, and the current items.
    function toPhone(plans as Array<Dictionary>, items as Array<Array>) as Dictionary<String, String> {
        var names = "";
        var params = {} as Dictionary<String, String>;
        for (var i = 0; i < plans.size(); i++) {
            names += (i == 0 ? "" : "|") + encode(plans[i]["name"] as String);
            var exercises = plans[i]["exercises"] as Array<Dictionary>;
            var usual = "";
            for (var k = 0; k < exercises.size(); k++) { usual += (k == 0 ? "" : "|") + encode(exercises[k]["name"] as String); }
            params.put("e" + i, usual);
        }
        params.put("p", names);
        var text = "" as String;
        for (var i = 0; i < items.size(); i++) {
            var item = items[i];
            var plan = planPosition(plans, item[1] as String);
            if (plan < 0) { continue; }
            var replaced = item[2] == null ? -1 : exercisePosition(plans[plan], item[2] as String);
            text += (text.length() == 0 ? "" : "|") + (item[0] as String) + "~" + plan + "~" + replaced + "~"
                + Format.kg(item[3] as Number) + "~" + (item[4] ? "1" : "0") + "~" + encode(item[5] as String);
        }
        params.put("c", text as String);
        return params;
    }

    //! Null when anything in the text is wrong, so that half a list never replaces a good one.
    //! Items of plans that are not in the file now were not shown on the phone, so they are kept.
    function fromPhone(text as String, plans as Array<Dictionary>, old as Array<Array>) as Array<Array>? {
        var result = [] as Array<Array>;
        for (var i = 0; i < old.size(); i++) {
            if (planPosition(plans, old[i][1] as String) < 0) { result.add(old[i]); }
        }
        if (text.equals("-")) { return result; } // an empty list
        var items = split(text, "|");
        if (items.size() > MAX_ITEMS) { return null; }
        var seen = {} as Dictionary<String, Boolean>;
        for (var i = 0; i < items.size(); i++) {
            var f = split(items[i], "~");
            if (f.size() != 6 || f[0].length() == 0 || f[0].length() > 20 || seen.hasKey(f[0]) || hasId(plans, f[0])) { return null; }
            seen.put(f[0], true);
            var plan = f[1].toNumber();
            var replaced = f[2].toNumber();
            var kg = f[3].toFloat();
            var steps = kg == null ? null : Plan.toSteps(kg);
            if (plan == null || plan < 0 || plan >= plans.size() || replaced == null || steps == null) { return null; }
            var name = decode(f[5]);
            if (name == null || !Plan.isText(name) || name.length() > MAX_NAME) { return null; }
            var exercises = plans[plan]["exercises"] as Array<Dictionary>;
            if (replaced >= exercises.size()) { return null; }
            result.add([f[0], plans[plan]["name"] as String, replaced < 0 ? null : exercises[replaced]["id"] as String, steps, f[4].equals("1"), name] as Array);
        }
        return result;
    }

    function planPosition(plans as Array<Dictionary>, name as String) as Number {
        for (var i = 0; i < plans.size(); i++) {
            if (name.equals(plans[i]["name"] as Object?)) { return i; }
        }
        return -1;
    }

    function exercisePosition(plan as Dictionary, id as String) as Number {
        var exercises = plan["exercises"] as Array<Dictionary>;
        for (var i = 0; i < exercises.size(); i++) {
            if (id.equals(exercises[i]["id"] as Object?)) { return i; }
        }
        return -1;
    }

    function split(text as String, mark as String) as Array<String> {
        var parts = [] as Array<String>;
        var at = text.find(mark);
        while (at != null) {
            parts.add(text.substring(0, at) as String);
            text = text.substring(at + 1, text.length()) as String;
            at = text.find(mark);
        }
        parts.add(text);
        return parts;
    }

    //! Only plain letters survive the way to the phone in one piece, so others become ^ and four hex digits.
    function encode(name as String) as String {
        var chars = name.toCharArray();
        var text = "";
        for (var i = 0; i < chars.size(); i++) {
            var code = chars[i].toNumber();
            if (code > 0xFFFF) { continue; }
            text += code < 32 || code > 126 || MARKS.find(chars[i].toString()) != null ? "^" + code.format("%04x") : chars[i].toString();
        }
        return text;
    }

    //! Null when a code is wrong.
    function decode(text as String) as String? {
        var parts = split(text, "^");
        var name = parts[0];
        for (var i = 1; i < parts.size(); i++) {
            var code = parts[i].length() < 4 ? null : (parts[i].substring(0, 4) as String).toNumberWithBase(16);
            if (code == null || code < 32) { return null; }
            name += code.toChar().toString() + parts[i].substring(4, parts[i].length());
        }
        return name;
    }
}
