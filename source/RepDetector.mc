import Toybox.Lang;

//! Counts reps from wrist acceleration at 25 Hz. It never uses elapsed time to add a rep.
//! Each rep swings the signal to one side and back, so half cycles are collected in nine
//! directions and the direction with the most movement gives the result.
//! Values were tuned on half of the MM-Fit smartwatch recordings and checked on the other half.
class RepDetector {
    static const RATE = 25;
    private const SMOOTHING = 0.25;      // two passes, removes shaking
    private const BASELINE = 0.04;       // follows gravity, removes slow turns of the wrist
    private const THRESHOLD = 0.25;      // part of the recent peak that starts a half cycle
    private const PEAK_DECAY = 0.995;
    private const MIN_PEAK = 40.0;       // mG, lowest value the recent peak can fall to
    private const MIN_MOVEMENT = 40.0;   // mG, a weaker median means a still wrist: no reading
    private const MIN_HALF = 6;          // samples, shorter half cycles are noise
    private const WEAK_END = 0.6;        // part of the median, cuts setup movement
    private const WEAK_INNER = 0.35;     // part of the median, joins a pause inside one rep
    private const D = 0.7071;
    private const DIRECTIONS = [
        [1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0],
        [D, D, 0.0], [D, -D, 0.0], [D, 0.0, D], [D, 0.0, -D], [0.0, D, D], [0.0, D, -D]
    ] as Array<Array<Float> >;

    private var _samples as Number = 0;
    private var _first as Array<Float> = [0.0, 0.0, 0.0] as Array<Float>;
    private var _second as Array<Float> = [0.0, 0.0, 0.0] as Array<Float>;
    private var _baseline as Array<Float> = [0.0, 0.0, 0.0] as Array<Float>;
    private var _side as Array<Number> = [] as Array<Number>;
    private var _peak as Array<Float> = [] as Array<Float>;
    private var _energy as Array<Float> = [] as Array<Float>;
    // Start sample and strongest value of every half cycle, per direction.
    private var _starts as Array<Array<Number> > = [] as Array<Array<Number> >;
    private var _peaks as Array<Array<Float> > = [] as Array<Array<Float> >;

    function initialize() {
        for (var i = 0; i < DIRECTIONS.size(); i++) {
            _side.add(0);
            _peak.add(MIN_PEAK);
            _energy.add(0.0);
            _starts.add([] as Array<Number>);
            _peaks.add([] as Array<Float>);
        }
    }

    //! Takes acceleration in mG, one array per axis.
    function feed(x as Array<Number>, y as Array<Number>, z as Array<Number>) as Void {
        for (var i = 0; i < x.size(); i++) { addSample([x[i], y[i], z[i]] as Array<Number>); }
    }

    private function addSample(sample as Array<Number>) as Void {
        var v = [0.0, 0.0, 0.0] as Array<Float>;
        for (var k = 0; k < 3; k++) {
            var s = sample[k].toFloat();
            if (_samples == 0) { _first[k] = s; _second[k] = s; _baseline[k] = s; }
            _first[k] += SMOOTHING * (s - _first[k]);
            _second[k] += SMOOTHING * (_first[k] - _second[k]);
            _baseline[k] += BASELINE * (_second[k] - _baseline[k]);
            v[k] = _second[k] - _baseline[k];
        }
        for (var c = 0; c < DIRECTIONS.size(); c++) {
            var d = DIRECTIONS[c];
            var u = v[0] * d[0] + v[1] * d[1] + v[2] * d[2];
            var size = u < 0 ? -u : u;
            _energy[c] += u * u;
            var peak = _peak[c] * PEAK_DECAY;
            if (peak < size) { peak = size; }
            if (peak < MIN_PEAK) { peak = MIN_PEAK; }
            _peak[c] = peak;
            if (size <= THRESHOLD * peak) { continue; }
            var side = u > 0 ? 1 : -1;
            var peaks = _peaks[c];
            if (side != _side[c]) {
                _side[c] = side;
                _starts[c].add(_samples);
                peaks.add(size);
            } else if (size > peaks[peaks.size() - 1]) {
                peaks[peaks.size() - 1] = size;
            }
        }
        _samples++;
    }

    //! Reps so far. Zero means that no repeated movement was found.
    function count() as Number {
        return (halfCycles()[0].size() + 1) / 2;
    }

    //! Start samples and peaks in mG of the half cycles that count.
    function halfCycles() as [Array<Number>, Array<Float>] {
        var best = 0;
        for (var c = 1; c < _energy.size(); c++) {
            if (_energy[c] > _energy[best]) { best = c; }
        }
        var starts = _starts[best].slice(null, null);
        var peaks = _peaks[best].slice(null, null);
        if (starts.size() < 3) { return [[] as Array<Number>, [] as Array<Float>]; }

        var weakEnd = WEAK_END * median(peaks);
        var from = 0;
        var to = starts.size();
        while (from < to && peaks[from] < weakEnd) { from++; }
        while (to > from && peaks[to - 1] < weakEnd) { to--; }
        starts = starts.slice(from, to);
        peaks = peaks.slice(from, to);

        var i = 0;
        while (i + 1 < starts.size()) {
            if (starts[i + 1] - starts[i] < MIN_HALF) {
                starts = starts.slice(0, i).addAll(starts.slice(i + 2, null)) as Array<Number>;
                peaks = peaks.slice(0, i).addAll(peaks.slice(i + 2, null)) as Array<Float>;
            } else {
                i++;
            }
        }
        if (starts.size() == 0 || median(peaks) < MIN_MOVEMENT) { return [[] as Array<Number>, [] as Array<Float>]; }
        if (starts.size() < 5) { return [starts, peaks]; }

        var weakInner = WEAK_INNER * median(peaks);
        i = 1;
        while (i + 1 < starts.size()) {
            if (peaks[i] < weakInner) {
                if (peaks[i + 1] > peaks[i - 1]) { peaks[i - 1] = peaks[i + 1]; }
                starts = starts.slice(0, i).addAll(starts.slice(i + 2, null)) as Array<Number>;
                peaks = peaks.slice(0, i).addAll(peaks.slice(i + 2, null)) as Array<Float>;
            } else {
                i++;
            }
        }
        return [starts, peaks];
    }

    private function median(values as Array<Float>) as Float {
        var sorted = values.slice(null, null);
        sorted.sort(null);
        return sorted[sorted.size() / 2];
    }
}
