using Toybox.WatchUi;
using Toybox.Graphics;
using Toybox.System;
using Toybox.Timer;
using Toybox.Lang;
using Toybox.Math;
using Toybox.Attention;

//
// CalibrationView — "find your resonance pace".
//
// Walks the user through a few candidate breathing paces, a handful of breaths
// each, measuring the peak-to-trough HR swing the body produces at each. The
// pace with the biggest swing is the user's approximate resonance frequency
// and is saved as the Calm pace.
//
// Honesty note: on the wrist optical sensor the HR swing is damped, so this is
// a reasonable estimate; with a chest strap it becomes accurate.
//
class CalibrationView extends WatchUi.View {

    var mBpm;            // candidate rates, breaths/min
    var mHalf;           // candidate seconds per half-breath (parallel)
    var mSwing;          // measured HR swing per candidate
    var mIdx;
    var mBreathTarget;
    var mBreaths;
    var mLastCyclePos;

    var mTimer;
    var mCandStartMs;

    var mCx;
    var mCy;
    var mRMin;
    var mRMax;
    var mRadius;

    var mDone;
    var mBestBpm;

    // ---- screen keep-alive + burn-in dither (drawing/lifecycle only) ----
    var mShowMs;       // monotonic ms captured at onShow (dither clock; candidate
                       //   restarts reset mCandStartMs, so we need our own base)
    var mLastLitMs;
    var mLitGaveUp;

    function initialize() {
        View.initialize();
        mBpm  = [6.0, 5.5, 5.0, 4.5];
        mHalf = [5.0, 5.45, 6.0, 6.67];
        mSwing = [0, 0, 0, 0];
        mIdx = 0;
        mBreathTarget = 3;
        mBreaths = 0;
        mLastCyclePos = 0;
        mRadius = 0;
        mDone = false;
        mBestBpm = 5.5;
        mShowMs = 0;
        mLastLitMs = -100000;
        mLitGaveUp = false;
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
        mShowMs = System.getTimer();
        startCandidate();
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

    function startCandidate() {
        HeartMonitor.resetWindow();
        mCandStartMs = System.getTimer();
        mBreaths = 0;
        mLastCyclePos = 0;
    }

    function onTick() as Void {
        if (mDone) { return; }

        var elapsed = System.getTimer() - mCandStartMs;
        var half = mHalf[mIdx];
        var cycleMs = (half * 2.0 * 1000.0).toNumber();
        var pos = elapsed % cycleMs;

        // completed a breath at this candidate pace?
        if (pos < mLastCyclePos) {
            mBreaths += 1;
            if (mBreaths >= mBreathTarget) {
                mSwing[mIdx] = HeartMonitor.swing();
                mIdx += 1;
                if (mIdx >= mHalf.size()) {
                    finish();
                    return;
                }
                Cues.holdFull();   // brief cue between candidates
                startCandidate();
                WatchUi.requestUpdate();
                return;
            }
        }
        mLastCyclePos = pos;

        // first half = inhale, second half = exhale
        var halfMs = cycleMs / 2;
        if (pos < halfMs) {
            var p = pos.toFloat() / halfMs;
            mRadius = mRMin + (mRMax - mRMin) * Util.easeInOut(p);
        } else {
            var p = (pos - halfMs).toFloat() / halfMs;
            mRadius = mRMax - (mRMax - mRMin) * Util.easeInOut(p);
        }

        keepLit(System.getTimer() - mShowMs);
        WatchUi.requestUpdate();
    }

    // ---- Screen keep-alive --------------------------------------------------
    // Same rationale as SessionView: this is a foreground watch app, not a watch
    // face, so the WatchFace sleep contract does not apply and our 50ms timer
    // keeps running. We re-pulse the backlight (~every 8s) so the orb stays
    // visible; burn-in protection may throw, which we catch and then rely on
    // the positional dither.
    function keepLit(elapsed) {
        if (mLitGaveUp) { return; }
        if (!(Attention has :backlight)) { mLitGaveUp = true; return; }
        if (elapsed - mLastLitMs < 8000) { return; }
        mLastLitMs = elapsed;
        try {
            Attention.backlight(true);
        } catch (e) {
            mLitGaveUp = true;
        }
    }

    // ---- Burn-in dither -----------------------------------------------------
    // +/-3px, ~30s period, X/Y 90 degrees out of phase (tiny circular walk).
    // Driven by ms since onShow so it is continuous across candidate restarts.
    function ditherX() {
        var elapsed = System.getTimer() - mShowMs;
        var a = (elapsed.toFloat() / 30000.0) * (2.0 * Util.PI);
        return (Math.sin(a) * 3.0).toNumber();
    }
    function ditherY() {
        var elapsed = System.getTimer() - mShowMs;
        var a = (elapsed.toFloat() / 30000.0) * (2.0 * Util.PI) + (Util.PI / 2.0);
        return (Math.sin(a) * 3.0).toNumber();
    }

    // Inert for a foreground View (these are WatchFace callbacks) but defined
    // defensively: returning false asks to keep animating / stay high-power.
    function onEnterSleep() {
        mLastLitMs = -100000;
        return false;
    }

    function onExitSleep() {
        mLastLitMs = -100000;
        WatchUi.requestUpdate();
    }

    function finish() {
        mDone = true;
        if (mTimer != null) {
            mTimer.stop();
            mTimer = null;
        }
        HeartMonitor.stop();

        // seed at 0 (not -1) so a flat/zero-swing result (the common wrist case)
        // leaves bi at the 5.5/min default rather than picking the fastest pace
        var best = 0;
        var bi = 1;  // default to 5.5/min
        for (var i = 0; i < mSwing.size(); i += 1) {
            if (mSwing[i] > best) {
                best = mSwing[i];
                bi = i;
            }
        }
        mBestBpm = mBpm[bi];
        Settings.setPaceSeconds(mHalf[bi]);
        Cues.done();
        WatchUi.requestUpdate();
    }

    function onUpdate(dc) {
        dc.setColor(Theme.BG, Theme.BG);
        dc.clear();
        if (dc has :setAntiAlias) { dc.setAntiAlias(true); }
        var w = dc.getWidth();
        var h = dc.getHeight();

        // ---- burn-in dither: +/-3px walk applied to everything drawn ----
        var dx = ditherX();
        var dy = ditherY();
        var cx = (w / 2) + dx;
        var ccx = mCx + dx;
        var ccy = mCy + dy;

        // ---- result screen: the chosen resonance pace ----
        if (mDone) {
            var g1 = Theme.toward(Theme.FULL, 0x000000, 80);
            var g2 = Theme.toward(Theme.FULL, 0x000000, 55);
            dc.setColor(g1, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(ccx, ccy, mRMin + 28);
            dc.setColor(g2, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(ccx, ccy, mRMin + 14);

            var V = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
            dc.setColor(Theme.ACCENT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, h * 0.26 + dy, Graphics.FONT_SMALL, "Pace set", V);
            dc.setColor(Theme.LIT_MINT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, h * 0.46 + dy, Graphics.FONT_NUMBER_MEDIUM, mBestBpm.format("%.1f"), V);
            dc.setColor(Theme.INK_DIM, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, h * 0.62 + dy, Graphics.FONT_XTINY, "breaths a minute", V);
            dc.drawText(cx, h * 0.78 + dy, Graphics.FONT_XTINY, "Matched to your heartbeat", V);
            return;
        }

        // ---- live "finding your pace" breathing orb ----
        var span = mRMax - mRMin;
        var frac = (span > 0) ? (mRadius - mRMin).toFloat() / span : 0.0;
        if (frac < 0.0) { frac = 0.0; }
        if (frac > 1.0) { frac = 1.0; }
        var coreLive = Theme.breathColor(frac);

        // Faded + dithered guide ring (no longer a static full-bright circle).
        dc.setColor(Theme.toward(Theme.GUIDE, 0x000000, 45), Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawCircle(ccx, ccy, mRMax);

        var halo = 10 + (8.0 * frac).toNumber();
        dc.setColor(Theme.toward(coreLive, 0x000000, 70), Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(ccx, ccy, mRadius + halo * 2);
        dc.setColor(Theme.toward(coreLive, 0x000000, 40), Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(ccx, ccy, mRadius + halo);

        dc.setColor(coreLive, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(ccx, ccy, mRadius);

        if (frac > 0.18) {
            dc.setColor(Theme.toward(coreLive, Theme.LIT_MINT, (100.0 * frac).toNumber()), Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(ccx, ccy, (mRadius * (0.30 + 0.20 * frac)).toNumber());
        }
        dc.setPenWidth(1);

        var Vc = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        dc.setColor(Theme.INK_SOFT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.07).toNumber() + dy, Graphics.FONT_XTINY, "Finding your pace", Vc);
        dc.setColor(Theme.INK_DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(ccx, ccy + 16, Graphics.FONT_XTINY,
            "Try " + (mIdx + 1).toString() + " of 4", Vc);

        var hr = HeartMonitor.currentHr;
        dc.drawText(cx, (h * 0.93).toNumber() + dy, Graphics.FONT_XTINY,
            (hr == null ? "--" : hr.toString()) + " bpm", Vc);
    }
}

class CalibrationDelegate extends WatchUi.BehaviorDelegate {
    function initialize() {
        BehaviorDelegate.initialize();
    }

    function onBack() {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        return true;
    }
}
