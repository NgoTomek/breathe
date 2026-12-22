using Toybox.Lang;
using Toybox.Math;

// Small shared constants/helpers. PI is defined locally so we don't depend
// on whether a given SDK exposes Math.PI.
module Util {
    const PI = 3.1415926535898;

    // Cosine "ease in/out" for a normalized progress p in [0,1].
    // Slow at the start and end, fast in the middle — the natural feel of breath.
    function easeInOut(p) {
        if (p < 0.0) { p = 0.0; }
        if (p > 1.0) { p = 1.0; }
        return (1.0 - Math.cos(PI * p)) / 2.0;
    }
}
