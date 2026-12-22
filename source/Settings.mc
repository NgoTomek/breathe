using Toybox.Application;
using Toybox.Application.Storage;
using Toybox.Application.Properties;
using Toybox.Lang;

// Persisted user settings + lightweight session history.
// Storage needs no permission and survives across app launches.
//
// Two layers now coexist:
//   * Storage  (KEY_*)        — in-app choices (My pace, session counters).
//   * Properties (PROP_*)     — Connect IQ App Settings edited in Garmin
//                               Connect Mobile (defaults + haptics master).
// Storage always wins where they overlap (pace), so existing in-app behaviour
// is fully backward compatible.
module Settings {

    const KEY_PACE = "paceSeconds";   // seconds per inhale (== per exhale) for Calm
    const KEY_SESSIONS = "sessions";  // lifetime completed-session count
    const KEY_LAST_CALM = "lastCalm"; // last calm score 0..100
    const KEY_SEEN_INTRO = "seenIntro"; // true once first-run onboarding dismissed

    // Connect IQ App Settings property ids (must match resources/settings/properties.xml).
    const PROP_DEFAULT_GOAL   = "defaultGoal";    // number: 0=calm 1=focus 2=sleep
    const PROP_DEFAULT_LENGTH = "defaultLength";  // number: 60 / 180 / 300
    const PROP_MANUAL_PACE    = "manualPaceBpm";  // float : breaths/min 4.5..6.5
    const PROP_HAPTICS        = "hapticsEnabled"; // boolean
    const PROP_EYES_CLOSED    = "eyesClosed";     // boolean

    const DEFAULT_PACE = 5.5;         // ~5.5 breaths/min coherence default (seconds per half-breath)
    const DEFAULT_GOAL_BPM = 5.5;     // fallback manual pace in breaths/min
    const DEFAULT_LENGTH_SECS = 180;  // fallback session length

    // --- Safe Properties access ----------------------------------------------
    // Properties.getValue throws if the key is undefined and is unavailable on
    // very old loaders; never let a settings read crash a session.
    function readProp(key, fallback) {
        if (!(Application has :Properties)) { return fallback; }
        var v = null;
        try {
            v = Properties.getValue(key);
        } catch (e) {
            v = null;
        }
        if (v == null) { return fallback; }
        return v;
    }

    // --- App Settings readers (with fallback to current defaults) -------------

    // Returns one of :calm / :focus / :sleep.
    function getDefaultGoal() {
        var v = readProp(PROP_DEFAULT_GOAL, 0);
        if (v == 1) { return :focus; }
        if (v == 2) { return :sleep; }
        return :calm;
    }

    // Returns a session length in seconds (60 / 180 / 300; defaults 180).
    function getDefaultLength() {
        var v = readProp(PROP_DEFAULT_LENGTH, DEFAULT_LENGTH_SECS);
        if (v == 60 || v == 180 || v == 300) { return v; }
        return DEFAULT_LENGTH_SECS;
    }

    // Manual Calm pace as breaths/min, clamped to the supported 4.5..6.5 band.
    function getManualPaceBpm() {
        var bpm = readProp(PROP_MANUAL_PACE, DEFAULT_GOAL_BPM);
        if (bpm < 4.5) { bpm = 4.5; }
        if (bpm > 6.5) { bpm = 6.5; }
        return bpm;
    }

    // Master haptics switch from App Settings; defaults to enabled.
    function hapticsEnabled() {
        return readProp(PROP_HAPTICS, true);
    }

    // Eyes-closed mode: session shows only the orb and is haptic-led.
    function eyesClosed() {
        return readProp(PROP_EYES_CLOSED, false);
    }

    function getPaceSeconds() {
        // In-app "My pace" (Storage) always wins for backward compatibility.
        var v = Storage.getValue(KEY_PACE);
        if (v != null) { return v; }
        // Otherwise honor the manual pace from App Settings (bpm -> seconds per
        // half-breath: inhale == exhale == 30 / bpm).
        return 30.0 / getManualPaceBpm();
    }

    function setPaceSeconds(seconds) {
        Storage.setValue(KEY_PACE, seconds);
    }

    function bumpSessions() {
        var n = Storage.getValue(KEY_SESSIONS);
        if (n == null) { n = 0; }
        n = n + 1;
        Storage.setValue(KEY_SESSIONS, n);
        return n;
    }

    function setLastCalm(score) {
        Storage.setValue(KEY_LAST_CALM, score);
    }

    // Lifetime completed-session count. Returns null before the first session
    // (callers, e.g. the glance, treat null and 0 the same).
    function getSessions() {
        return Storage.getValue(KEY_SESSIONS);
    }

    // Last calm score 0..100, or null if no session has finished yet.
    function getLastCalm() {
        return Storage.getValue(KEY_LAST_CALM);
    }

    // First-run onboarding flag. False until the intro is dismissed once.
    function getSeenIntro() {
        return Storage.getValue(KEY_SEEN_INTRO) == true;
    }

    function setSeenIntro(seen) {
        Storage.setValue(KEY_SEEN_INTRO, seen);
    }
}
