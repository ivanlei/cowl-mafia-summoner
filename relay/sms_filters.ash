// sms_filters.ash -- the ticks a page narrows its table with.
//
// Three writers: a group of ticks whose token is the slug of its label, the same
// for a group whose token is not, and one sub-heading's worth inside a tall
// group. They write markup and read a set of what was ticked; which rows a tick
// then keeps or drops is the page's own business and is written down in the
// page's own file.
//
// WHY THIS IS A FILE AND NOT A THIRD COPY. Summon my Summoner wrote these, and
// Meowster Thief then carried them across by hand -- identical bodies, the
// prefix on the names swapped, and ONE real difference: the Summoner's take a
// `tall` flag for the scrolling multi-column list its hundred-odd places need,
// and Meowster Thief's dropped it because its groups are short. A third page
// wanting filters is the point at which copying again stops being defensible,
// so the two copies are this one, with `tall` kept and passed false by the page
// that has no tall group.
//
// NOT A PORT OF ANYTHING. The library this project's other pages came from
// draws filters as a button carrying a badge of how many are on, with a popover
// panel behind it -- 276 lines plus 349 more of popover placement. This project
// settled a different answer, and settled it deliberately: KoL's own section
// box, a <details> whose blue bar carries THE NAME AND NOTHING ELSE, folding
// with no script at all. What a badge would have said is already on the page, in
// the tally line that says how many rows are showing. So nothing was ported
// here; what existed twice was simply put in one place.
//
// The tick parsing (smsPickedTicks, smsTicked) and the slug (smsSlug) are in
// sms_data.ash, where both pages already read them from.

import "relay/sms_data.ash";

// --- the filters ---------------------------------------------------------------------------------

// One group of ticks, from a count per value. Nothing ticked means the group
// does not narrow anything, which is what lets a group hold a hundred places
// without the page opening with a hundred decisions already made.
void smsFilterGroup(buffer out, string heading, string prefix, int [string] counts, boolean tall,
	boolean [string] picked) {
	if (count(counts) == 0) return;
	out.append("<div class='sms-group'><div class='sms-group-head'>" + heading + "</div>\n");
	out.append("<div class='sms-ticks" + (tall ? " sms-ticks-tall" : "") + "'>\n");
	// The columns live INSIDE the scrolling box, never on it: see sms.css, where putting both on
	// one element sent 78 of the 106 places off the right-hand side with nothing to say so.
	if (tall) out.append("<div class='sms-ticks-cols'>\n");
	// An int-keyed-by-string map comes out of KoLmafia in key order, which is the
	// order a reader looks for a name in.
	foreach label, n in counts {
		string token = prefix + "-" + smsSlug(label);
		out.append("<label class='sms-tick'><input type='checkbox' class='sms-f' value='"
			+ token + "'" + smsTicked(picked, token) + "> " + smsAttr(label)
			+ " <span class='sms-count'>" + n + "</span></label>\n");
	}
	if (tall) out.append("</div>\n");
	out.append("</div></div>\n");
}

// The same thing for a group whose token is NOT the slug of its label.
//
// smsFilterGroup derives the token from the label, which is right wherever the ROW derives its
// token the same way from the same text, as the places do. The flags do
// not: a row says " fl-boss" and the label beside the tick is prose, so deriving the tick's
// token from "can be instakilled" produced fl-can-be-instakilled against a row carrying
// fl-instakill, and every tick in that group matched nothing at all. Counts come in keyed by the
// token, with the prose alongside, so the two halves cannot drift again -- and
// tests/sms.test.js pins that the tokens here are exactly the ones smsFacets writes.
void smsFilterGroupTokens(buffer out, string heading, string prefix, int [string] counts,
	string [string] labels, boolean tall, boolean [string] picked) {
	if (count(counts) == 0) return;
	out.append("<div class='sms-group'><div class='sms-group-head'>" + heading + "</div>\n");
	out.append("<div class='sms-ticks" + (tall ? " sms-ticks-tall" : "") + "'>\n");
	// The columns live INSIDE the scrolling box, never on it: see sms.css, where putting both on
	// one element sent 78 of the 106 places off the right-hand side with nothing to say so.
	if (tall) out.append("<div class='sms-ticks-cols'>\n");
	foreach token, n in counts {
		string label = labels contains token ? labels[token] : token;
		out.append("<label class='sms-tick'><input type='checkbox' class='sms-f' value='"
			+ prefix + "-" + token + "'" + smsTicked(picked, prefix + "-" + token) + "> "
			+ smsAttr(label) + " <span class='sms-count'>" + n + "</span></label>\n");
	}
	if (tall) out.append("</div>\n");
	out.append("</div></div>\n");
}

// One sub-heading's worth of place ticks. Tokens from the slug of the label, exactly as
// smsFilterGroup derives them, since a place's row derives its own the same way.
void smsPlaceCluster(buffer out, string prefix, string heading, int [string] counts,
	boolean [string] picked) {
	out.append("<div class='sms-places'><div class='sms-sub-head'>" + smsAttr(heading)
		+ "</div>\n");
	foreach label, n in counts {
		string token = prefix + "-" + smsSlug(label);
		out.append("<label class='sms-tick'><input type='checkbox' class='sms-f' value='"
			+ token + "'" + smsTicked(picked, token) + "> " + smsAttr(label)
			+ " <span class='sms-count'>" + n + "</span></label>\n");
	}
	out.append("</div>\n");
}

// The places, which are ONE group to the filter and sub-headed inside it.
//
// One group because a monster lives in one or two places: split into two groups, a tick from
// each would be ANDed and ask for a monster in both. Sub-headed because a hundred-odd names in
// one alphabetical strip is a thing to scroll rather than to read, and the root of each place's
// chain -- which smsZonePlaces leaves out of the names on purpose -- is the division already in
// the data. See smsPlaceRoots.
