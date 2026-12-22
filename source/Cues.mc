using Toybox.Attention;
using Toybox.System;
using Toybox.Lang;

//
// Cues — haptic guidance so the user can breathe with eyes closed.
//
// Vibration is the primary channel: the FR265 has no speaker, so tones only
// play through paired Bluetooth headphones. Each phase gets a distinct,
// eyes-closed-distinguishable pattern. Every call is guarded by device
// capability + the user's vibrate setting.
//
module Cues {

    function canVibe() {
        if (!(Attention has :vibrate)) { return false; }
        if (!System.getDeviceSettings().vibrateOn) { return false; }
        if (!Settings.hapticsEnabled()) { return false; }
        return true;
    }

    // specs: Array of [dutyCycle (0-100), lengthMs]. Max 8 entries.
    function play(specs) {
        if (!canVibe()) { return; }
        var profiles = [];
        for (var i = 0; i < specs.size(); i += 1) {
            profiles.add(new Attention.VibeProfile(specs[i][0], specs[i][1]));
        }
        Attention.vibrate(profiles);
    }

    function inhale()    { play([[25, 250], [50, 250], [80, 300]]); }  // rising swell
    function exhale()    { play([[80, 300], [50, 250], [25, 250]]); }  // falling swell
    function holdFull()  { play([[60, 120], [0, 140], [60, 120]]); }   // two taps
    function holdEmpty() { play([[60, 120], [0, 140], [60, 120]]); }   // two taps
    function done()      { play([[60, 200], [0, 150], [60, 200], [0, 150], [70, 450]]); }
    function topUp()     { play([[85, 110], [0, 70], [95, 150]]); }   // cyclic-sigh second inhale

    function forKind(kind) {
        if (kind == PHASE_INHALE || kind == PHASE_INHALE_PARTIAL) { inhale(); }
        else if (kind == PHASE_INHALE_TOP) { topUp(); }
        else if (kind == PHASE_EXHALE) { exhale(); }
        else if (kind == PHASE_HOLD_FULL) { holdFull(); }
        else { holdEmpty(); }
    }
}
