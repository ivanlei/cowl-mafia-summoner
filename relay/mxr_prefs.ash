// mxr_prefs.ash -- remembers what you folded on the Maximizer page.
//
// Two sections and, inside the results, one group per filter. The browser posts
// here as a section opens or shuts; see mxr.js.
//
// NOTHING TAKES A PREFERENCE NAME FROM THE REQUEST, which is the whole shape of
// this file and the reason it is not three lines long. A relay script answers
// any page in the browser that asks it, so an endpoint reading name= and value=
// from the request would let anything on the internet write any KoLmafia setting
// this install has. Each field is read by its own name and written to a name
// spelled in mxr_relay.ash.
//
// NO PWD. Neither sibling page's save endpoint reads the one it is sent, and
// sending one would write the session hash into the gCLI log on every fold. The
// worst a page that forged one of these can do is fold a section of yours.
import "relay/mxr_relay.ash";

void mxrSaveFold(string [string] f, string field, string pref) {
	if (f contains field) {
		set_property(pref, f[field] == "1" ? "true" : "false");
	}
}

void main() {
	string [string] f = form_fields();
	mxrSaveFold(f, "controls", MXR_PREF_CONTROLS);
	mxrSaveFold(f, "results", MXR_PREF_RESULTS);

	// The groups inside the results, as the comma-separated list of kinds that
	// are SHUT. Only the names the page actually has filters for are kept, so
	// that this cannot be used to write arbitrary text into a preference.
	if (f contains "collapsed") {
		boolean [string] known;
		foreach i, name in mxrFilterNames() known[name] = true;
		string keep = "";
		foreach i, name in split_string(f["collapsed"], ",") {
			string clean = name.mxrTrim();
			if (!(known contains clean)) continue;
			keep += (keep == "" ? "" : ",") + clean;
		}
		set_property(MXR_PREF_COLLAPSED, keep);
	}

	write("{\"ok\":true}");
}
