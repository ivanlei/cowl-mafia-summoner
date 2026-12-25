// relay_Fax.ash -- the fax bots, on a page of its own.
//
// KoLmafia has a window for this in the Swing client and nothing at all in the
// relay browser, so getting a fax while you are playing means either leaving the
// game to go and drive the desktop client or remembering how a monster's name is
// spelled at the CLI. This is that window, drawn where you play: every monster
// both bots will send, searchable, with what the machine can do today.
//
// KoLmafia lists any relay/relay_<Name>.ash in the relay browser's top menu, so
// this one arrives as "Fax". fax_relay.ash reads the lists KoLmafia has already
// downloaded, fax.js draws them, and fax_request.ash does the asking.

import <sms_data.ash>
import <fax_relay.ash>

void main() {
	buffer out;

	out.append("<html>\n<head>\n");
	out.append("<title>Fax</title>\n");
	// A monster's name carries entities and the bots' own names carry more of
	// them than KoLmafia's do. KoLmafia's relay server puts no charset on what it
	// serves, so say it here or the browser guesses wrong -- and smsPlain() leans
	// on this, since it decodes a name to the real character rather than passing
	// the entity on.
	out.append("<meta charset='utf-8'>\n");
	out.append("<meta name='viewport' content='width=device-width, initial-scale=1'>\n");
	// The project's one stylesheet, not a file of this page's own. Its `sms-`
	// prefix names the project rather than the page, which is why this page's own
	// rules live in it under a `fax-` prefix instead of in a second file holding
	// the same tokens and the same geometry twice.
	out.append(smsStyleLink("sms.css") + "\n");
	out.append("</head>\n<body>\n<div id='fax'>\n");

	// THE SECTIONS ARE WRITTEN HERE AND FILLED BY THE SCRIPT, the way the
	// Maximizer's are: the bars are smsBoxStart's, so there is one copy of that
	// shape in the project, and what goes inside each is fax.js's, which is where
	// this page's contents have always come from.
	//
	// No <h1> of its own. The first bar IS the page's name -- smsBoxStart's last
	// argument asks for that -- and a heading above a bar is the page named twice.
	smsBoxStart(out, "fax-head", "Fax Machine", true, true);
	out.append("<div id='fax-machine'></div>\n");
	smsBoxEnd(out);

	smsBoxStart(out, "fax-monsters", "Monsters", true, false);
	out.append("<div id='fax-root'></div>\n");
	smsBoxEnd(out);

	out.append("<script type='application/json' id='fax-data'>");
	// Every "<" in here is already \u003c -- see faxJson() -- so nothing in a
	// bot's list can end this element early.
	out.append(faxPageJson());
	out.append("</script>\n");

	// AT THE FOOT, where everything they act on already exists.
	//
	// sms.js first: it carries the question this page asks before spending
	// anything (smsAsk) and the one window every wiki link on every page of ours
	// opens into.
	//
	// THEN sms_match.js AND sms_combo.js, IN THAT ORDER AND BEFORE fax.js. The
	// page builds its own category select and wants the box over it in the same
	// breath, so it calls window.smsCombo() itself rather than waiting for that
	// file's observer -- which means the function has to exist by then, and
	// sms_combo.js wants sms_match.js's flattening before it.
	out.append(smsScriptTag("sms.js") + "\n");
	out.append(smsScriptTag("sms_match.js") + "\n");
	out.append(smsScriptTag("sms_combo.js") + "\n");
	out.append(smsScriptTag("fax.js") + "\n");
	out.append("</div>\n</body>\n</html>\n");
	out.write();
}
