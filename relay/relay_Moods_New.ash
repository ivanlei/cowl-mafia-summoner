// relay_Moods_New.ash -- KoLmafia's moods, on a page of its own.
//
// KoLmafia lists any relay/relay_<Name>.ash in the relay browser's top menu, so
// this arrives as "Moods New", beside the older page of the same job while the
// two can be read against each other. The "_New" goes when that is done.
//
// What it is for. A mood is the list of triggers KoLmafia runs between
// adventures to keep your buffs up, and the only two places to see or change
// one are the Swing window and the gCLI -- neither of which is open on an iPad.
// So you can run a mood from a browser and never see what is in it. This shows
// what each mood holds, what those effects actually do, and lets you add or
// take away a spell.
//
// The reading is mds_relay.ash's, the changing is mds_do.ash's, and the row is
// the shape every page in this project that lists candidates uses -- sms-fold
// out of sms.css -- deliberately, so that improving the way a list of
// candidates reads improves every page rather than one of them. This file is
// the page: the controls, and the rows.
//
// Server-rendered, like the busking page beside it: the whole answer is in
// KoLmafia and there is nothing to ship to the browser to search. JavaScript
// here is for the four buttons and the line that answers them, not for drawing.
import "relay/mds_relay.ash";
import "relay/bsk_mods.ash";

// --- One trigger ------------------------------------------------------------

// A trigger as a row: the icon raising KoL's description, the name linking the
// wiki, what the effect does underneath, and -- for the kind this page edits --
// the spell, its cost, and a way to take it off.
//
// The same arrangement as every item row in this project: the picture is the
// floor, and everything else wraps beside it without moving it.
string mdsTriggerHtml(mdsInfo m, mdsTrigger t) {
	buffer out;
	out.append("<tr class='mds-item");
	if (t.kind == "broken") out.append(" mds-broken");
	out.append("'>");

	// An unconditional trigger has no effect and so no picture; the cell stays
	// so the text lines up with every other row's.
	out.append("<td class='mds-icon'>");
	if (t.eff != $effect[none]) {
		out.append("<a href='#' class='sms-desc' data-desc='" + t.eff.descid
			+ "' data-desc-kind='effect' title=\"" + smsAttr(smsPlain(t.eff.to_string()))
			+ "\"><img src='/images/itemimages/"
			+ (t.eff.image == "" ? "blank.gif" : t.eff.image) + "' alt=''></a>");
	}
	out.append("</td>");

	out.append("<td class='mds-what'>");

	if (t.eff != $effect[none]) {
		out.append("<b><a href=\"" + smsAttr(smsWikiSearch(t.eff.to_string()))
			+ "\" target='_blank'>" + smsAttr(smsPlain(t.eff.to_string())) + "</a></b>");
		if (have_effect(t.eff) > 0) out.append(" <span class='mds-dim'>(active)</span>");
	} else {
		out.append("<b>" + smsAttr(t.name == "" ? "always" : t.name) + "</b>");
	}

	// What the trigger DOES, which is not always "keep this up". Said in a word
	// because the three types read as opposites and a reader should not have to
	// know KoLmafia's vocabulary to tell them apart.
	if (t.type == "gain_effect") {
		out.append(" <span class='mds-kind'>remove it when you get it</span>");
	} else if (t.type == "unconditional") {
		out.append(" <span class='mds-kind'>every turn</span>");
	}

	if (t.kind == "spell") {
		out.append(" <span class='mds-dim'>&mdash; " + smsAttr(smsPlain(t.sk.to_string()))
			+ ", " + mp_cost(t.sk) + " MP for " + turns_per_cast(t.sk) + " turns</span>");
	} else if (t.kind == "broken") {
		out.append(" <span class='mds-bad'>" + smsAttr(t.why) + "</span>");
	} else {
		// Shown, and shown as what it is, so a reader can see why the page is
		// not offering to edit it.
		out.append(" <span class='mds-dim'>&mdash; <code>" + smsAttr(t.action)
			+ "</code></span>");
	}

	string boxes = bskEffectBoxes(t.eff);
	if (boxes != "") out.append("<div class='mds-mods'>" + boxes + "</div>");

	out.append("</td>");

	// REMOVE IS OFFERED FOR EVERY LOCAL TRIGGER, not only the spells.
	//
	// It is tempting to offer it only for what the page can add back, but the
	// trigger that most wants removing is a broken "cast 1 null" -- and refusing
	// to remove what we refuse to create would leave the only tool that can see
	// such a trigger unable to do anything about it. Adding is limited to
	// spells; taking away is not.
	out.append("<td class='mds-act'>");
	out.append("<button type='button' class='sms-btn mds-rm' data-mood=\""
		+ smsAttr(m.name) + "\" data-type=\"" + smsAttr(t.type) + "\" data-effect=\""
		+ smsAttr(t.name) + "\">remove</button>");
	out.append("</td></tr>");

	return out.to_string();
}

// --- One mood ---------------------------------------------------------------

// The picker of spells to add, which says what it would cost and which ones are
// already here.
//
// An effect the mood already has is shown and disabled rather than left out:
// KoLmafia keys a trigger on (type, effect) and silently replaces, so offering
// it would be offering an add that is really a no-op. Saying "already here" is
// the honest version of the same information.
string mdsAddHtml(mdsInfo m, mdsSpell [int] spells) {
	boolean [effect] has = mdsHas(m);

	buffer out;
	out.append("<div class='mds-add'>");
	out.append("<select class='mds-pick' data-mood=\"" + smsAttr(m.name) + "\">");
	out.append("<option value=''>&mdash; a spell to keep up &mdash;</option>");

	foreach i, sp in spells {
		boolean here = has contains sp.eff;
		out.append("<option value=\"" + smsAttr(sp.eff.to_string()) + "\"");
		if (here) out.append(" disabled");
		out.append(">" + smsAttr(smsPlain(sp.sk.to_string())) + " &rarr; "
			+ smsAttr(smsPlain(sp.eff.to_string()))
			+ " (" + sp.mp + " MP, " + sp.turns + " turns)"
			+ (here ? " &mdash; already here" : "") + "</option>");
	}

	out.append("</select> ");
	out.append("<button type='button' class='sms-btn mds-addbtn' data-mood=\""
		+ smsAttr(m.name) + "\">add</button>");
	out.append("</div>");
	return out.to_string();
}

// A mood as a row you unfold.
string mdsRowHtml(mdsInfo m, mdsSpell [int] spells) {
	int [effect] effects = mdsEffects(m);

	// What a full refresh of this mood costs, which is the number you actually
	// weigh when choosing one. Only the spells: an item or a script trigger has
	// no MP cost to state and guessing one would be worse than leaving it out.
	int mp = 0;
	foreach i, t in m.triggers {
		if (t.kind == "spell") mp = mp + mp_cost(t.sk);
	}

	buffer r;
	r.append("<details class='sms-fold'");
	if (m.current) r.append(" open");
	r.append("><summary>");

	// First after the marker: the one thing here you can press without
	// unfolding anything.
	r.append("<span class='sms-fold-act'>");
	if (m.current) {
		r.append("<span class='mds-now'>current</span>");
	} else if (!m.readable) {
		r.append("<span class='mds-dim'>&mdash;</span>");
	} else {
		r.append("<button type='button' class='sms-btn mds-switch' data-mood=\""
			+ smsAttr(m.name) + "\">use</button>");
	}
	r.append("</span>");

	r.append("<span class='mds-name'>"
		+ (m.name == "" ? "<i>no name</i>" : smsAttr(m.name)) + "</span>");
	r.append("<span class='sms-fold-amt'>"
		+ (m.readable ? count(m.triggers).to_string() : "?") + "</span>");
	r.append("<span class='sms-fold-unit'>trigger"
		+ (count(m.triggers) == 1 ? "" : "s") + "</span>");

	// WHAT THE MOOD COMES TO, summed rather than listed per effect.
	//
	// A mood keeping three +item buffs up was three separate +item boxes to add
	// together in your head before you could compare it with another mood.
	// bskSumMods puts them together, and what may be added and what may not is
	// its business rather than this page's. The per-trigger rows below are
	// untouched: there the question is what each effect does, and a sum would
	// be the wrong answer to it.
	r.append("<span class='sms-fold-lead'>"
		+ bskInline(bskEffectsBoxes(effects)) + "</span>");

	r.append("<span class='sms-fold-nums'>");
	r.append("<span class='mds-mp'>" + (mp > 0 ? mp + " MP" : "") + "</span>");
	r.append("</span>");
	r.append("</summary>");

	r.append("<div class='sms-fold-body'>");
	if (!m.readable) {
		// A MOOD KOLMAFIA WILL NOT SELECT, and so one nothing can read or
		// change. The `mood` command takes a name, and this mood's name is
		// something it reads as one of its own words instead -- an empty name
		// is its "list" subcommand. Shown rather than hidden: it is in
		// KoLmafia's list, it is why the count below the others is one short,
		// and this page is the only place it is visible at all.
		r.append("<div class='mds-bad'>KoLmafia will not select this mood, so its triggers"
			+ " cannot be read or changed. The <code>mood</code> command reads "
			+ (m.name == "" ? "an empty name" : "\"" + smsAttr(m.name) + "\"")
			+ " as one of its own words rather than as a mood.</div>");
	} else if (count(m.triggers) == 0) {
		r.append("<div class='mds-dim'>Nothing in this mood yet.</div>");
	} else {
		r.append("<table class='mds-trigs'>");
		foreach i, t in m.triggers r.append(mdsTriggerHtml(m, t));
		r.append("</table>");
	}
	if (m.readable) r.append(mdsAddHtml(m, spells));
	r.append("</div></details>");
	return r.to_string();
}

// --- The page ---------------------------------------------------------------

void main() {
	string was = get_property("currentMood");
	mdsInfo [int] moods = mdsReadAll();
	boolean restored = mdsRestored(was);
	mdsSpell [int] spells = mdsCastable();

	buffer out;
	out.append("<html>\n<head>\n");
	out.append("<title>Moods</title>\n");
	// Names carry entities and this page's own text has em dashes in it;
	// KoLmafia's relay server puts no charset on what it serves, so say it here
	// or the browser guesses wrong.
	out.append("<meta charset='utf-8'>\n");
	out.append("<meta name='viewport' content='width=device-width, initial-scale=1'>\n");
	// The project's one stylesheet, not a file of this page's own -- the same
	// reason the busking page has none: a second file would hold the same tokens
	// and the same geometry twice.
	out.append(smsStyleLink("sms.css") + "\n");
	out.append("</head>\n<body>\n<div id='mds' data-pwd='" + my_hash() + "'>\n");

	out.append("<h1>Moods</h1>\n");

	out.append("<div class='mds-preamble'>");
	out.append("A mood is what KoLmafia casts between adventures to keep your buffs up. ");
	out.append("Your current mood is <b>" + smsAttr(was) + "</b>.");
	out.append("</div>\n");

	// READING MOVED A REAL SETTING, and says so if it did not move back.
	//
	// There is no way to read another mood's triggers without making it
	// current, so drawing this page walks every mood and puts currentMood back.
	// If that failed, the wrong mood is selected and KoLmafia will act on it
	// between every adventure from here -- which is far too quiet a thing to go
	// wrong, so it is the loudest thing on the page when it does.
	if (!restored) {
		out.append("<div class='mds-alarm'>Reading your moods left the current mood as <b>"
			+ smsAttr(get_property("currentMood")) + "</b> when it was <b>" + smsAttr(was)
			+ "</b>. Put it back before you adventure.</div>\n");
	}

	out.append("<div class='mds-controls'>");
	out.append("<label>New mood <input type='text' class='mds-new' size='16'"
		+ " placeholder='a name'></label> ");
	out.append("<button type='button' class='sms-btn mds-create'>create</button>");
	out.append("<div class='mds-said' role='status'></div>");
	out.append("</div>\n");

	foreach i, m in moods out.append(mdsRowHtml(m, spells) + "\n");

	// SAID ONCE, AT THE FOOT, rather than as a disabled button on every row.
	//
	// KoLmafia's own delete lives in its Swing window and has no CLI or ASH
	// caller, so there is nothing to put a button on. A caveat read once and
	// then read past on every visit is furniture, so it is here, under the
	// list, where somebody looking for the button will find it.
	out.append("<div class='mds-foot'>\n");

	// ONLY WHEN THE PICKER ACTUALLY HOLDS A PAIR, since on a character with no
	// such skill the sentence would be about nothing. mdsCastable sets `variant`
	// and cannot say which half of a pair is the bare one -- the comment there
	// has why -- so this says what is true of both.
	boolean pairs = false;
	foreach i, sp in spells if (sp.variant) pairs = true;
	if (pairs) {
		out.append("<p>Some skills here grant a different effect depending on what you ");
		out.append("have equipped, and appear once per effect. Keeping one of those up ");
		out.append("costs nothing extra to arrange: KoLmafia equips what the effect ");
		out.append("needs, casts, and puts your gear back.</p>\n");
	}

	out.append("<p>Deleting a mood is KoLmafia's own window's job: it has no command for it, ");
	out.append("so no page can offer one.</p>\n");
	out.append("</div>\n");

	// sms.js first -- mds.js hands it the document to watch as it loads, and the
	// question box mds.js asks with is defined there.
	out.append(smsScriptTag("sms.js") + "\n");
	out.append(smsScriptTag("mds.js") + "\n");
	out.append("</div>\n</body>\n</html>\n");
	out.write();
}
