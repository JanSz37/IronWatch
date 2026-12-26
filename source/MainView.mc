import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

//! Draws the navigator state. Layout uses the 260-unit grid of the HTML prototype.
class MainView extends WatchUi.View {
    // The display has 64 colors, so these are the nearest matches to the prototype.
    const ORANGE = 0xFF5500;
    const MINT = 0xAAFF55;
    const GREY = 0xAAAAAA;
    const DARK = 0x555555;
    const WHITE = 0xFFFFFF;
    const BLACK = 0x000000;

    private var _nav as Navigator;
    private var _touch as Touch;
    private var _timer as Timer.Timer = new Timer.Timer();
    private var _fonts as Dictionary<Number, Graphics.VectorFont> = {} as Dictionary<Number, Graphics.VectorFont>;
    private var _scale as Float = 1.0;

    function initialize(nav as Navigator, touch as Touch) {
        View.initialize();
        _nav = nav;
        _touch = touch;
    }

    function onShow() as Void {
        _timer.start(method(:tick), 1000, true);
    }

    function onHide() as Void {
        _timer.stop();
    }

    function tick() as Void {
        _nav.tick();
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Dc) as Void {
        _scale = dc.getWidth() / 260.0;
        dc.setAntiAlias(true);
        dc.setColor(WHITE, BLACK);
        dc.clear();
        _touch.targets = [] as Array<Target>;
        var o = _nav.overlay;
        if (o == null) { drawTraining(dc, Time.now().value()); }
        else if (o.level == EDIT) { drawEdit(dc, o); }
        else if (o.level == SUMMARY) { drawSummary(dc, o); }
        else { drawList(dc, o); }
    }

    private function drawTraining(dc as Dc, now as Number) as Void {
        var w = _nav.workout;
        var s = w.active;
        var d = s.draft;
        var name = s.exerciseNames[s.current];
        var weight = Format.kg(s.weights[s.current]);
        var mode = w.mode();
        if (d == null) {
            drawTicks(dc, weightTurn(s.weights[s.current]), ORANGE);
            var previous = _nav.previousResults();
            var moved = previous.size() > 0; // makes room for the earlier results
            drawHeader(dc, s, name, moved ? 6 : 0);
            text(dc, moved ? 98 : 117, weight, moved ? 56 : 74, WHITE, 190);
            text(dc, moved ? 132 : 164, weightUnit(), moved ? 17 : 20, ORANGE, 150);
            for (var i = 0; i < previous.size(); i++) { text(dc, 154 + i * 19, previous[i], 18, i == 0 ? WHITE : GREY, 190); }
            pill(dc, moved ? 200 : 191, "START", ORANGE, BLACK, 116);
            target(65, moved ? 186 : 173, 130, moved ? 30 : 40, KEY_GO, null);
            target(35, 80, 190, moved ? 64 : 92, KEY_FINE, null);
        } else if (mode == LIVE) {
            drawTicks(dc, d.currentReps(), MINT);
            drawHeader(dc, s, name, 0);
            text(dc, 122, !_nav.motion.running ? "--" : d.currentReps().toString(), 80, MINT, 190);
            text(dc, 163, weight + " kg · " + Format.clock(now - d.partStartedAt), 21, WHITE, 190);
            pill(dc, 191, "STOP", DARK, WHITE, 116);
        } else {
            var isRight = d.hand == RIGHT;
            drawTicks(dc, d.currentReps(), ORANGE);
            text(dc, 36, "REVIEW" + handName(d.hand), 15, ORANGE, 124);
            text(dc, 57, weight + " kg · " + name, 19, WHITE, 172);
            text(dc, 97, d.currentReps().toString(), 62, WHITE, 150);
            text(dc, 131, d.hand == LEFT ? "reps · R " + d.reps : "reps", 17, GREY, 170);
            pill(dc, 158, isRight ? "START: left hand" : "START: next set", ORANGE, BLACK, 182);
            target(35, 142, 190, 32, KEY_GO, null);
            pill(dc, 191, isRight ? "BACK: skip left" : "BACK: next exercise", DARK, WHITE, 170);
            target(40, 175, 180, 34, KEY_BACK, null);
        }
        var rest = w.restSeconds(now);
        var message = _nav.message;
        if (message != null) { text(dc, 224, message, 16, ORANGE, 140); }
        else if (mode == LIVE && _nav.previousResults().size() > 0) { text(dc, 224, _nav.previousResults()[0], 16, GREY, 140); }
        else if (mode == LIVE && _nav.motion.diagnostics && _nav.motion.running) { text(dc, 224, _nav.motion.strength() + " mG", 16, GREY, 130); }
        else if (rest != null) { text(dc, 228, "Rest " + Format.clock(rest), 16, GREY, 130); }
    }

    private function handName(hand as Number) as String {
        return hand == RIGHT ? " · RIGHT" : (hand == LEFT ? " · LEFT" : "");
    }

    private function weightUnit() as String {
        return _nav.fine ? "kg · step 0.25" : "kg";
    }

    //! Ring position, so that one step always moves it by one tick.
    private function weightTurn(steps as Number) as Number {
        return _nav.fine ? steps : steps / 4;
    }

    private function drawHeader(dc as Dc, s as Session, name as String, lift as Number) as Void {
        var d = s.draft;
        var suffix = d != null ? handName(d.hand) : (s.oneHanded[s.current] ? " · 1 HAND" : "");
        text(dc, 43 - lift, "SET " + (s.ordersFor(s.current).size() + 1) + suffix, 16, suffix.length() > 0 ? ORANGE : GREY, 130);
        text(dc, 67 - lift, name, 24, WHITE, 176);
    }

    private function drawEdit(dc as Dc, o as Overlay) as Void {
        drawTicks(dc, o.onWeight ? weightTurn(o.steps) : o.currentReps(), ORANGE);
        text(dc, 40, "EDIT · S" + (o.pos + 1), 16, ORANGE, 118);
        text(dc, 63, _nav.title(o), 21, WHITE, 180);
        text(dc, 107, o.onWeight ? Format.kg(o.steps) : o.currentReps().toString(), 66, WHITE, 190);
        text(dc, 152, o.onWeight ? weightUnit() : (o.left == null ? "reps" : (o.onLeft ? "reps, left hand" : "reps, right hand")), 18, GREY, 150);
        pill(dc, 180, o.onWeight ? "START: save" : "START: next", ORANGE, BLACK, 140);
        text(dc, 213, o.onWeight || o.onLeft ? "BACK: go back" : "BACK: cancel", 16, GREY, 140);
        target(55, 164, 150, 32, KEY_GO, null);
        target(65, 197, 130, 34, KEY_BACK, null);
        if (o.onWeight) { target(35, 76, 190, 87, KEY_FINE, null); }
    }

    //! Page 0 has the totals, then one page per trained exercise.
    private function drawSummary(dc as Dc, o as Overlay) as Void {
        var s = o.session;
        if (o.pos == 0) { drawTotals(dc, s); }
        else { drawExerciseSummary(dc, s, s.trained()[o.pos - 1]); }
        var message = _nav.message;
        text(dc, 231, message != null ? message : (o.pos + 1) + " / " + _nav.rowCount(o), 15, message != null ? ORANGE : GREY, 110);
    }

    private function drawTotals(dc as Dc, s as Session) as Void {
        text(dc, 38, s.name + " · " + Format.day(s.sets[0].startedAt), 18, ORANGE, 140);
        text(dc, 79, Format.thousands(s.volume()) + " kg", 46, WHITE, 200);
        text(dc, 113, "Sets " + s.sets.size() + " · Reps " + s.totalReps(), 20, WHITE, 210);
        text(dc, 137, s.minutes() == 0 ? "Time unknown" : "Time " + s.minutes() + " min", 20, WHITE, 210);
        var last = _nav.history.samePlan(s);
        if (last != null) {
            var change = s.volume() - last.volume();
            text(dc, 163, (change < 0 ? "-" : "+") + Format.thousands(change < 0 ? -change : change) + " kg since "
                + Format.day(last.sets[0].startedAt), 18, change > 0 ? MINT : GREY, 200);
        } else if (s.isSkipped) {
            text(dc, 163, "Not compared", 18, GREY, 200);
        }
        if (s.id == _nav.workout.active.id) {
            pill(dc, 197, "START: finish", ORANGE, BLACK, 150);
        } else {
            pill(dc, 197, "START: phone report", ORANGE, BLACK, 170);
        }
        target(45, 178, 170, 38, KEY_GO, null);
    }

    private function drawExerciseSummary(dc as Dc, s as Session, exercise as Number) as Void {
        var id = s.exerciseIds[exercise];
        var orders = s.ordersFor(exercise);
        var isOneHanded = s.sets[orders[orders.size() - 1] - 1].hand != BOTH;
        var sets = [] as Array<WorkSet>;
        for (var i = 0; i < orders.size(); i++) { sets.add(s.sets[orders[i] - 1]); }
        text(dc, 40, s.exerciseNames[exercise], 20, ORANGE, 150);
        var first = sets.size() > 10 ? sets.size() - 10 : 0; // ten fit on the screen
        var rows = sets.size() - first > 5 ? 5 : sets.size() - first;
        for (var i = first; i < sets.size(); i++) {
            var place = i - first;
            var x = sets.size() - first <= 5 ? 130 : (place < 5 ? 80 : 180);
            var fitted = fit(dc, Format.result(sets[i]), 21, 95);
            dc.setColor(WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(px(x), px(122 + (place % 5 - (rows - 1) / 2.0) * 25), fitted[1] as Graphics.VectorFont, fitted[0] as String,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
        var older = _nav.history.before(s, id, isOneHanded);
        if (older.size() == 0) { return; }
        var last = Sets.best(older[0].setsOf(id, isOneHanded));
        var isBetter = Sets.isBetter(Sets.best(s.setsOf(id, isOneHanded)), last);
        text(dc, 203, "Last time " + Format.result(last), 17, isBetter ? MINT : GREY, 170);
        if (isBetter) {
            dc.setColor(MINT, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[px(130), px(51)], [px(122), px(62)], [px(138), px(62)]] as Array<[Numeric, Numeric]>);
        }
    }

    private function drawList(dc as Dc, o as Overlay) as Void {
        var count = _nav.rowCount(o);
        var shown = count < 4 ? count : 4;
        var first = o.pos - 1 > count - 4 ? count - 4 : o.pos - 1;
        if (first < 0) { first = 0; }
        text(dc, 31, _nav.title(o), 18, ORANGE, 140);
        var above = _nav.actionCount(o) - first; // visible actions, with a line below them
        var hasLine = above > 0 && above < shown;
        if (hasLine) { box(dc, 60, 129 + (above - shown / 2.0) * 38, 140, 1.5, 0, DARK); }
        for (var i = 0; i < shown; i++) {
            var row = _nav.row(o, first + i);
            var y = 130 + (i - (shown - 1) / 2.0) * 38 + (hasLine ? (i < above ? -4 : 4) : 0);
            var width = shown == 4 && (i == 0 || i == 3) ? 178 : 212;
            drawRow(dc, row, y, width, first + i == o.pos);
            target(130 - width / 2, y - 19, width, 38, KEY_GO, first + i);
        }
        var message = _nav.message;
        if (message != null) { text(dc, 229, message, 15, ORANGE, 130); }
        else { text(dc, 229, (o.pos + 1) + " / " + count, 16, GREY, 90); }
        if (count > 4) {
            var bar = 78.0 * 4 / count;
            if (bar < 8) { bar = 8.0; }
            box(dc, 245, 91, 4, 78, 2, DARK);
            box(dc, 245, 91 + first.toFloat() / (count - 4) * (78 - bar), 4, bar, 2, ORANGE);
        }
    }

    private function drawRow(dc as Dc, row as Row, y as Numeric, width as Number, selected as Boolean) as Void {
        var left = 130 - width / 2;
        var right = 130 + width / 2 - 9;
        var color = selected ? BLACK : WHITE;
        if (selected) { box(dc, left, y - 17, width, 34, 8, ORANGE); }
        var detail = font(16);
        var detailWidth = dc.getTextWidthInPixels(row.detail, detail) / _scale;
        dc.setColor(selected ? BLACK : GREY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(px(right), px(y), detail, row.detail, Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        var room = right - detailWidth - left - 16;
        if (row.marked) {
            dc.setColor(selected ? BLACK : ORANGE, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(px(right - detailWidth - (detailWidth > 0 ? 9 : 4)), px(y), px(4));
            room -= 14;
        }
        var fitted = fit(dc, row.title, 20, room);
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(px(left + 10), px(y), fitted[1] as Graphics.VectorFont, fitted[0] as String,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function target(x as Numeric, y as Numeric, w as Numeric, h as Numeric, key as Key, row as Number?) as Void {
        _touch.targets.add(new Target(px(x), px(y), px(w), px(h), key, row));
    }

    //! The virtual ring. One value step turns it by one tick, in the direction of the finger.
    private function drawTicks(dc as Dc, turn as Number, color as Number) as Void {
        for (var k = 0; k < 60; k++) {
            var major = (k - turn) % 5 == 0;
            var length = k == 0 ? 16 : (major ? 11 : 6);
            var angle = Math.toRadians(k * 6);
            var x = Math.sin(angle);
            var y = -Math.cos(angle);
            dc.setPenWidth(px(k == 0 ? 4 : 2));
            dc.setColor(k == 0 ? color : (major ? GREY : DARK), Graphics.COLOR_TRANSPARENT);
            dc.drawLine(px(130 + x * 126), px(130 + y * 126), px(130 + x * (126 - length)), px(130 + y * (126 - length)));
        }
    }

    private function pill(dc as Dc, y as Number, label as String, fill as Number, color as Number, width as Number) as Void {
        box(dc, 130 - width / 2, y - 14, width, 28, 13, fill);
        text(dc, y, label, 18, color, width - 16);
    }

    private function box(dc as Dc, x as Numeric, y as Numeric, w as Numeric, h as Numeric, r as Numeric, color as Number) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(px(x), px(y), px(w), px(h), px(r));
    }

    //! Centered text. It shrinks to the given width, then loses its end.
    private function text(dc as Dc, y as Numeric, label as String, size as Number, color as Number, width as Numeric) as Void {
        var fitted = fit(dc, label, size, width);
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(px(130), px(y), fitted[1] as Graphics.VectorFont, fitted[0] as String,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function fit(dc as Dc, label as String, size as Number, width as Numeric) as [String, Graphics.VectorFont] {
        while (size > 15 && dc.getTextWidthInPixels(label, font(size)) > width * _scale) { size--; }
        var result = label;
        while (label.length() > 1 && dc.getTextWidthInPixels(result, font(size)) > width * _scale) {
            label = label.substring(0, label.length() - 1) as String;
            result = label + "...";
        }
        return [result, font(size)];
    }

    private function font(size as Number) as Graphics.VectorFont {
        var cached = _fonts[size];
        if (cached != null) { return cached; }
        var created = Graphics.getVectorFont({ :face => "RobotoCondensedBold", :size => px(size) }) as Graphics.VectorFont;
        _fonts.put(size, created);
        return created;
    }

    private function px(units as Numeric) as Number {
        return Math.round(units * _scale).toNumber();
    }
}
