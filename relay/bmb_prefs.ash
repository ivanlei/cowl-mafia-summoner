// What Burgle my Beagle remembers, written where KoLmafia keeps it.
//
// A copy of sms_prefs.ash's shape rather than a shared endpoint, and deliberately: the whole
// safety property of both files is that NOTHING HERE TAKES A PREFERENCE NAME FROM THE REQUEST.
// A relay script is reachable from any page open in the browser, so a `name=`/`value=` endpoint
// would be a way for anything at all to write any of KoLmafia's settings. Each field is read by
// its own name and written only after it has been checked -- which is also what keeps a stray
// newline out of the settings file, where a preference is one line in one. Generalising the two
// into one endpoint that took the name would throw that away to save thirty lines.
//
// It answers JSON for the same reason its sibling does: the page's own script is the only
// caller, and a half-finished HTML page is a worse way to say a save did not happen.

import "relay/bmb_data.ash";

// smsCleanTicks and smsClamp live in sms_data.ash beside the preference names: a test can reach
// them there, and this file has a main() of its own that a test cannot import around.

// A tick, by its field. Every one of the six is read the same way and the defaults live in
// bmbTake(), not here: this endpoint only ever writes what the page actually sent.
void bmbSaveTick(string [string] f, string field, string pref) {
	if (f contains field) {
		set_property(pref, f[field] == "1" ? "true" : "false");
	}
}

void main() {
	string [string] f = form_fields();

	// One field per box.
	if (f contains "head") {
		set_property(BMB_PREF_HEAD, f["head"] == "1" ? "true" : "false");
	}
	if (f contains "takes") {
		set_property(BMB_PREF_TAKES, f["takes"] == "1" ? "true" : "false");
	}
	if (f contains "filters") {
		set_property(BMB_PREF_FILTERS, f["filters"] == "1" ? "true" : "false");
	}
	if (f contains "drops") {
		set_property(BMB_PREF_DROPS, f["drops"] == "1" ? "true" : "false");
	}

	if (f contains "ticks") {
		set_property(BMB_PREF_TICKS, smsCleanTicks(f["ticks"]));
	}
	if (f contains "item") {
		set_property(BMB_PREF_ITEM, smsClamp(f["item"], -100, 10000));
	}
	// The same ceiling as the sibling's kills field, and for the same reason -- a number this
	// side of absurd that no arithmetic can overflow. Nobody has 9,999 heists; a sixth one
	// already costs 630 wins.
	if (f contains "heists") {
		set_property(BMB_PREF_HEISTS, smsClamp(f["heists"], 0, 9999));
	}
	if (f contains "source") {
		// One of the two the page has, never whatever arrived: an unknown source would read as
		// "not mafia" everywhere it is tested and so would silently mean Irrat's prices.
		set_property(BMB_PREF_SOURCE, f["source"] == "mafia" ? "mafia" : "irrat");
	}

	bmbSaveTick(f, "fixed", BMB_PREF_FIXED);
	bmbSaveTick(f, "pp", BMB_PREF_PP);
	bmbSaveTick(f, "quest", BMB_PREF_QUEST);
	bmbSaveTick(f, "cond", BMB_PREF_COND);
	bmbSaveTick(f, "nopp", BMB_PREF_NOPP);
	bmbSaveTick(f, "ultrarare", BMB_PREF_UR);

	write("{\"ok\":true}");
}
