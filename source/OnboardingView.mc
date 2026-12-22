using Toybox.WatchUi;
using Toybox.Graphics;
using Toybox.Lang;

//
// OnboardingView — shown once, on the very first launch.
//
// A single calm screen in the Theme palette: a small mint orb glyph, the app
// name, three one-line how-to tips, and a plain non-medical notice
// ("Not a medical device"). A tap or the select button dismisses it.
//
// On dismiss the delegate records the KEY_SEEN_INTRO flag and switches to the
// goal menu, so this view is replaced (not stacked) and Back from the menu
// exits the app exactly as it does on every subsequent launch.
//
// Static screen (no timer) — keeps it cheap and side-steps the module-method
// limitation entirely.
//
class OnboardingView extends WatchUi.View {

    function initialize() {
        View.initialize();
    }

    function onUpdate(dc) {
        dc.setColor(Theme.BG, Theme.BG);
        dc.clear();
        if (dc has :setAntiAlias) { dc.setAntiAlias(true); }

        var w  = dc.getWidth();
        var h  = dc.getHeight();
        var cx = w / 2;

        var V = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;

        // ---- little orb glyph up top: dim halo + lit mint core ----
        var orbY = (h * 0.13).toNumber();
        dc.setColor(Theme.toward(Theme.FULL, 0x000000, 78), Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, orbY, 18);
        dc.setColor(Theme.toward(Theme.FULL, 0x000000, 45), Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, orbY, 11);
        dc.setColor(Theme.LIT_MINT, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, orbY, 5);

        // ---- title (CENTER|VCENTER like every other line for even rhythm) ----
        dc.setColor(Theme.ACCENT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.27, Graphics.FONT_SMALL, "Resonance", V);

        // ---- three one-line tips, one calm sentence-case voice ----
        dc.setColor(Theme.INK_SOFT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.43, Graphics.FONT_XTINY, "Breathe with the orb", V);
        dc.drawText(cx, h * 0.55, Graphics.FONT_XTINY, "Close your eyes, feel the buzz", V);
        dc.drawText(cx, h * 0.67, Graphics.FONT_XTINY, "Set your own pace anytime", V);

        // ---- non-medical disclaimer (one line) ----
        dc.setColor(Theme.INK_DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.81, Graphics.FONT_XTINY, "Not a medical device", V);

        // ---- dismiss hint (sentence-case to match the rest) ----
        dc.setColor(Theme.ACCENT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 0.91, Graphics.FONT_XTINY, "Tap to begin", V);
    }
}

//
// OnboardingDelegate — any forward action (select button, tap, next-page,
// or back) accepts the intro: it records the flag and replaces this view with
// the goal menu so the menu becomes the de-facto root.
//
class OnboardingDelegate extends WatchUi.BehaviorDelegate {

    function initialize() {
        BehaviorDelegate.initialize();
    }

    function dismiss() as Lang.Boolean {
        Settings.setSeenIntro(true);
        WatchUi.switchToView(MenuFlow.rootMenu(), new GoalMenuDelegate(), WatchUi.SLIDE_LEFT);
        return true;
    }

    function onSelect() {
        return dismiss();
    }

    // Touch devices (e.g. fr265 AMOLED): a tap also dismisses.
    function onTap(clickEvent) {
        return dismiss();
    }

    function onNextPage() {
        return dismiss();
    }

    function onBack() {
        return dismiss();
    }
}
