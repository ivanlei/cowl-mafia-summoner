// relay_Summon_Clip_Art.ash -- the sixty clip art summons, on a page of its own.
//
// KoLmafia lists any relay/relay_<Name>.ash in the relay browser's Scripts menu,
// underscores becoming spaces, so this arrives as "Summon Clip Art" -- the same
// route every other page here takes.
//
// WHY NOT KoL'S OWN PAGE. Casting the Tome puts ten little pictures in front of
// you and says "Touch three pictures", and that is the whole of the help you get:
// nothing on that screen says what any three of them make. The sixty answers
// exist and KoLmafia holds them, and the one place the question gets asked is the
// one place they are not. KoLmafia's own answer is a line in the Item Manager's
// creatable list, which is a name -- not what the thing does, not whether you
// already have one, and not how many summons are left.
//
// AND IT IS THREE A DAY. In a run those three are shared across all six Tomes, so
// a summon spent on something you did not want is not a small mistake. That is
// why the page asks before it acts, and why the question names what it is about
// to make rather than leaving that on the row behind it.
//
// WHAT IS DRAWN HERE AND WHAT IS DRAWN IN THE BROWSER: all of it is drawn here.
// All sixty rows are written below, server-side, the way Beret Busking and
// Meowster Thief are written and unlike Sweet Synthesis. Sweet Synthesis builds
// its rows in the browser because at load it has no effect picked and so no rows
// to write; this page has every row at load and none of them depend on a choice,
// so there is nothing to defer. clp.js sorts, narrows and asks -- it never builds
// a row.

import "relay/clp_data.ash";
import "relay/sms_filters.ash";
import "relay/sms_mods.ash";

// --- what a row answers to -----------------------------------------------------

// The tokens the ticks match against, each with a leading space; smsPure.matches
// pads both ends itself, so the join needs nothing between them.
//
// WITHIN a group the ticks are OR and ACROSS groups they are AND, which is what
// makes these three groups worth keeping separate: "clock or hammer, and a food,
// and none on hand" is a real question and each third of it is a different kind
// of answer. A row carrying two kind tokens -- the box of hammers, the only one --
// therefore answers to a tick on either.
string clpFacets(clpRow row) {
	buffer f;

	foreach i, kind in clpKinds(row.it) {
		f.append(" k-" + smsSlug(kind));
	}

	// Distinct: three donuts is one answer to "uses the donut", and a row carrying
	// the token three times would match no differently. Writing it once keeps the
	// attribute readable, which is where a wrong token gets noticed.
	boolean [string] seen;
	seen[row.a] = true;
	seen[row.b] = true;
	seen[row.c] = true;
	// Through smsSlug, as the tick's own token is: smsFilterGroup derives a tick from the
	// slug of its label, so a row deriving its token any other way is the exact drift
	// sms_filters.ash warns about -- the ten are plain lowercase words today and the two
	// would agree by luck rather than by construction.
	foreach pic in seen {
		f.append(" p-" + smsSlug(pic));
	}

	f.append(row.held > 0 ? " h-have" : " h-none");

	return f.to_string();
}

// What the Find box matches. The pictures are in it on purpose: "clock" is a
// perfectly good way to look for the clock summons, and it is the word a reader
// already has in front of them rather than one they have to translate first.
string clpSearchable(clpRow row) {
	// smsPlain on the name, because this is what a reader's typing is matched
	// against and they will type the character, not the entity. None of these
	// sixty carries one; the haystack is built the right way regardless, since
	// the day one does is not the day to discover the Find box never matched it.
	return to_lower_case(smsPlain(row.it.to_string()) + " " + clpKind(row.it)
		+ " " + row.a + " " + row.b + " " + row.c);
}

// --- the filters ---------------------------------------------------------------

void clpFilters(buffer out, clpRow [int] rows) {
	boolean [string] picked = smsPickedTicks(get_property(CLP_PREF_TICKS));

	int [string] kinds;
	int [string] pics;
	int [string] holds;
	string [string] holdText;

	foreach i, row in rows {
		foreach j, kind in clpKinds(row.it) {
			kinds[kind] = kinds[kind] + 1;
		}

		boolean [string] seen;
		seen[row.a] = true;
		seen[row.b] = true;
		seen[row.c] = true;
		foreach pic in seen {
			pics[pic] = pics[pic] + 1;
		}

		string hold = row.held > 0 ? "have" : "none";
		holds[hold] = holds[hold] + 1;
	}

	holdText["have"] = "already have one";
	holdText["none"] = "none on hand";
	// Written in whether or not anything fell into them, so the pair reads as a
	// pair: a group that silently loses one of its two ticks looks like a page
	// that has forgotten how to count rather than like an answer.
	if (!(holds contains "have")) holds["have"] = 0;
	if (!(holds contains "none")) holds["none"] = 0;

	out.append("<label class='sms-find'>Find <input type='search' id='clp-find'"
		+ " placeholder='item, picture, or type' autocomplete='off'"
		+ " title='Matches the item&#39;s name, the pictures it is made from, and"
		+ " the kind of thing it is'></label>\n");

	// THE PICTURES GROUP IS THE ONE WORTH HAVING, and it is why these ticks are not
	// simply a type filter. The pictures are the question the skill itself asks, so
	// "what can I make out of the clock" is the question the page ought to answer,
	// and the counts beside the ticks say how many combinations each picture
	// appears in before anybody clicks anything.
	smsFilterGroup(out, "Made from", "p", pics, false, picked);
	smsFilterGroup(out, "Type", "k", kinds, false, picked);
	smsFilterGroupTokens(out, "Show only", "h", holds, holdText, false, picked);
}

// --- the table -------------------------------------------------------------------

// The three pictures, as KoL's own images, in the order the row carries them.
//
// ORDER MEANS NOTHING TO THE GAME -- donut, bomb, bomb makes exactly what bomb,
// donut, bomb makes -- so the strip is not an instruction to touch them in this
// order. It is held stable only so the same row reads the same way twice.
string clpPicStrip(clpRow row) {
	string [int] three;
	three[0] = row.a;
	three[1] = row.b;
	three[2] = row.c;

	buffer b;
	b.append("<span class='clp-pics'>");
	foreach i, pic in three {
		b.append("<img class='clp-pic' src='" + clpPictureSrc(pic) + "' alt='"
			+ smsAttr(pic) + "' title='" + smsAttr(pic) + "' loading='lazy'>");
	}
	b.append("</span>");
	return b.to_string();
}

// Why a row has no live button, in the words that say what to do about it.
//
// THE THREE REASONS ARE NOT THE SAME KIND OF THING and a single "cannot be
// summoned" would flatten them: one is a Tome to go and buy, one waits for
// rollover, and one will not change until the path does. creatable_amount() is
// what decides whether the button is live -- KoLmafia's own answer, folding in all
// three -- and this only has to say which of them it was.
string clpWhyNot(clpRow row, boolean tome, int left) {
	if (!tome) return "You do not have the Tome of Clip Art.";
	if (!row.standard) return "This path's restrictions put it out of reach.";
	if (left < 1) return "No Tome summons left today.";
	return "KoLmafia says this cannot be summoned right now.";
}

string clpButton(clpRow row, boolean tome, int left) {
	if (row.makeable > 0) {
		return "<button type='button' class='sms-btn clp-go'>Summon</button>";
	}
	return "<button type='button' class='sms-btn clp-go' disabled title='"
		+ smsAttr(clpWhyNot(row, tome, left)) + "'>Summon</button>";
}

string clpTh(string label, string key, boolean numeric, string why) {
	return "<th class='sms-th" + (numeric ? " sms-num" : "") + "'"
		+ (key == "" ? "" : " data-sort='" + key + "' tabindex='0' role='button'")
		+ (why == "" ? "" : " title='" + smsAttr(why) + "'")
		+ ">" + label + (key == "" ? "" : "<span class='sms-arrow'></span>") + "</th>";
}

void clpRowOut(buffer out, clpRow row, boolean tome, int left) {
	string name = smsPlain(row.it.to_string());

	// The item id, because that is what clp_do.ash is told and what it checks: a
	// name would have to survive a round trip through a form field and back into
	// an item, and the id cannot be misread.
	string facets = clpFacets(row);
	out.append("<tr class='sms-row clp-row' data-item='" + to_int(row.it) + "'");
	out.append(" data-f=\"" + facets.substring(1, facets.length()) + "\"");
	out.append(" data-s=\"" + smsAttr(clpSearchable(row)) + "\"");
	// The name twice, lower-cased to sort by and exact to say. The exact one is an
	// attribute rather than something the script digs out of the cell: the cell
	// holds the name and then a block of boxes, so reading it back means trusting
	// that the first text node is still the name, which is true until somebody adds
	// anything in front of it.
	out.append(" data-name=\"" + smsAttr(to_lower_case(name)) + "\"");
	out.append(" data-plain=\"" + smsAttr(name) + "\"");
	out.append(" data-kind=\"" + smsAttr(clpKind(row.it)) + "\"");
	out.append(" data-held='" + row.held + "'");
	out.append(" data-worth='" + row.price + "'>");

	out.append("<td class='sms-pic'><a href='#' class='sms-desc' data-desc='"
		+ smsAttr(row.it.descid) + "' title='What " + smsAttr(name) + " is'>"
		+ "<img src='/images/itemimages/" + smsAttr(row.it.image)
		+ "' alt='' loading='lazy' class='sms-img'></a></td>");

	// The name, then what the thing does under it. smsBoxesFor is the shared
	// item-level builder: a consumable's adventures and organ cost, the item's own
	// modifiers, the modifiers of any effect it grants, and last the prose the item
	// says about itself -- which is where "Destroys opponent" and "Banish monster
	// for 20 adv" end up, since no modifier carries either.
	// THE NAME GOES TO THE WIKI, and the icon beside it opens KoL's own description:
	// two links on a row, each answering a different question. The wiki is where
	// "where does this come from, what is it worth doing with" is written down, and
	// the description is what the item says about itself. Same pair, and the same
	// smsWikiSearch, that Summon my Summoner's rows carry.
	//
	// smsWikiSearch decodes the name's entities before encoding the URL, which is
	// why it is right even for the names KoLmafia stores HTML-encoded -- none of
	// these sixty is one, but the helper is the shared one for a reason.
	out.append("<td class='sms-name'><a class='sms-wiki' target='_blank'"
		+ " referrerpolicy='no-referrer' href='" + smsAttr(smsWikiSearch(name))
		+ "'>" + smsAttr(name) + "</a>");
	string boxes = smsBoxesFor(row.it);
	if (boxes != "") {
		out.append("<div class='sms-mods clp-does'>" + boxes + "</div>");
	} else {
		// THREE OF THE SIXTY HAVE NOTHING TO SAY HERE, and the blank is accurate
		// rather than broken: KoLmafia's items.txt carries no modifier, no granted
		// effect and no enchantment text for the box of Familiar Jacks, borrowed
		// time or the 4:20 bomb, so there is nothing of KoLmafia's to print. Said
		// out loud because three empty cells among fifty-seven full ones read as a
		// page that failed, and because the thing that does know is one click away
		// on the icon beside it.
		out.append("<div class='sms-mods clp-does clp-silent'>KoLmafia records no enchantment"
			+ " for this &mdash; the icon opens KoL&rsquo;s own description.</div>");
	}
	out.append("</td>");

	out.append("<td class='clp-pic-cell'>" + clpPicStrip(row) + "</td>");
	out.append("<td class='clp-kind'>" + smsAttr(clpKind(row.it)) + "</td>");
	// Its own class as well as sms-num, because clp.js rewrites this one cell after
	// a summon and finds it by class rather than by counting columns.
	out.append("<td class='sms-num clp-held'>"
		+ (row.held > 0 ? row.held.to_string() : "&mdash;") + "</td>");

	// Worth, and which record said so, because the two answer different questions:
	// Irrat's file estimates what one is worth, and KoLmafia's own record is what
	// somebody was last seen asking for one.
	out.append("<td class='sms-num'>");
	if (row.price > 0) {
		out.append(to_string(row.price, "%,d"));
		if (row.priceFrom == "mall") out.append("<div class='clp-from'>last asked</div>");
	} else {
		out.append("&mdash;");
	}
	out.append("</td>");

	out.append("<td class='clp-act'>" + clpButton(row, tome, left) + "</td>");
	out.append("</tr>\n");
}

void clpTable(buffer out, clpRow [int] rows, boolean tome, int left) {
	out.append("<table class='sms-table' id='clp-table'><thead><tr>");
	out.append(clpTh("", "", false, ""));
	out.append(clpTh("Item", "name", false, "What the three pictures make"));
	out.append(clpTh("Made from", "", false,
		"The three pictures to touch. Their order does not matter."));
	out.append(clpTh("Type", "kind", false, "What kind of thing it is"));
	out.append(clpTh("Have", "held", true,
		"How many are already within reach -- inventory, plus wherever KoLmafia is"
		+ " allowed to fetch from"));
	out.append(clpTh("Worth", "worth", true,
		"What one is worth where Irrat's file has a row for it, and otherwise what"
		+ " KoLmafia last recorded somebody asking"));
	out.append(clpTh("", "", false, ""));
	out.append("</tr></thead>\n<tbody id='clp-body'>\n");

	foreach i, row in rows {
		clpRowOut(out, row, tome, left);
	}

	out.append("</tbody></table>\n");
}

// --- the page ---------------------------------------------------------------------

void main() {
	buffer out;
	clpRow [int] rows = clpRows();
	boolean tome = clpHaveTome();
	int left = clpSummonsLeft();

	out.append("<html>\n<head>\n");
	out.append("<title>Summon Clip Art</title>\n");
	out.append("<meta charset='utf-8'>\n");
	out.append("<meta name='viewport' content='width=device-width, initial-scale=1'>\n");
	out.append(smsStyleLink("sms.css") + "\n");
	out.append("</head>\n<body>\n<div id='clp'>\n");

	smsBoxStart(out, "clp-head", "Summon Clip Art", true, true);
	out.append("<p class='sms-note'>Three of the ten pictures make one of sixty"
		+ " items, and which three is the whole of the decision &mdash; the game"
		+ " asks it without telling you any of the answers. <b>Have</b> is what is"
		+ " already within reach, which is your inventory plus wherever KoLmafia"
		+ " is allowed to fetch from. The worth is what the item is worth where"
		+ " Irrat's file has a row for it, and otherwise what KoLmafia last"
		+ " recorded somebody asking &mdash; which the row says, because the two"
		+ " are not the same claim. Nothing here searches the mall, and nothing"
		+ " here buys. A summon is made by KoLmafia itself, which already knows"
		+ " which three pictures each item wants.</p>\n");

	// Written here rather than by the script: it is KoLmafia's number and does not
	// depend on a choice, so there is no reason for the reader to watch it appear.
	// clp.js rewrites it after a summon, which is the one moment it can change.
	if (!tome) {
		out.append("<div class='clp-warn'>You do not have the Tome of Clip Art, so"
			+ " nothing here can be summoned. The page is still worth reading for"
			+ " what the sixty combinations are.</div>\n");
	} else {
		out.append("<div id='clp-left' class='clp-left'><b>"
			+ (left > 0 ? left + (left == 1 ? " summon left today" : " summons left today")
				: "No summons left today")
			+ "</b>");
		// SAID IN WORDS BECAUSE IT IS THE PART PEOPLE GET WRONG: in a run the three
		// are one allowance shared across all six Tomes, so a Snowcone spent this
		// morning is a clip art summon gone. In aftercore each Tome has three of its
		// own. KoLmafia's count above already knows which of the two you are in;
		// this only says so.
		out.append(" &mdash; " + (can_interact()
			? "three a day for clip art alone, out of a run"
			: "three a day shared with your other Tomes, in a run"));
		out.append("</div>\n");
	}
	smsBoxEnd(out);

	// Closed, so a reader who never opens the filters pays one bar's height for
	// them instead of a screenful. What a folded box would have said is already on
	// the page: the tally line says how many rows are showing whenever anything is
	// narrowing them.
	smsBoxStart(out, "clp-filter-box", "Filters", false, false);
	clpFilters(out, rows);
	smsBoxEnd(out);

	out.append("<div id='clp-tally' class='clp-tally'></div>\n");
	out.append("<div id='clp-said' class='clp-said'></div>\n");

	clpTable(out, rows, tome, left);

	// The password and the remembered sort, handed over rather than left for the
	// script to ask for. The sort is applied by clp.js rather than here because the
	// arrow and the aria-sort have to agree with whatever ordered the rows, and
	// that is one code path in the script -- the same one a click goes through.
	out.append("<script type='text/javascript'>var clpPwd = \"" + my_hash() + "\";"
		+ " var clpSort = " + smsJsonText(get_property(CLP_PREF_SORT)) + ";</script>\n");
	out.append(smsScriptTag("sms.js") + "\n");
	out.append(smsScriptTag("clp.js") + "\n");
	out.append("</div>\n</body>\n</html>\n");

	out.write();
}
