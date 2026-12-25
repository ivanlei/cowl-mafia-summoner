// Checks the markup the shared filter writers emit -- the ticks a page narrows its table with.
//
// WHY THIS EXISTS AT ALL: these writers were copied by hand between two pages before they were
// one file, and nothing in the repository exercised them. The one bug the copies already had
// between them is the one worth pinning -- a tick's token is derived one way in one writer and
// handed in ready-made in the other, and a tick whose token does not match the token its row
// carries matches NOTHING, silently. A filter that quietly selects no rows looks like a filter
// with nothing to select.
//
// It writes into a buffer and reads nothing but its arguments -- no account, no game data -- so
// it is safe to run inside the KoLmafia that is playing the day:
//
//     call scripts/sms_filters.test.ash

import "relay/sms_filters.ash";

int filter_failures = 0;

void check(boolean ok, string what) {
	if (ok) {
		print("  ok   " + what);
	} else {
		print("  FAIL " + what, "red");
		filter_failures = filter_failures + 1;
	}
}

string tickGroup(string heading, string prefix, int [string] counts, boolean tall,
	boolean [string] picked) {
	buffer out;
	smsFilterGroup(out, heading, prefix, counts, tall, picked);
	return out.to_string();
}

string tokenGroup(string heading, string prefix, int [string] counts, string [string] labels,
	boolean tall, boolean [string] picked) {
	buffer out;
	smsFilterGroupTokens(out, heading, prefix, counts, labels, tall, picked);
	return out.to_string();
}

void main() {
	print("sms filters:");

	int [string] places;
	places["The Haunted Pantry"] = 7;
	places["Noob Cave"] = 2;
	boolean [string] none;

	string g = tickGroup("Where", "pl", places, false, none);

	// --- the token, which is the whole ballgame ------------------------------------------

	check(g.contains_text("value='pl-the-haunted-pantry'"),
		"a tick's token is its prefix and the slug of its label");
	check(g.contains_text("> The Haunted Pantry "),
		"while the label beside it stays the prose it was");
	check(g.contains_text("<span class='sms-count'>7</span>"),
		"and the count comes along, so a group says how much each tick is worth");

	// --- ticked and not ------------------------------------------------------------------

	boolean [string] picked;
	picked["pl-noob-cave"] = true;
	string p = tickGroup("Where", "pl", places, false, picked);
	check(p.contains_text("value='pl-noob-cave' checked"),
		"a tick that was picked comes back checked");
	check(!p.contains_text("value='pl-the-haunted-pantry' checked"),
		"and one that was not does not");

	// --- a group with nothing in it -------------------------------------------------------
	//
	// Not an empty box: nothing at all. A heading with no ticks under it is a reader asking
	// what happened to the list.
	int [string] empty;
	string [string] noneLabels;
	check(tickGroup("Where", "pl", empty, false, none) == "",
		"a group with no values to offer is not drawn");
	check(tokenGroup("Also", "fl", empty, noneLabels, false, none) == "",
		"and neither is a token group with none");

	// --- the tall variant -------------------------------------------------------------------
	//
	// The difference the two hand-copies disagreed about: one page's groups scroll in columns
	// and the other's do not. The columns live INSIDE the scrolling box, never on it.
	string tall = tickGroup("Where", "pl", places, true, none);
	check(tall.contains_text("sms-ticks sms-ticks-tall"),
		"a tall group says so on the box that scrolls");
	check(tall.contains_text("<div class='sms-ticks sms-ticks-tall'>\n<div class='sms-ticks-cols'>"),
		"with the columns nested inside it rather than on it");
	check(!g.contains_text("sms-ticks-cols"),
		"and a short group has no columns at all");
	check(count(tall.split_string("</div>")) == count(g.split_string("</div>")) + 1,
		"which is exactly one more element than the short one closes");

	// --- the group whose token is NOT its label's slug ---------------------------------------
	//
	// THE BUG THIS PINS, which really happened: a row says "fl-instakill" while the prose beside
	// the tick reads "can instakill", so deriving the token from the label gave
	// fl-can-instakill and every tick in the group matched no rows whatsoever. The counts come
	// in keyed by the token with the prose alongside, so the two halves cannot drift apart.
	int [string] flags;
	flags["instakill"] = 4;
	string [string] labels;
	labels["instakill"] = "can instakill";
	string t = tokenGroup("Also", "fl", flags, labels, false, none);
	check(t.contains_text("value='fl-instakill'"),
		"the token is the key, NOT the slug of the prose beside it");
	check(t.contains_text("> can instakill "),
		"and the prose is still what the reader sees");
	check(!t.contains_text("fl-can-instakill"),
		"so the tick cannot spell its own token differently from the row it must match");

	// A key with no prose supplied falls back to the key, rather than drawing a tick with no
	// label at all.
	int [string] bare;
	bare["boss"] = 1;
	string [string] noLabels;
	check(tokenGroup("Also", "fl", bare, noLabels, false, none).contains_text("> boss "),
		"a token with no prose given shows the token, not an unlabelled box");

	// --- a label that would break the markup it sits in ---------------------------------------
	int [string] nasty;
	nasty["Bob's \"place\""] = 1;
	string n = tickGroup("Where", "pl", nasty, false, none);
	check(!n.contains_text("\"place\""),
		"a quote in a label is escaped, so it cannot end the attribute it sits in");

	if (filter_failures == 0) {
		print("sms filters: all checks passed", "green");
	} else {
		print("sms filters: " + filter_failures + " FAILED", "red");
	}
}
