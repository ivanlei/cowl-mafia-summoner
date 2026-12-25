// What the page remembers, written where KoLmafia keeps it.
//
// The page used to remember its settings in the browser's localStorage. A preference is the
// better place for the same reason the catalogue's caches are files rather than a browser's: it
// follows the character instead of the browser, so the page opens the same way in a second
// window and in KoLmafia's own browser, and it is a thing a person can read and change in
// KoLmafia itself. See "what the page remembers" in sms_data.ash for the names.
//
// NOTHING HERE TAKES A PREFERENCE NAME FROM THE REQUEST. A relay script is reachable from any
// page open in the browser, so a `name=`/`value=` endpoint would be a way for anything at all to
// write any of KoLmafia's settings. Each one is read from its own field, by name, and
// written only after it has been checked -- which is also what keeps a stray newline out of the
// settings file, since a preference is one line in one.
//
// It answers JSON for the same reason sms_bank.ash does: the page's own script is the only
// caller, and a half-finished HTML page is a worse way to say a save did not happen.

import "relay/sms_data.ash";

// smsCleanTicks and smsClamp, which are what "checked" means below, live in sms_data.ash beside
// the preference names themselves: a test can reach them there, and this file has a main() of
// its own that a test cannot import around.

void main() {
	string [string] f = form_fields();

	// One field per box, each named here: see the top of this file for why none of them is a
	// preference NAME arriving in the request.
	if (f contains "open") {
		set_property(SMS_PREF_OPEN, f["open"] == "1" ? "true" : "false");
	}
	if (f contains "head") {
		set_property(SMS_PREF_HEAD, f["head"] == "1" ? "true" : "false");
	}
	if (f contains "monsters") {
		set_property(SMS_PREF_MONSTERS, f["monsters"] == "1" ? "true" : "false");
	}
	if (f contains "ticks") {
		set_property(SMS_PREF_TICKS, smsCleanTicks(f["ticks"]));
	}
	if (f contains "item") {
		set_property(SMS_PREF_ITEM, smsClamp(f["item"], -100, 10000));
	}
	if (f contains "kills") {
		set_property(SMS_PREF_KILLS, smsClamp(f["kills"], 0, 9999));
	}
	if (f contains "cond") {
		set_property(SMS_PREF_COND, f["cond"] == "1" ? "true" : "false");
	}
	if (f contains "source") {
		// One of the two the page has, never whatever arrived: an unknown source would read as
		// "not mafia" everywhere it is tested and so would silently mean Irrat's prices.
		set_property(SMS_PREF_SOURCE, f["source"] == "mafia" ? "mafia" : "irrat");
	}

	// Sweet Synthesis's two, each from its own field like every one above it.
	if (f contains "synticks") {
		set_property(SYN_PREF_TICKS, smsCleanTicks(f["synticks"]));
	}
	if (f contains "synsort") {
		set_property(SYN_PREF_SORT, smsCleanSort(f["synsort"]));
	}

	// Summon Clip Art's two, each from its own field like every one above it.
	if (f contains "clpticks") {
		set_property(CLP_PREF_TICKS, smsCleanTicks(f["clpticks"]));
	}
	if (f contains "clpsort") {
		set_property(CLP_PREF_SORT, smsCleanSort(f["clpsort"]));
	}

	write("{\"ok\":true}");
}
