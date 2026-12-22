using Toybox.WatchUi;
using Toybox.Graphics;
using Toybox.System;
using Toybox.Timer;
using Toybox.Lang;
using Toybox.Math;
using Toybox.Attention;

//
// SessionView — the breathing session itself.
//
// A single ~20 fps timer is the master clock. Each tick we compute where we
// are in the breath cycle, ease the pacer circle's radius accordingly, fire a
// haptic cue on phase changes, and redraw. Holds keep the circle still.
//
class SessionView extends WatchUi.View {

    var mProtocol;
    var mTargetMs;

    var mTimer;
    var mStartMs;
    var mElapsed;

    var mLastPhase;
    var mLastCyclePos;
    var mBreaths;
    var mDone;

    // geometry
    var mCx;
    var mCy;
    var mRMin;
    var mRMax;
    var mRadius;

    // current-frame draw state
    var mCurKind;
    var mCurRemain;
    var mPhaseWords;   // precomputed lowercase labels, indexed by phase enum
    var mEyesClosed;   // eyes-closed mode: orb only, no text (haptic-led)

    // ---- screen keep-alive + burn-in dither (drawing/lifecycle only) ----
    var mLastLitMs;    // last ms we re-pulsed the backlight
    var mLitGaveUp;    // true once burn-in protection rejected the backlight

    function initialize(protocol, targetSecs) {
        View.initialize();
        mProtocol = protocol;
        mTargetMs = targetSecs * 1000;
        mElapsed = 0;
        mLastPhase = -1;
        mLastCyclePos = 0;
        mBreaths = 0;
        mDone = false;
        mRadius = 0;
        mCurKind = PHASE_INHALE;
        mCurRemain = 0;
        // indexed by phase enum: INHALE=0 HOLD_FULL=1 EXHALE=2 HOLD_EMPTY=3
        // INHALE_PARTIAL=4 INHALE_TOP=5 (cyclic sigh)
        mPhaseWords = ["breathe in", "hold", "breathe out", "hold", "breathe in", "sip more"];
        mLastLitMs = -100000;
        mLitGaveUp = false;
        mEyesClosed = false;
    }

    function onLayout(dc) {
        mCx = dc.getWidth() / 2;
        mCy = dc.getHeight() / 2;
        var minDim = dc.getWidth() < dc.getHeight() ? dc.getWidth() : dc.getHeight();
        mRMax = (minDim * 0.40).toNumber();
        mRMin = (minDim * 0.12).toNumber();
        mRadius = mRMin;
    }

    function onShow() {
        HeartMonitor.start();
        mEyesClosed = Settings.eyesClosed();
        mStartMs = System.getTimer();
        mTimer = new Timer.Timer();
        mTimer.start(method(:onTick), 50, true);
    }

    function onHide() {
        if (mTimer != null) {
            mTimer.stop();
            mTimer = null;
        }
        HeartMonitor.stop();
    }

    function onTick() as Void {
        if (mDone) { return; }
        var now = System.getTimer();
        mElapsed = now - mStartMs;
        if (mElapsed >= mTargetMs) {
            finish();
            return;
        }
        advance(mElapsed);
        keepLit(mElapsed);
        WatchUi.requestUpdate();
    }

    // ---- Screen keep-alive --------------------------------------------------
    // This is a FOREGROUND watch app (launched from a menu via a
    // BehaviorDelegate), NOT a watch face, so the WatchFace onEnterSleep()
    // "request to keep animating" contract does not apply here: our 50ms timer
    // keeps firing the whole session. What actually goes dark on AMOLED is the
    // backlight timing out, so the orb animates against pixels the user can no
    // longer see while haptics fire. We gently re-pulse the backlight (about
    // every 8s) to hold the screen lit. Burn-in protection throws if we hold it
    // too long; we catch that, stop asking, and fall back on the dither below.
    function keepLit(elapsed) {
        if (mLitGaveUp) { return; }
        if (!(Attention has :backlight)) { mLitGaveUp = true; return; }
        if (elapsed - mLastLitMs < 8000) { return; }
        mLastLitMs = elapsed;
        try {
            Attention.backlight(true);
        } catch (e) {
            // Burn-in protection (or unsupported) refused: stop fighting it and
            // let the positional dither do the protecting from here on.
            mLitGaveUp = true;
        }
    }

    // ---- Burn-in dither -----------------------------------------------------
    // Slow +/-3px sinusoidal walk of everything we draw, ~30s period, X and Y
    // 90 degrees out of phase so the center traces a tiny circle (full 2D pixel
    // coverage rather than a diagonal line). Pure drawing offset: timing,
    // phase and breath math are untouched.
    function ditherX(elapsed) {
        var a = (elapsed.toFloat() / 30000.0) * (2.0 * Util.PI);
        return (Math.sin(a) * 3.0).toNumber();
    }
    function ditherY(elapsed) {
        var a = (elapsed.toFloat() / 30000.0) * (2.0 * Util.PI) + (Util.PI / 2.0);
        return (Math.sin(a) * 3.0).toNumber();
    }

    // Foreground Views never receive these (they are WatchFace callbacks), but
    // we define them defensively: if a future runtime/device routes them to a
    // foreground View, returning false asks to stay in high-power/keep
    // animating, and we keep our timer + screen alive rather than freezing.
    function onEnterSleep() {
        mLastLitMs = -100000;   // force an immediate re-pulse on next tick
        return false;
    }

    function onExitSleep() {
        mLastLitMs = -100000;
        WatchUi.requestUpdate();
    }

    // Compute phase, eased radius, breath count and cues for this instant.
    function advance(elapsed) {
        var cycleMs = mProtocol.cycleMs();
        var pos = elapsed % cycleMs;

        // a wrap of the cycle position means a completed breath
        if (pos < mLastCyclePos) { mBreaths += 1; }
        mLastCyclePos = pos;

        // locate the active phase
        var acc = 0;
        var idx = 0;
        var within = 0;
        var phaseMs = 1;
        for (var i = 0; i < mProtocol.kinds.size(); i += 1) {
            var dMs = (mProtocol.durations[i] * 1000.0).toNumber();
            if (pos < acc + dMs) {
                idx = i;
                within = pos - acc;
                phaseMs = dMs;
                break;
            }
            acc += dMs;
        }

        var progress = phaseMs > 0 ? within.toFloat() / phaseMs : 0.0;
        var kind = mProtocol.kinds[idx];
        var eased = Util.easeInOut(progress);

        if (kind == PHASE_INHALE) {
            mRadius = mRMin + (mRMax - mRMin) * eased;
        } else if (kind == PHASE_INHALE_PARTIAL) {
            // cyclic-sigh first inhale: rise only to ~80% of full
            mRadius = mRMin + (mRMax - mRMin) * 0.8 * eased;
        } else if (kind == PHASE_INHALE_TOP) {
            // cyclic-sigh top-up: a short bump from 80% to full
            mRadius = mRMin + (mRMax - mRMin) * (0.8 + 0.2 * eased);
        } else if (kind == PHASE_EXHALE) {
            mRadius = mRMax - (mRMax - mRMin) * eased;
        } else if (kind == PHASE_HOLD_FULL) {
            mRadius = mRMax;
        } else {
            mRadius = mRMin;
        }

        if (idx != mLastPhase) {
            mLastPhase = idx;
            Cues.forKind(kind);
        }

        mCurKind = kind;
        // integer ceiling of remaining seconds (Monkey C division truncates)
        mCurRemain = (phaseMs - within + 999) / 1000;
    }

    function onUpdate(dc) {
        // ---- base wipe (near-black AMOLED) ----
        dc.setColor(Theme.BG, Theme.BG);
        dc.clear();
        if (dc has :setAntiAlias) { dc.setAntiAlias(true); }

        // ---- burn-in dither: slow +/-3px walk applied to EVERYTHING drawn ----
        // (mElapsed is already tracked in onTick; this is the only new geometry.)
        var dx = ditherX(mElapsed);
        var dy = ditherY(mElapsed);
        var cx = mCx + dx;
        var cy = mCy + dy;

        // ---- breath fullness 0..1 (empty -> full) ----
        var span = mRMax - mRMin;
        var frac = (span > 0) ? (mRadius - mRMin).toFloat() / span : 0.0;
        if (frac < 0.0) { frac = 0.0; }
        if (frac > 1.0) { frac = 1.0; }

        // orb core color interpolates with the breath
        var core = Theme.breathColor(frac);

        // ---- guide ring at full-inhale size ----
        // Fade the once-static full-bright ring toward black over the session so
        // it is never a fixed full-brightness circle on the AMOLED; it also
        // rides the dither so its pixels move.
        var sessFrac = mTargetMs > 0 ? mElapsed.toFloat() / mTargetMs : 0.0;
        if (sessFrac > 1.0) { sessFrac = 1.0; }
        var guideFade = (70.0 * sessFrac).toNumber();   // 0..70% toward black
        dc.setColor(Theme.toward(Theme.GUIDE, 0x000000, guideFade), Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawCircle(cx, cy, mRMax);

        // ---- faked glow: 3 concentric halo rings, darker blends toward black ----
        var glow1 = Theme.toward(core, 0x000000, 78);
        var glow2 = Theme.toward(core, 0x000000, 55);
        var glow3 = Theme.toward(core, 0x000000, 30);
        var halo = 10 + (10.0 * frac).toNumber();   // 10..20 px

        dc.setColor(glow1, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, mRadius + halo * 3);
        dc.setColor(glow2, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, mRadius + halo * 2);
        dc.setColor(glow3, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, mRadius + halo);

        // ---- the breathing orb ----
        dc.setColor(core, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, mRadius);

        // ---- inner "lit" core that emerges near full inhale ----
        if (frac > 0.18) {
            var lit = Theme.toward(core, Theme.LIT_MINT, (110.0 * frac).toNumber());
            dc.setColor(lit, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(cx, cy, (mRadius * (0.30 + 0.22 * frac)).toNumber());
        }

        // Eyes-closed mode: the orb alone — skip the rim + all text so the
        // session is purely haptic-led (also keeps the AMOLED minimal).
        if (mEyesClosed) { return; }

        // ---- quiet outer session-progress arc at the bezel ----
        var rimR = mRMax + (halo * 3) + 8;
        var hh = dc.getHeight();
        if (rimR > (hh / 2) - 4) { rimR = (hh / 2) - 4; }

        dc.setColor(Theme.RIM_TRK, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(3);
        dc.drawCircle(cx, cy, rimR);

        if (sessFrac >= 0.003) {
            var endDeg = 90 - (360.0 * sessFrac);
            while (endDeg < 0)    { endDeg += 360; }
            while (endDeg >= 360) { endDeg -= 360; }
            var rimColor = Theme.toward(core, 0x000000, 35);
            dc.setColor(rimColor, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(4);
            dc.drawArc(cx, cy, rimR, Graphics.ARC_CLOCKWISE, 90, endDeg.toNumber());
        }
        dc.setPenWidth(1);

        // ---- phase word (lowercase, zero per-frame allocation) ----
        dc.setColor(Theme.INK_SOFT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, cy - 14, Graphics.FONT_SMALL,
            mPhaseWords[mCurKind], Graphics.TEXT_JUSTIFY_CENTER);

        dc.setColor(Theme.INK_DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, cy + 14, Graphics.FONT_XTINY,
            mCurRemain.format("%d"), Graphics.TEXT_JUSTIFY_CENTER);

        // ---- remaining session time (top) ----
        var remain = (mTargetMs - mElapsed) / 1000;
        if (remain < 0) { remain = 0; }
        dc.drawText(mCx + dx, 14 + dy, Graphics.FONT_XTINY,
            fmtTime(remain), Graphics.TEXT_JUSTIFY_CENTER);

        // ---- live HR (bottom) ----
        var hr = HeartMonitor.currentHr;
        var hrTxt = (hr == null) ? "-- bpm" : hr.toString() + " bpm";
        dc.drawText(mCx + dx, hh - 30 + dy, Graphics.FONT_XTINY,
            hrTxt, Graphics.TEXT_JUSTIFY_CENTER);
    }

    function fmtTime(secs) {
        var m = secs / 60;
        var s = secs % 60;
        return m.format("%d") + ":" + s.format("%02d");
    }

    function finish() {
        if (mDone) { return; }
        mDone = true;
        if (mTimer != null) {
            mTimer.stop();
            mTimer = null;
        }
        HeartMonitor.stop();
        Cues.done();
        Settings.bumpSessions();
        Settings.setLastCalm(HeartMonitor.calmScore());

        var summary = new SummaryView(mProtocol, mElapsed, mBreaths);
        WatchUi.switchToView(summary, new SummaryDelegate(), WatchUi.SLIDE_UP);
    }
}

// Back ends the session early (still shows a summary).
class SessionDelegate extends WatchUi.BehaviorDelegate {
    var mView;

    function initialize(view) {
        BehaviorDelegate.initialize();
        mView = view;
    }

    function onBack() {
        mView.finish();
        return true;
    }
}
