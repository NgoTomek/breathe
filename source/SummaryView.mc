using Toybox.WatchUi;
using Toybox.Graphics;
using Toybox.Lang;

//
// SummaryView — post-session results. Shows real HRV (RMSSD) if a chest strap
// fed genuine beat-to-beat data this session, otherwise the HR-trend calm score.
//
class SummaryView extends WatchUi.View {

    var mProtocol;
    var mElapsedMs;
    var mBreaths;

    function initialize(protocol, elapsedMs, breaths) {
        View.initialize();
        mProtocol = protocol;
        mElapsedMs = elapsedMs;
        mBreaths = breaths;
    }

    function onUpdate(dc) {
        dc.setColor(Theme.BG, Theme.BG);
        dc.clear();
        if (dc has :setAntiAlias) { dc.setAntiAlias(true); }
        var cx = dc.getWidth() / 2;
        var h = dc.getHeight();
        var V = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;

        // Airy single column: title -> big number -> label -> what it means ->
        // one support line -> honest source. Each y is a true visual center.

        // ---- title ----
        dc.setColor(Theme.ACCENT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.15, Graphics.FONT_SMALL, "Nice work", V);

        // ---- hero number + the plain line that explains it ----
        var heroValue;
        var heroLabel;
        var explain;
        if (HeartMonitor.rrReal) {
            heroValue = HeartMonitor.rmssd.format("%d");
            heroLabel = "HRV (ms)";
            explain = "higher means calmer";
        } else {
            heroValue = HeartMonitor.calmScore().toString();
            heroLabel = "Calm score";
            explain = "heart settled " + HeartMonitor.drop().toString() + " bpm";
        }

        dc.setColor(Theme.LIT_MINT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.38, Graphics.FONT_NUMBER_MEDIUM, heroValue, V);
        dc.setColor(Theme.INK_SOFT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.53, Graphics.FONT_XTINY, heroLabel, V);
        dc.setColor(Theme.INK_DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.65, Graphics.FONT_XTINY, explain, V);

        // ---- one support line: breaths in time ----
        var mins = mElapsedMs / 60000;
        var secs = (mElapsedMs / 1000) % 60;
        var support = mBreaths.toString() + " breaths in "
            + mins.format("%d") + ":" + secs.format("%02d");
        dc.drawText(cx, h * 0.78, Graphics.FONT_XTINY, support, V);

        // ---- honest source ----
        var caption = HeartMonitor.rrReal ? "from chest strap" : "wrist estimate";
        dc.drawText(cx, h * 0.90, Graphics.FONT_XTINY, caption, V);
    }
}

// Back returns toward the menus.
class SummaryDelegate extends WatchUi.BehaviorDelegate {
    function initialize() {
        BehaviorDelegate.initialize();
    }

    function onBack() {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        return true;
    }
}
