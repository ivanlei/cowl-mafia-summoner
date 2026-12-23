// relay_Maximizer_New.ash -- the Modifier Maximizer, on a page of its own.
//
// KoLmafia's maximizer has a window in the Swing client and a CLI command, and
// nothing in the relay browser. This is the window, drawn where you are
// playing: the expression, the equipment scope, the price controls, the
// filters, the list of suggestions and its two buttons.
//
// KoLmafia lists any relay/relay_<Name>.ash in the relay browser's top menu
// with the underscores read as spaces, so THE FILENAME IS THE PAGE'S NAME. This
// one is "_New" while a page of the same name is still installed from
// elsewhere; both repositories install into one relay folder, so two files
// cannot share a name. It takes its real name once the other is retired.
//
// The page is drawn by mxr.js from the settings written into it here; mxr_run
// .ash and mxr_exec.ash do the work when you click, and mxr_prefs.ash
// remembers what you folded.
import "relay/mxr_relay.ash";

void main() {
	buffer out;

	out.append("<html>\n<head>\n");
	out.append("<title>Maximizer</title>\n");
	// Said rather than guessed: KoLmafia's relay server puts no charset on what
	// it serves, and a suggestion's text carries item names with entities and
	// this page's own em dashes.
	out.append("<meta charset='utf-8'>\n");
	out.append("<meta name='viewport' content='width=device-width, initial-scale=1'>\n");
	// The project's one stylesheet. Its `sms-` prefix names the project rather
	// than the page, which is why this page's own rules live in it under an
	// `mxr-` prefix instead of in a second file holding the same tokens and the
	// same geometry twice.
	out.append(smsStyleLink("sms.css") + "\n");
	out.append("</head>\n<body>\n<div id='mxr' class='mxr-page'>\n");

	// THE TWO SECTIONS ARE WRITTEN HERE AND FILLED BY THE SCRIPT. They are
	// markup rather than something mxr.js builds, so that there is one copy of
	// that shape in the repository and so that the folds work with no script at
	// all. What goes inside each is the script's, which is where this page's
	// contents have always come from.
	//
	// No heading of this page's own beside the first bar: that bar carries the
	// page's name, so an <h1> above it would be the page named twice.
	smsBoxStart(out, "mxr-controls-box", "Modifier Maximizer",
		smsBoxOpen(MXR_PREF_CONTROLS, true), true);
	out.append("<div id='mxr-controls'></div>\n");
	smsBoxEnd(out);

	smsBoxStart(out, "mxr-results-box", "Results",
		smsBoxOpen(MXR_PREF_RESULTS, true), false);
	out.append("<div id='mxr-results'></div>\n");
	smsBoxEnd(out);

	out.append("<script type='application/json' id='mxr-data'>");
	// Nothing in it can close the script element early. The only free text is
	// the recent expressions, and smsJson() escapes "<" by its number anyway.
	out.append(mxrPageJson());
	out.append("</script>\n");

	// BEFORE mxr.js, AND IN THIS ORDER. The page builds its own select of recent
	// expressions and wants the box over it in the same breath, so it calls
	// window.smsCombo() rather than waiting for that file's observer -- which
	// means the function has to exist by then, and sms_combo.js wants
	// sms_match.js's flattening before it.
	out.append(smsScriptTag("sms_match.js") + "\n");
	out.append(smsScriptTag("sms_combo.js") + "\n");
	out.append(smsScriptTag("mxr.js") + "\n");
	out.append("</div>\n</body>\n</html>\n");
	out.write();
}
