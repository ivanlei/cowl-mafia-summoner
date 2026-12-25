// relay_Moods.ash -- KoLmafia's moods, on a page of its own.
//
// KoLmafia lists any relay/relay_<Name>.ash in the relay browser's top menu
// with the underscores read as spaces, so THE FILENAME IS THE PAGE'S NAME. It
// was "_New" while a page of this name was still installed from elsewhere --
// every project installs into one relay folder, so two files cannot share a
// name -- and took this one when that page was retired.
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
import "relay/sms_mods.ash";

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
		out.append("<b><a class='sms-wiki' href=\"" + smsAttr(smsWikiSearch(t.eff.to_string()))
			+ "\" target='_blank' referrerpolicy='no-referrer'>"
			+ smsAttr(smsPlain(t.eff.to_string())) + "</a></b>");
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

	string boxes = smsEffectBoxes(t.eff);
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
	out.append("<select class='sms-pick mds-pick'"
		+ " data-sms-ask='type to find a spell'"
		+ " data-mood=\"" + smsAttr(m.name) + "\">");
	out.append("<option value=''>&mdash; a spell to keep up &mdash;</option>");

	foreach i, sp in spells {
		boolean here = has contains sp.eff;

		// HALF OF THESE SAID THE SAME THING TWICE. Where a skill and the effect
		// it leaves share a name -- 20 of the 40 offered here -- the arrow had
		// nothing to point at, and "X &rarr; X" is noise in a list that is read
		// through a picker narrow enough to wrap it. The arrow earns its place
		// only where the names differ, which is exactly where it is telling you
		// something you could not have guessed from the skill.
		//
		// Escaped first and joined after: smsAttr over the whole label would
		// escape the arrow entity into visible text.
		// skName, not skill: `skill` is an ASH type and the parser refuses it
		// as a variable name. efName follows it so the pair reads as a pair.
		string skName = smsAttr(smsPlain(sp.sk.to_string()));
		string efName = smsAttr(smsPlain(sp.eff.to_string()));

		out.append("<option value=\"" + smsAttr(sp.eff.to_string()) + "\"");
		if (here) out.append(" disabled");
		out.append(">" + (skName == efName ? skName : skName + " &rarr; " + efName)
			+ " (" + sp.mp + " MP, " + sp.turns + " turns)"
			+ (here ? " &mdash; already here" : "") + "</option>");
	}

	out.append("</select> ");
	out.append("<button type='button' class='sms-btn mds-addbtn' data-mood=\""
		+ smsAttr(m.name) + "\">add</button>");
	out.append("</div>");
	return out.to_string();
}

// What a full refresh of a set of triggers costs, which is the number you
// actually weigh when choosing a mood. Only the spells: an item or a script
// trigger has no MP cost to state and guessing one would be worse than leaving
// it out. Shared by a row and by the line about the current mood, so the two
// cannot disagree about what a combination costs.
int mdsMpOf(mdsTrigger [int] triggers) {
	int mp = 0;
	foreach i, t in triggers {
		if (t.kind == "spell") mp = mp + mp_cost(t.sk);
	}
	return mp;
}

// A mood as a row you unfold.
//
// `ticked` is whether this mood is one of the current mood's parts -- which for
// a plain current mood means it IS the current mood, and for a combination means
// it is one of several. The row does not work that out: the page does it once,
// from currentMood, so every row agrees about it.
//
// THERE IS ONE WAY TO CHANGE THE MOOD and it is the tick. A row used to carry a
// "use" button beside it that sent this mood alone, which is the same `switch`
// the tick sends -- one press rather than unticking the others -- but it was a
// second route to one endpoint, and its one press silently threw away whatever
// combination you had just built. The tick says what is current and sets it.
string mdsRowHtml(mdsInfo m, mdsSpell [int] spells, boolean ticked) {
	int [effect] effects = mdsEffects(m);

	int mp = mdsMpOf(m.triggers);

	buffer r;
	r.append("<details class='sms-fold'");
	if (m.current) r.append(" open");
	r.append("><summary>");

	// THE TICK IS THE WHOLE CONTROL: is this mood part of what KoLmafia is
	// keeping up right now. Tick to add it, untick to drop it, any number at
	// once -- a combination is a real thing to ask for, not a convenience this
	// page invented; see mdsCompound in mds_relay.ash.
	//
	// An unreadable mood gets no box, because a combination is built out of
	// names and that is the one thing it has not got. The marker goes WHERE THE
	// BOX WOULD BE rather than in a column of its own: a blank there reads as
	// "not ticked", which is a different and wrong thing to say.
	r.append("<span class='mds-tickcell'>");
	if (m.readable) {
		r.append("<input type='checkbox' class='mds-tick' data-mood=\""
			+ smsAttr(m.name) + "\"" + (ticked ? " checked" : "")
			+ " aria-label=\"keep " + smsAttr(m.name) + " up\">");
	} else {
		r.append("<span class='mds-dim'>&mdash;</span>");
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
	// smsSumMods puts them together, and what may be added and what may not is
	// its business rather than this page's. The per-trigger rows below are
	// untouched: there the question is what each effect does, and a sum would
	// be the wrong answer to it.
	r.append("<span class='sms-fold-lead'>"
		+ smsInline(smsEffectsBoxes(effects)) + "</span>");

	r.append("<span class='sms-fold-nums'>");
	r.append("<span class='sms-numcol'>" + (mp > 0 ? mp + " MP" : "") + "</span>");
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
	string [int] parents = mdsParents(was);
	boolean compound = mdsCompound(was);

	// The current mood's triggers, read rather than assembled -- for a
	// combination mafia has already merged its parents' lists, so this is the
	// union exactly as it will be cast. See mdsNowTriggers.
	mdsTrigger [int] nowTriggers = mdsNowTriggers();

	mdsInfo [int] moods = mdsReadAll();
	boolean restored = mdsRestored(was);
	mdsSpell [int] spells = mdsCastable();

	boolean [string] ticked;
	foreach i, name in parents ticked[name] = true;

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

	// KoL'S OWN BOXES, the same ones the other four pages here divide themselves
	// with: a blue bar carrying the section's name, and the contents under it
	// inside the game's own thin border. See smsBoxStart in sms_data.ash for
	// why a box is a <details> and what `heading` is for. This page drew a
	// heading of its own above a flat list instead, which is a page that does
	// not look like the game it is part of.
	//
	// WHAT IS CURRENT, THEN WHAT THERE IS. The first box answers "what is
	// KoLmafia keeping up right now" -- the sentence naming the moods in play
	// and the line totalling what they come to between adventures. The second
	// is every mood there is, and the control that adds one.
	//
	// BOTH ARE OPEN AND NEITHER REMEMBERS, which is the one way this page's
	// boxes differ from the other four's. Those read a preference written as
	// you fold them; this page keeps no preferences, and the alarm below is
	// why that is not merely one fewer thing to write: a first box that
	// remembered being shut would hide the only thing on this page that must
	// not be missed. If these ever learn to remember, the alarm leaves the box
	// before they do.
	smsBoxStart(out, "mds-head", "Moods", true, true);

	out.append("<div class='mds-preamble'>");
	out.append("A mood is what KoLmafia casts between adventures to keep your buffs up. ");
	if (compound) {
		// SEVERAL MOODS AT ONCE, named one by one rather than as the raw
		// setting. currentMood holds them comma-joined, which is what KoLmafia
		// wants and not what anybody wants to read; and the page used to print
		// that string and then mark no row current, because none of the rows is
		// called that. Each part is a mood with a row, so say so.
		out.append("Yours is <b>" + count(parents) + " moods at once</b>: ");
		foreach i, name in parents {
			if (i > 0) out.append(i == count(parents) - 1 ? " and " : ", ");
			out.append("<b>" + smsAttr(name) + "</b>");
		}
		out.append(". Untick one to drop it, tick another to add it.");
	} else {
		out.append("Your current mood is <b>" + smsAttr(was) + "</b>.");
	}
	out.append("</div>\n");

	// WHAT IS ACTUALLY BEING KEPT UP, when that is not any one row.
	//
	// A combination's triggers are the union of its parts', de-duplicated, so
	// the count is not the sum of the rows' counts and neither is the MP. Shown
	// once, here, because there is no row it belongs to -- the nameless mood
	// KoLmafia lists for it is skipped below.
	if (compound) {
		int [effect] nowEffects = mdsEffectsOf(nowTriggers);
		int nowMp = mdsMpOf(nowTriggers);
		out.append("<div class='mds-nowline'>");
		out.append("<span class='mds-nowlabel'>Between adventures</span>");
		out.append("<span class='sms-fold-amt'>" + count(nowTriggers) + "</span>");
		out.append("<span class='sms-fold-unit'>trigger"
			+ (count(nowTriggers) == 1 ? "" : "s") + "</span>");
		out.append("<span class='mds-nowlead'>"
			+ smsInline(smsEffectsBoxes(nowEffects)) + "</span>");
		out.append("<span class='mds-nowmp'>" + (nowMp > 0 ? nowMp + " MP" : "") + "</span>");
		out.append("</div>\n");
	}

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

	smsBoxEnd(out);

	smsBoxStart(out, "mds-list", "Your Moods", true, false);

	out.append("<div class='mds-controls'>");
	out.append("<label>New mood <input type='text' class='mds-new' size='16'"
		+ " placeholder='a name'></label> ");
	out.append("<button type='button' class='sms-btn mds-create'>create</button>");
	out.append("<div class='mds-said' role='status'></div>");
	out.append("</div>\n");

	foreach i, m in moods {
		// THE NAMELESS MOOD IS ALWAYS A COMBINATION, never a mood anybody made.
		//
		// setMood puts the composite into availableMoods, so get_moods() hands
		// back an empty name once several moods have been current. This page
		// used to draw a row for it and explain that KoLmafia would not select
		// it, which was true and useless: there is nothing in it to select, and
		// what it holds is the line above.
		//
		// Skipped WHETHER OR NOT a combination is current, which the first
		// version of this got wrong by being careful. It only skipped the row
		// while one was current -- on the reasoning that a nameless mood at any
		// other time must be something else -- and then a live client showed
		// there is no something else: untick back down to a single mood and the
		// row reappeared, because mafia leaves the composite in availableMoods
		// after you switch away from it.
		//
		// There is no other way to get an empty name. You cannot create one --
		// `mood ` with nothing after it is the command's own `list` subcommand
		// -- and one can never be read from the file, because toSettingString
		// returns "" for an empty name and writes nothing. So an empty name in
		// get_moods() is mafia's composite and nothing else, current or not.
		if (m.name == "") continue;

		out.append(mdsRowHtml(m, spells, ticked contains m.name) + "\n");
	}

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

	smsBoxEnd(out);

	// sms.js first -- mds.js hands it the document to watch as it loads, and the
	// question box mds.js asks with is defined there.
	// BEFORE mds.js, AND IN THIS ORDER. sms_combo.js turns every select on the
	// page into a box you can type at -- forty spells is a list you should not
	// have to scroll to reach the one you meant -- and it wants sms_match.js's
	// flattening before it.
	//
	// mds.js needs no part in it and reads the select exactly as it always did:
	// the combo leaves the select in place, hidden, still holding the answer,
	// and fires `change` on it when a row is picked. The listener mds.js has for
	// `change` filters to .mds-tick, so it does not hear this one.
	out.append(smsScriptTag("sms.js") + "\n");
	out.append(smsScriptTag("sms_match.js") + "\n");
	out.append(smsScriptTag("sms_combo.js") + "\n");
	out.append(smsScriptTag("mds.js") + "\n");
	out.append("</div>\n</body>\n</html>\n");
	out.write();
}
