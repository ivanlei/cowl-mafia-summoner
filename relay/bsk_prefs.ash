// What the busking page remembers about itself, written where KoLmafia keeps it.
//
// A copy of sms_prefs.ash's and mt_prefs.ash's shape rather than a shared endpoint, and
// deliberately, for the reason those two state: the whole safety property of all three files
// is that NOTHING HERE TAKES A PREFERENCE NAME FROM THE REQUEST. A relay script is reachable
// from any page open in the browser, so a `name=`/`value=` endpoint would be a way for
// anything at all to write any of KoLmafia's settings. Each field is read by its own name and
// written only as one of two literals -- which is also what keeps a stray newline out of the
// settings file, where a preference is one line in one.
//
// SMALLER THAN ITS TWO SIBLINGS, because this page's settings are not saved from the browser
// at all: the gear scope, the two prices and the two tickboxes are written server-side by
// bskApplyForm() when the Apply button posts the form, so they were already remembered with
// no script running. Folds are the only thing a reader changes without submitting anything,
// and so the only thing left for an endpoint to write.
//
// NO pwd. The two siblings send one and neither reads it -- a relay script is served to the
// browser that KoLmafia itself opened, and the hash authenticates nothing here. Sending it
// would only write the session's hash into the gCLI log on every fold.
//
// It answers JSON for the same reason its siblings do: the page's own script is the only
// caller, and a half-finished HTML page is a worse way to say a save did not happen.

import "relay/bsk_relay.ash";

// A fold, by its field. The three are read identically and the defaults live on the page in
// its bskBoxOpen() calls, not here: this endpoint only ever writes what the page actually
// sent, so a box the page did not mention keeps whatever it had.
void bskSaveFold(string [string] f, string field, string pref) {
	if (f contains field) {
		set_property(pref, f[field] == "1" ? "true" : "false");
	}
}

void main() {
	string [string] f = form_fields();

	bskSaveFold(f, "head", BSK_PREF_HEAD);
	bskSaveFold(f, "results", BSK_PREF_RESULTS);
	bskSaveFold(f, "outfit", BSK_PREF_OUTFIT);

	write("{\"ok\":true}");
}
