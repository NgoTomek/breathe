using Toybox.Lang;

// The four kinds of breath phase. Declared at file scope so every view can
// reference them as plain constants (PHASE_INHALE, ...).
enum {
    PHASE_INHALE,
    PHASE_HOLD_FULL,
    PHASE_EXHALE,
    PHASE_HOLD_EMPTY,
    PHASE_INHALE_PARTIAL,   // cyclic sigh: first inhale to ~80%
    PHASE_INHALE_TOP        // cyclic sigh: short top-up inhale to 100%
}

// A breathing protocol is a repeating cycle of phases. `kinds` and `durations`
// are parallel arrays: phase kinds[i] lasts durations[i] seconds (Float).
class Protocol {
    var name;
    var kinds;
    var durations;

    function initialize(protocolName, phaseKinds, phaseDurations) {
        name = protocolName;
        kinds = phaseKinds;
        durations = phaseDurations;
    }

    // Total length of one full breath cycle, in milliseconds.
    function cycleMs() {
        var total = 0.0;
        for (var i = 0; i < durations.size(); i += 1) {
            total += durations[i];
        }
        return (total * 1000.0).toNumber();
    }
}

// Maps a user GOAL to the right breathing protocol.
module Goals {
    function forId(goalId) {
        if (goalId == :calm) {
            // Coherence breathing at the user's personalized pace, with an
            // EXTENDED EXHALE (~40/60 split, same overall rate). The longer
            // exhale is the parasympathetic/vagal lever (research-backed).
            var p = Settings.getPaceSeconds();   // seconds per half-breath
            return new Protocol("Calm", [PHASE_INHALE, PHASE_EXHALE], [p * 0.8, p * 1.2]);
        } else if (goalId == :focus) {
            // Box breathing: equal inhale / hold / exhale / hold.
            return new Protocol(
                "Focus",
                [PHASE_INHALE, PHASE_HOLD_FULL, PHASE_EXHALE, PHASE_HOLD_EMPTY],
                [4.0, 4.0, 4.0, 4.0]);
        } else if (goalId == :sleep) {
            // 4-7-8 relaxation: long hold + long exhale to wind down.
            return new Protocol(
                "Sleep",
                [PHASE_INHALE, PHASE_HOLD_FULL, PHASE_EXHALE],
                [4.0, 7.0, 8.0]);
        } else if (goalId == :reset) {
            // Cyclic sighing ("physiological sigh"): a full inhale, a short
            // top-up inhale, then a long slow exhale. A fast reset — framed
            // honestly (one promising study), and naturally haptic-led via the
            // double inhale. ~7.5 breaths/min.
            return new Protocol(
                "Reset",
                [PHASE_INHALE_PARTIAL, PHASE_INHALE_TOP, PHASE_EXHALE],
                [1.6, 0.9, 5.5]);
        }
        return null;
    }

    function labelFor(kind) {
        if (kind == PHASE_INHALE) { return "Breathe in"; }
        if (kind == PHASE_EXHALE) { return "Breathe out"; }
        return "Hold";
    }
}
