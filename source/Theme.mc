//
// Theme — shared palette + tiny color-math for the color-breathing orb.
// One cohesive teal->mint look across Session, Calibration and Summary.
//
// All math is integer/byte channel work on raw 0xRRGGBB ints, safe to call
// several times per frame at ~20 fps.
//
using Toybox.Lang;

module Theme {

    // ---- breath endpoints ----
    const EMPTY = 0x0E2A26;   // cool deep-teal  (orb at empty / exhaled)
    const FULL  = 0x33F0B4;   // luminous mint   (orb at full inhale)

    // ---- shared accents ----
    const ACCENT   = 0x2EE6A6; // headline mint (titles)
    const INK_SOFT = 0xB8C6C2; // whisper-quiet primary text
    const INK_DIM  = 0x6E827D; // dimmest captions / countdown
    const GUIDE    = 0x163A33; // motionless full-inhale guide ring
    const RIM_TRK  = 0x0C1A17; // barely-there progress-rim track
    const LIT_MINT = 0x9FFFE6; // near-white inner "lit" core target
    const BG       = 0x000000; // near-black AMOLED base

    // Linear-interpolate between two 0xRRGGBB colors. t in 0..256.
    function mix(a, b, t) {
        if (t < 0)   { t = 0; }
        if (t > 256) { t = 256; }
        var ar = (a >> 16) & 0xFF;
        var ag = (a >> 8) & 0xFF;
        var ab = a & 0xFF;
        var br = (b >> 16) & 0xFF;
        var bg = (b >> 8) & 0xFF;
        var bb = b & 0xFF;
        var r  = ar + ((br - ar) * t) / 256;
        var g  = ag + ((bg - ag) * t) / 256;
        var bl = ab + ((bb - ab) * t) / 256;
        return (r << 16) | (g << 8) | bl;
    }

    // Color of the orb for a given breath fullness (0.0 empty .. 1.0 full).
    function breathColor(frac) {
        var t = (frac * 256.0).toNumber();
        return mix(EMPTY, FULL, t);
    }

    // Blend `from` toward `to` by `pct` percent (0..100).
    function toward(from, to, pct) {
        return mix(from, to, (pct * 256) / 100);
    }
}
