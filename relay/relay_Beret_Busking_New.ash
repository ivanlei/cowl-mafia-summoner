// relay_Beret_Busking_New.ash -- which busk to spend, and spend it.
//
// Beret Busking is five casts a day whose whole result is decided by what you
// are wearing at the moment you cast. KoL shows you nothing about that: you cast,
// you get a band of effects, and what another outfit would have given you is not
// a question the game will answer. KoLmafia knows -- BeretManager holds the
// seeded draw and hands it to scripts as beret_busking_effects() -- so this page
// walks every power your gear can reach, asks KoLmafia what each one busks into,
// and ranks them by how much of whatever you asked for they give.
//
// THE FILENAME IS THE MENU ENTRY. KoLmafiaCLI strips "relay_" and ".ash" and
// turns underscores into spaces, so this spelling is the name in KoLmafia's relay
// menu -- which is why the "_New" is here rather than in a title string. It comes
// off when the old page goes; see BSK_PAGE in bsk_relay.ash.
//
// NO JAVASCRIPT AT ALL. Every control is a plain server-rendered form and every
// fold is a <details>, so the whole page works with scripting off. What comes
// later -- casting in one click rather than three pages, remembering a fold -- is
// enhancement over this, not a layer this depends on.

import "relay/bsk_relay.ash";

// --- Folds ------------------------------------------------------------------
//
// KEYED, NOT TITLED. Every title on this page moves: "Busked at 388 Power" says a
// different number after the next cast, and the result list is called three
// different things depending on what you asked it. A fold keyed by its title
// would come back open the moment the title changed.
//
// One preference each, in the shape the two sibling pages already use, so the
// save endpoint that remembers them is the one that already exists. Read here
// and written in stage three: with no script there is nothing to write them with,
// and a fold the page cannot save is still a fold the page should honour.
string BSK_PREF_HEAD = "relayBskHead";
string BSK_PREF_OUTFIT = "relayBskOutfit";
string BSK_PREF_RESULTS = "relayBskResults";

boolean bskBoxOpen(string pref, boolean byDefault) {
	string was = get_property(pref);
	if (was == "") return byDefault;
	return was == "true";
}

// --- The settings form --------------------------------------------------------

// The page's own settings, written only when the form says to.
//
// THESE ARE THE MAXIMIZER'S THREE CONTROLS PLUS TWO OF THIS PAGE'S OWN, and the
// maximizer's own preferences are never written -- only read as the fallback, so
// that a page about busking cannot quietly change what the maximizer does next.
//
// NOTHING TAKES A PREFERENCE NAME FROM THE REQUEST. Each field is read by its own
// name and written to a name spelled here, which is the rule the sibling pages'
// save endpoint is built on.
void bskApplyForm() {
	if (form_field("apply") == "") return;

	void keep(string field, string pref) {
		string given = form_field(field);
		if (given != "" && given.is_integer()) set_property(pref, given);
	}

	keep("scope", BSK_PREF_PREFIX + "EquipmentScope");
	keep("priceLevel", BSK_PREF_PREFIX + "PriceLevel");
	keep("maxPrice", BSK_PREF_PREFIX + "MaxPrice");

	// Checkboxes: absent means off, which is a value rather than a silence, so
	// these are written on every apply.
	set_property(BSK_PREF_HATRACK, form_field("hatrack") != "" ? "true" : "false");
	set_property(BSK_PREF_HAMMERTIME, form_field("hammertime") != "" ? "true" : "false");
}

string bskSelected(int value, int now) {
	return value == now ? " selected" : "";
}

string bskChecked(boolean on) {
	return on ? " checked" : "";
}

// --- Controls -----------------------------------------------------------------

// Hammertime is not a modifier and does not belong in a list of them -- but it is
// the one effect that changes what this page can OFFER rather than what your
// character gets, by tripling pants power and so moving the whole reachable set.
// So it sits at the head of the picker under a value no modifier can have.
string BSK_HAMMER = "__hammertime";

// FIVE ROWS, ONE QUESTION EACH, rather than everything on whatever line it fits
// on. The section folds away when you are done with it, so the height is cheap
// and the horizontal crush is not: at KoL's width the gear, the price, the two
// assumptions and the modifier ran together into one paragraph of controls that
// had to be read through to find the one you came to change.
//
// There is no label column, deliberately: two of the five rows have no leading
// label at all, so aligning the other three would leave those two hanging off the
// left of a column that was not theirs.
void bskControls(buffer out, bskSettings s, string [int] modifiers, string picked,
		string find, boolean hammerOffered, string state, string counts) {
	out.append("<form method='get' class='bsk-controls'>\n");
	out.append("<input type='hidden' name='apply' value='1'>\n");

	// Which cast this is, first, because it is what the rest of the section is
	// about. Inside the form rather than above it so it is a row of the same
	// stack and takes the same rule under it; a <div> in a <form> submits nothing.
	out.append("<div class='bsk-row bsk-state'>" + state + "</div>\n");

	out.append("<div class='bsk-row'>");
	out.append("<label>Gear <select name='scope'>");
	out.append("<option value='0'" + bskSelected(0, s.gear.scope) + ">on hand</option>");
	out.append("<option value='1'" + bskSelected(1, s.gear.scope) + ">+ creatable</option>");
	out.append("<option value='2'" + bskSelected(2, s.gear.scope)
		+ ">+ pullable and buyable</option>");
	out.append("</select></label>");
	out.append("</div>\n");

	// The price, and what price is actually in force, together: the number may be
	// coming from the maximizer's own field or from autoBuyPriceLimit, and which
	// it is changes what the page contains.
	out.append("<div class='bsk-row'>");
	out.append("<label>Prices <select name='priceLevel'>");
	out.append("<option value='0'" + bskSelected(0, s.gear.priceLevel) + ">don't check</option>");
	out.append("<option value='1'" + bskSelected(1, s.gear.priceLevel) + ">buyable only</option>");
	out.append("</select></label>");
	out.append("<label>Max price <input type='text' name='maxPrice' size='8' value='"
		+ (s.gear.maxPriceSet > 0 ? s.gear.maxPriceSet.to_string() : "") + "'></label>");
	out.append("<span class='bsk-dim'>using " + s.gear.maxPrice + " from "
		+ s.gear.maxPriceFrom + "</span>");
	out.append("</div>\n");

	// The two assumptions, which are the same kind of thing: something about the
	// cast that is not gear and that moves every number below.
	out.append("<div class='bsk-row'>");
	if (s.hatrackHave) {
		out.append("<label><input type='checkbox' name='hatrack' value='1'"
			+ bskChecked(s.hatrack) + "> beret on the Mad Hatrack</label>");
	} else {
		out.append("<span class='bsk-dim'>no Mad Hatrack, so the beret is on your"
			+ " head</span>");
	}

	if (s.hammerNow) {
		// QUADRUPLE OR QUINTUPLE, which is not a quibble: the multiplier is
		// 1 + tao + 3, so Hammertime alone makes pants count four times and
		// Hammertime with the Tao of the Terrapin makes them count five -- and the
		// Tao is the commoner of the two to have.
		out.append("<span class='bsk-dim'>Hammertime is up, so pants count "
			+ (s.tao > 0 ? "quintuple" : "quadruple") + "</span>");
	} else {
		out.append("<label><input type='checkbox' name='hammertime' value='1'"
			+ bskChecked(s.hammertime) + "> assume Hammertime</label>");
	}
	out.append("</div>\n");

	// The modifier, PICKED RATHER THAN TYPED, the way the Modifier Maximizer's own
	// controls are picked. Only the ones your reachable effects actually carry, so
	// the list is a few dozen rather than the whole catalogue and nothing in it
	// returns an empty answer.
	out.append("<div class='bsk-row'>");
	out.append("<label>Best for <select name='mod'>");
	out.append("<option value=''>&mdash; most effects &mdash;</option>");
	if (hammerOffered) {
		out.append("<option value='" + BSK_HAMMER + "'"
			+ (picked == BSK_HAMMER ? " selected" : "")
			+ ">&mdash; Hammertime, to triple pants power &mdash;</option>");
	}
	foreach i, name in modifiers {
		out.append("<option value='" + smsAttr(name) + "'"
			+ (picked == name ? " selected" : "") + ">" + smsAttr(name) + "</option>");
	}
	out.append("</select></label>");

	// Still a box, for naming an effect rather than a modifier.
	out.append("<label>or an effect by name <input type='text' name='find' size='20'"
		+ " value='" + smsAttr(find) + "'></label>");

	out.append("<button type='submit' class='sms-btn'>Apply</button></div>\n");

	// WHAT THE SEARCH THOSE FOUR ROWS DESCRIBE ACTUALLY COVERED, which is the
	// answer to "is this list everything" and so belongs with the settings that
	// decide it rather than loose under the form.
	out.append("<div class='bsk-row bsk-counts bsk-dim'>" + counts + "</div>\n");
	out.append("</form>\n");
}

// --- Acting --------------------------------------------------------------------

// The button that wears a busk and casts it.
//
// Everything it needs rides in the link -- the three items and where each was
// found -- so bsk_do.ash can check what it ended up wearing against what the row
// said rather than trusting either.
//
// NO `go` IN THE HREF, which is what keeps a busk from being spent by accident.
// bsk_do.ash acts only on `go`, bsk.js adds it when the box over the row has
// been answered, and a click with the script not running therefore lands on a
// page saying nothing was asked rather than casting one of your five.
string bskGoButton(int power, bskPiece hat, bskPiece pants, bskPiece shirt, bskSettings s) {
	if (s.used > 4) return "";

	// A place this cannot fetch from is a busk you assemble yourself: the word
	// stands where the button would be, so it is capitalised like one.
	if (hat.where == "mall" || pants.where == "mall" || shirt.where == "mall") {
		return "<span class='bsk-dim' title='buy it yourself first'>Mall</span>";
	}

	// WHAT THE QUESTION WILL SAY, ON THE BUTTON. The box asks before it spends,
	// and the sentence it asks with has to name the outfit and where anything has
	// to be fetched from -- which this row knows and the browser does not.
	// Attributes rather than a parse of the href: the href is item ids and
	// url-encoded places, and turning those back into a sentence in the browser
	// would be a second copy of what bskPieceHtml already says.
	string wears = "";
	string fetches = "";
	void note(bskPiece p) {
		if (p.where == "nothing") return;
		wears = wears + (wears == "" ? "" : ", ") + smsPlain(p.it.to_string());
		if (p.where == "inventory" || p.where == "worn") return;
		// Named once however many pieces come from it: "display case, display
		// case" is the same answer said twice.
		if ((", " + fetches + ",").contains_text(", " + p.where + ",")) return;
		fetches = fetches + (fetches == "" ? "" : ", ") + p.where;
	}
	note(hat);
	note(pants);
	note(shirt);

	buffer go;
	go.append("<a class='bsk-go' href='bsk_do.ash?power=" + power);
	go.append("&amp;hat=" + to_int(hat.it) + "&amp;hatfrom=" + hat.where.url_encode());
	go.append("&amp;pants=" + to_int(pants.it) + "&amp;pantsfrom=" + pants.where.url_encode());
	go.append("&amp;shirt=" + to_int(shirt.it) + "&amp;shirtfrom=" + shirt.where.url_encode());
	if (s.hatrack) go.append("&amp;hatrack=1");
	go.append("'");
	go.append(" data-bsk-power='" + power + "'");
	go.append(" data-bsk-wears='" + smsAttr(wears) + "'");
	go.append(" data-bsk-fetches='" + smsAttr(fetches) + "'");
	go.append(" data-bsk-left='" + (5 - s.used) + "'");
	go.append(" data-bsk-hatrack='" + (s.hatrack ? "1" : "") + "'");
	go.append(">Busk</a>");
	return go.to_string();
}

// --- The results ------------------------------------------------------------------

// One busk, ready to draw, with the number it is ranked on.
record bskResult {
	float rank;
	string html;
};

// One busk as an unfoldable row: the headline you scan, and everything else it
// gives you behind a tap.
//
// <details> rather than a hover, because the page is read on an iPad where there
// is no hover. And divs rather than a table, because a <details> cannot wrap
// table rows.
//
// `actable` is whether this row is the cast you could make NOW. The ranked
// table's rows always are -- every one of them is this cast at a different power
// -- and the outfit section's list of the rest of today is not: casting casts the
// cast you are on, whatever row you pressed, so a button on busk #3 would do
// something other than what it says. The stand-in takes the button's place rather
// than leaving a hole, so the columns still line up down the list.
string bskRowHtml(int power, int cast, int [effect] effects, bskPiece hat, bskPiece pants,
		bskPiece shirt, bskSettings s, boolean [string] notable, modifier want, float amount,
		boolean wantHammer, boolean actable, string standIn) {
	buffer r;
	r.append("<details class='bsk-item'><summary");
	// The whole list, for the row you are hovering rather than the one you have
	// opened: the lead below is cut wherever the column ends.
	if (count(effects) > 0) {
		r.append(" title=\"" + bskEffectTitle(effects) + "\"");
	}
	r.append(">");

	// THE BUSK BUTTON LEADS THE ROW, right after the marker. It is the only thing
	// here you can press, and it was at the far end of five columns of numbers --
	// a decision you had already made, reached last.
	r.append("<span class='bsk-act'>"
		+ (actable ? bskGoButton(power, hat, pants, shirt, s)
			: "<span class='bsk-dim'>" + standIn + "</span>")
		+ "</span>");

	if (wantHammer || want == $modifier[none]) {
		r.append("<span class='bsk-amt'>" + count(effects) + "</span>");
		r.append("<span class='bsk-unit'>effects</span>");
	} else {
		r.append("<span class='bsk-amt'>" + bskAmount(amount) + "</span>");
		r.append("<span class='bsk-unit'>" + bskName(want.to_string()) + "</span>");
	}

	// WHAT THE BUSK GIVES YOU, THE SAME WAY IN ALL THREE MODES -- every effect's
	// modifiers, in the same boxes the opened row below uses.
	//
	// A filtered list could lead with the NAMES of the effects providing what was
	// asked for instead, on the grounds that it answers the question that was put.
	// But the two modes are the same list narrowed, and a row that says something
	// different depending on how you got to it is a row you have to learn twice --
	// and what is interesting about a busk is usually the thing you did not ask
	// for that came with it.
	//
	// Nothing is lost that the row does not already say: the amount and the
	// modifier are the two columns in front of this, so "150 Item Drop" is read
	// there and the boxes then say what else comes with it -- which is the thing
	// you are actually choosing between, two busks both of which give what you
	// asked for.
	r.append("<span class='bsk-lead'>" + bskEffectLead(effects) + "</span>");
	// The two numbers, together and last, so they sit against the right edge
	// whatever the lead before them did with the space.
	r.append("<span class='bsk-nums'>");
	r.append("<span class='bsk-pow'>P " + power + "</span>");
	r.append("<span class='bsk-meat'>" + bskMeat(power, cast) + " meat</span>");
	r.append("</span>");
	r.append("</summary>\n");

	r.append("<div class='bsk-body'>\n");

	// WHAT YOU PUT ON, SET APART FROM WHAT YOU GET. The three pieces and the
	// sixteen effects were the same icon-and-name rows one after another, so the
	// join between them was a hairline and nothing else -- and they are opposite
	// halves of the row: one is what this costs you to wear, the other is what it
	// hands you. The panel says which is which, and the line at its head says
	// where the beret goes, which is the piece of the outfit that is not in the
	// three columns and that decides whether the hat slot is free at all.
	r.append("<div class='bsk-gear'>");
	r.append("<div class='bsk-gear-say'>Wear <span class='bsk-dim'>&middot; "
		+ (s.hatrack ? "prismatic beret on the Mad Hatrack"
			: "prismatic beret on your head")
		+ "</span></div>");
	r.append("<div class='bsk-gear-pieces'>");
	r.append("<div>" + bskPieceHtml(hat) + "</div>");
	r.append("<div>" + bskPieceHtml(pants) + "</div>");
	r.append("<div>" + bskPieceHtml(shirt) + "</div>");
	r.append("</div></div>\n");

	if (count(effects) == 0) {
		r.append("<p class='sms-note'>nothing</p>\n");
	} else {
		r.append("<div class='bsk-effects'>\n");
		foreach e, turns in effects r.append(bskEffectHtml(e, turns, notable));
		r.append("</div>\n");
	}
	r.append("</div></details>\n");
	return r.to_string();
}

string bskRowHtml(int power, int cast, int [effect] effects, bskPiece hat, bskPiece pants,
		bskPiece shirt, bskSettings s, boolean [string] notable, modifier want, float amount,
		boolean wantHammer) {
	return bskRowHtml(power, cast, effects, hat, pants, shirt, s, notable, want, amount,
		wantHammer, true, "");
}

// The busks worth showing, best first: three of them, and the rest folded away.
void bskResults(buffer out, int cast, bskPiece [int] hats, bskPiece [int] pants,
		bskPiece [int] shirts, bskOutfit [int] outfits, bskSettings s,
		boolean [string] notable, modifier want, boolean wantHammer) {
	bskResult [int] rows;
	int n = 0;

	// DEDUPED BY THE MENU RATHER THAN BY P: above 1100 the softcap folds different
	// powers onto the same seed, so two rows would say exactly the same thing.
	boolean [string] shown;

	foreach key, o in outfits {
		int power = -key;
		int [effect] effects = bskEffects(power, cast);

		string signature = "";
		foreach e in effects signature = signature + e.to_int() + ",";
		if (shown contains signature) continue;
		shown[signature] = true;

		// Hammertime is all-or-nothing, so the filter is whether it is in there and
		// the ranking falls back to power.
		if (wantHammer && !(effects contains $effect[Hammertime])) continue;

		float amount = bskMagnitude(effects, want);
		// Asked for a modifier, shown only the busks that give it. A row of zeroes
		// is not an answer to "what gives me item drop".
		if (want != $modifier[none] && amount <= 0.0) continue;

		bskResult r;
		// ASH sorts ascending, so best-first is the sort of the negative.
		r.rank = (wantHammer || want == $modifier[none]) ? -power : -amount;
		r.html = bskRowHtml(power, cast, effects, hats[o.hatPower], pants[o.pantsPower],
			shirts[o.shirtPower], s, notable, want, amount, wantHammer);
		rows[n] = r;
		n = n + 1;
	}

	sort rows by value.rank;

	if (count(rows) == 0) {
		// The section's own empty line rather than a note: a note is a claim the
		// page cannot check, and this is simply the answer.
		out.append("<p class='sms-note'>No busk you can reach gives that.</p>\n");
		return;
	}

	int best = 3;
	buffer rest;
	int kept = 0;
	foreach i, r in rows {
		if (kept < best) out.append(r.html);
		else rest.append(r.html);
		kept = kept + 1;
	}

	if (count(rows) > best) {
		out.append("<details class='bsk-rest'><summary>the other "
			+ (count(rows) - best) + " busk" + (count(rows) - best == 1 ? "" : "s")
			+ "</summary>\n" + rest.to_string() + "</details>\n");
	}
}

// --- Trying an outfit ---------------------------------------------------------------

// THE OTHER QUESTION. The ranked table answers "which busk is best for what I
// want", by walking every power the gear can reach and keeping the cheapest
// outfit that reaches each -- which cannot answer "if I had THIS outfit on, what
// would the busks be", because you dress for other reasons and your hat is rarely
// the cheapest way to its own power.
//
// It is cheap to answer because of what the mechanic is: the seed is the capped
// power plus the casts already made, so THE DRAW DEPENDS ON THE TOTAL POWER AND
// NOTHING ELSE. Any outfit summing to the same P gives the identical busk. So
// this is three numbers added up and one call to beret_busking_effects() -- no
// search, no ranking, nothing modelled twice.

// One slot's picker. The list is every piece you could put there, STRONGEST
// FIRST rather than alphabetically, because power is the only thing about an
// option that changes the answer, and a picker you scan down is a picker whose
// order means something.
void bskOutfitPicker(buffer out, string label, string field, bskPiece [int] items,
		int chosen) {
	bskPiece [int] sorted;
	foreach i, p in items sorted[count(sorted)] = p;
	sort sorted by -value.power;

	out.append("<div class='bsk-row'><label>" + label + " <select name='" + field + "'>");

	foreach i, p in sorted {
		int id = p.it.to_int();
		string name = p.it == $item[none] ? "&mdash; nothing &mdash;"
			: bskName(p.it.to_string());
		out.append("<option value='" + id + "'" + (id == chosen ? " selected" : "") + ">"
			+ name + " (" + p.power + ")"
			// Where it is, because an outfit you cannot actually put on today is
			// still worth asking about and you should be able to see which kind of
			// answer you are getting.
			+ (p.where == "nothing" ? "" : " &middot; " + p.where)
			+ "</option>");
	}

	out.append("</select></label></div>\n");
}

// The rest of today in one outfit.
//
// A "1 2 3 4 5" set of tabs over the ranked table would not work, for a reason
// that does not apply here: a later cast's draw is computable -- the seed is P
// plus the casts made -- but what you will be able to REACH by then is not,
// because Hammertime is in the pool and taking it triples pants power, which
// moves the whole reachable set. A busk-#3 table drawn before busks #1 and #2
// have happened is a guess.
//
// With the outfit fixed, that objection lifts: the outfit is your choice, not the
// page's search. The one thing still true is the Hammertime trap, and it is said
// where it happens rather than in a note over the list -- a busk that grants it
// ends the list, because every line after it would be drawn at a power this
// outfit no longer has.
void bskOutfitCasts(buffer out, bskSettings s, int cast, boolean [string] notable,
		bskPiece hat, bskPiece pants, bskPiece shirt, int power) {
	if (s.used > 4) return;

	// Already quadruple, so nothing a busk hands you can move this outfit's power
	// and there is no trap to stop at.
	//
	// THE REAL EFFECT ONLY. s.hammertime is the "assume Hammertime" tickbox, and
	// ORing it in here would suppress this warning in exactly the case where the
	// trap is real: Hammertime not up, the box ticked, so every row below is
	// already drawn at a power the outfit does not have -- and a busk that grants
	// Hammertime really would change the power partway down the list. The box says
	// "show me the band as if"; it does not make the pants stronger.
	boolean hammerAlready = s.hammerNow;

	for c from cast to 4 {
		int [effect] effects = bskEffects(power, c);
		// The cast you are about to make is the only one you can press a button
		// for: casting now casts THIS one whatever row you pressed.
		out.append(bskRowHtml(power, c, effects, hat, pants, shirt, s, notable,
			$modifier[none], 0, false, c == cast, "Busk " + (c + 1)));

		if (!hammerAlready && bskGrantsHammer(effects)) {
			if (c < 4) {
				out.append("<p class='sms-note'>That busk grants Hammertime, which triples"
					+ " pants power &mdash; so the casts after it are drawn at a power this"
					+ " outfit no longer has, and are not shown.</p>\n");
			}
			return;
		}
	}
}

void bskOutfitSection(buffer out, bskSettings s, int cast, boolean [string] notable,
		bskPiece hat, bskPiece pants, bskPiece shirt, string picked, string find) {
	int power = bskPower(hat.power, pants.power, shirt.power, s);

	bskBoxStart(out, "bsk-outfit", "Try An Outfit",
		bskBoxOpen(BSK_PREF_OUTFIT, true), false);
	out.append("<form method='get' class='bsk-controls'>\n");
	// The other search rides along so that trying an outfit does not throw away
	// the modifier you were looking at: this is a second question about the same
	// page, not a different page.
	out.append("<input type='hidden' name='mod' value='" + smsAttr(picked) + "'>\n");
	out.append("<input type='hidden' name='find' value='" + smsAttr(find) + "'>\n");

	bskOutfitPicker(out, "Hat", "ohat", bskSlotItems($slot[hat], s), hat.it.to_int());
	bskOutfitPicker(out, "Shirt", "oshirt", bskSlotItems($slot[shirt], s), shirt.it.to_int());
	bskOutfitPicker(out, "Pants", "opants", bskSlotItems($slot[pants], s), pants.it.to_int());

	out.append("<div class='bsk-row'><button type='submit' class='sms-btn'>Show</button>");
	// The sum, said where the pickers are, so the three choices and what they came
	// to are one thing to read.
	out.append("<span class='bsk-dim'>P " + power + " &middot; "
		+ bskMeat(power, cast) + " meat</span></div>\n");
	out.append("</form>\n");

	if (s.used > 4) {
		out.append("<p class='sms-note'>No busks left today.</p>\n");
	} else {
		bskOutfitCasts(out, s, cast, notable, hat, pants, shirt, power);
	}

	bskBoxEnd(out);
}

void main() {
	bskApplyForm();

	bskSettings s = bskSettingsNow();
	boolean [string] notable = bskNotable();

	buffer out;
	bskHead(out, "Beret Busking");

	// WHERE A REFUSAL IS SAID. A cast that does not happen leaves the menu right
	// -- nothing was spent and nothing moved -- so there is no reload and no new
	// page, and the answer has to land somewhere on this one. It holds its line's
	// height empty so that filling it moves nothing underneath.
	out.append("<p class='sms-said' id='bsk-said'></p>\n");

	// NO HEADING OF THIS PAGE'S OWN BESIDE THE FIRST BAR. Every section here is a
	// box with KoL's blue bar carrying its name, and the first of them names the
	// page -- so an <h1> above that bar would be the page named twice.
	if (!s.haveBeret) {
		bskBoxStart(out, "bsk-head", "Beret Busking", true, true);
		out.append("<p class='sms-note'>No prismatic beret, so there is nothing to busk"
			+ " with.</p>\n");
		bskBoxEnd(out);
		bskFoot(out);
		out.write();
		return;
	}

	int left = 5 - s.used;
	int cast = s.used > 4 ? 0 : s.used;

	bskPiece [int] hats = bskPieces($slot[hat], s);
	bskPiece [int] pants = bskPieces($slot[pants], s);
	bskPiece [int] shirts = bskPieces($slot[shirt], s);
	bskOutfit [int] outfits = bskOutfits(hats, pants, shirts, s);

	// Everything this cast could hand you, which is both what the picker is built
	// from and what the results are drawn from.
	boolean [effect] reachable;
	foreach key, o in outfits foreach e in bskEffects(-key, cast) reachable[e] = true;

	string [int] modifiers = bskCarriedModifiers(reachable);

	// A modifier picked from the list, or one named in the box; failing both,
	// whatever the box says is treated as an effect name.
	string picked = form_field("mod");
	string find = form_field("find");
	boolean wantHammer = picked == BSK_HAMMER;
	modifier want = wantHammer ? $modifier[none]
		: (picked != "" ? bskModifierFor(picked) : bskModifierFor(find));

	// Worth offering only when a busk could hand it to you and you have not got it
	// already.
	boolean hammerOffered = !s.hammerNow && (reachable contains $effect[Hammertime]);

	// ONE SECTION, not a one-line box above a box of controls. Which cast this is
	// and what the search may use are the same subject, and a bar between them was
	// a bar for the sake of a sentence. So the count of casts is the first of the
	// filter rows.
	string state = left <= 0
		? "All five busks spent today. This is tomorrow's first cast."
		: "<b>Busk " + (cast + 1) + " of 5</b> &mdash; " + left + " left today.";

	// THE RECEIPT, when the page was reached by busking rather than by asking for
	// it. Every row below is drawn for a particular cast, and the cast that just
	// happened was that one -- so after a busk the menu has to be rebuilt for the
	// next one, and the page that rebuilds it is the right place to say what the
	// last one gave.
	//
	// NOTHING REACHES THIS YET. With no script the cast is three ordinary pages and
	// the last of them is the receipt, so bsk_do.ash says it there and links back
	// here without a `busked`. This is what the one-click cast will land on when it
	// arrives: it will cast and reload this page, which is the only honest thing it
	// can do, and then this says what happened rather than a second page doing it.
	//
	// The effects are asked for rather than carried across the reload: the seed is
	// the power and the number of casts already made, and the cast just made is
	// the one before this one.
	int busked = form_field("busked").is_integer() ? form_field("busked").to_int() : 0;
	if (busked > 0 && s.used > 0) {
		bskBoxStart(out, "bsk-busked", "Busked at " + busked + " Power", true, false);
		out.append("<div class='bsk-effects'>\n");
		foreach e, turns in bskEffects(busked, s.used - 1) {
			// fresh, for the same reason the cast endpoint's own list is.
			out.append(bskEffectHtml(e, turns, notable, true));
		}
		out.append("</div>\n");
		bskBoxEnd(out);
	}

	bskBoxStart(out, "bsk-head", "Beret Busking", bskBoxOpen(BSK_PREF_HEAD, true), true);
	bskControls(out, s, modifiers, picked, find, hammerOffered, state,
		count(hats) + " hat powers &middot; " + count(pants) + " pants &middot; "
		+ count(shirts) + " shirts &middot; " + count(outfits) + " reachable powers &middot; "
		+ count(reachable) + " effects");
	bskBoxEnd(out);

	// ONE KEY FOR ALL THREE TITLES BELOW, because this is one section wearing
	// three: the same list, filtered. Folding it and then searching for something
	// should leave it folded, not spring it open because the bar now says
	// something else.
	boolean resultsOpen = bskBoxOpen(BSK_PREF_RESULTS, true);

	if (wantHammer) {
		// What taking Hammertime would be worth, in the only terms that matter
		// here: how much more this page could then offer you. The bar says what the
		// list is and the picker's own option says what Hammertime is for, so there
		// is no paragraph over it saying either again.
		bskBoxStart(out, "bsk-results", "Busks That Grant Hammertime", resultsOpen, false);
		bskResults(out, cast, hats, pants, shirts, outfits, s, notable, want, true);
		bskBoxEnd(out);
	} else if (want == $modifier[none] && find != "") {
		// A name in the box that is not a modifier is an effect: keep the busks
		// that grant something by that name, ranked by power.
		bskBoxStart(out, "bsk-results", "Busks Granting &ldquo;" + smsAttr(find)
			+ "&rdquo;", resultsOpen, false);
		string wanted = find.to_lower_case();
		bskOutfit [int] matching;
		foreach key, o in outfits {
			foreach e in bskEffects(-key, cast) {
				if (bskEffectLabel(e).to_lower_case().contains_text(wanted)) {
					matching[key] = o;
					break;
				}
			}
		}
		bskResults(out, cast, hats, pants, shirts, matching, s, notable, want, false);
		bskBoxEnd(out);
	} else {
		// THE UNFILTERED LIST HAS A BAR TOO. It is not a heading saying "Every busk
		// you can reach" over a page that obviously is that -- it is the section's
		// own edge, the thing that says where the controls stop and the answers
		// start, and the sections either side of it have one, so this list without
		// one would read as the page having run out rather than as a section of it.
		bskBoxStart(out, "bsk-results", want == $modifier[none]
			? "Every Busk You Can Reach"
			: "Best for " + bskName(want.to_string()), resultsOpen, false);
		bskResults(out, cast, hats, pants, shirts, outfits, s, notable, want, false);
		bskBoxEnd(out);
	}

	// THE OTHER QUESTION, and its own section rather than a mode of the one above
	// it: it has three controls of its own and an answer that is one busk rather
	// than a ranked list, and a box is a question with its answer under it.
	//
	// UNDER THE RANKED LIST, because that is the order the two are read in. The
	// list is what you came for -- which busk is worth having -- and this is the
	// question you ask next, once you have seen one: can I still have it in the
	// hat I came for? Over the list it was three pickers and five rows of your
	// current outfit standing between the controls and the answer they filter,
	// every visit, whether or not you were asking.
	//
	// WHAT YOU ARE WEARING IS THE DEFAULT, so opening the section answers "what
	// would I get right now?" before you touch a picker. A field that was
	// submitted wins over it, so changing one piece and pressing Show leaves the
	// other two where you put them.
	int ohat = form_field("ohat").is_integer() ? form_field("ohat").to_int()
		: equipped_item($slot[hat]).to_int();
	int oshirt = form_field("oshirt").is_integer() ? form_field("oshirt").to_int()
		: equipped_item($slot[shirt]).to_int();
	int opants = form_field("opants").is_integer() ? form_field("opants").to_int()
		: equipped_item($slot[pants]).to_int();

	bskOutfitSection(out, s, cast, notable,
		bskPieceFor($slot[hat], ohat, s),
		bskPieceFor($slot[pants], opants, s),
		bskPieceFor($slot[shirt], oshirt, s),
		picked, find);

	bskFoot(out);
	out.write();
}
