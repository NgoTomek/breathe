using Toybox.WatchUi;
using Toybox.Graphics;
using Toybox.Lang;

//
// GlanceView — the at-a-glance preview shown in the glance carousel.
//
// The glance canvas is a short, wide rectangle (much wider than tall), so we
// lay things out left-aligned with a small mint accent bar on the leading
// edge that echoes the breathing orb's light. One cheap onUpdate pass, no
// timer, no sensors — glances are memory- and battery-constrained.
//
// Reads lifetime session count + last calm score from Settings. Both are
// null until the very first completed session, so we degrade to a gentle
// invitation copy in that case.
//
class GlanceView extends WatchUi.GlanceView {

    function initialize() {
        GlanceView.initialize();
    }

    function onUpdate(dc) {
        // ---- base wipe ----
        dc.setColor(Theme.BG, Theme.BG);
        dc.clear();
        if (dc has :setAntiAlias) { dc.setAntiAlias(true); }

        var w = dc.getWidth();
        var h = dc.getHeight();
        var cy = h / 2;

        // ---- leading mint accent bar (a sliver of the orb's glow) ----
        var barW = 4;
        dc.setColor(Theme.ACCENT, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(0, (h * 0.18).toNumber(), barW, (h * 0.64).toNumber());

        var xText = barW + 10;

        // ---- title (LEFT|VCENTER so the y is a true center) ----
        var L = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
        dc.setColor(Theme.ACCENT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(xText, h * 0.32, Graphics.FONT_SMALL, "Resonance", L);

        // ---- persisted stats (null-safe) ----
        var sessions = Settings.getSessions();   // null/0 before first session
        var lastCalm = Settings.getLastCalm();    // null before first session

        if (sessions == null || sessions == 0) {
            // No history yet — a single gentle invite (the pip signals tappable).
            dc.setColor(Theme.INK_SOFT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(xText, h * 0.72, Graphics.FONT_XTINY, "Take a breath", L);
        } else if (lastCalm != null) {
            // One status line: 'last calm N', tinted toward mint by how calm.
            var pct = lastCalm;
            if (pct < 0)   { pct = 0; }
            if (pct > 100) { pct = 100; }
            dc.setColor(Theme.toward(Theme.INK_DIM, Theme.FULL, pct), Graphics.COLOR_TRANSPARENT);
            dc.drawText(xText, h * 0.72, Graphics.FONT_XTINY,
                "last calm " + lastCalm.toString(), L);
        } else {
            // History but no calm score yet — lifetime sessions (correct plural).
            var sessTxt = sessions.toString()
                + (sessions == 1 ? " session" : " sessions");
            dc.setColor(Theme.INK_SOFT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(xText, h * 0.72, Graphics.FONT_XTINY, sessTxt, L);
        }

        // ---- trailing "tap to breathe" affordance dot on the right edge ----
        // A small lit pip hints the glance is tappable into the full app.
        dc.setColor(Theme.LIT_MINT, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(w - 10, cy, 3);
    }
}
