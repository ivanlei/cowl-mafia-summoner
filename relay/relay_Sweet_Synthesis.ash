// relay_Sweet_Synthesis.ash -- the candy picker, on a page of its own.
//
// KoLmafia lists any relay/relay_<Name>.ash in the relay browser's Scripts menu,
// underscores becoming spaces, so this arrives as "Sweet Synthesis" -- the same
// route every other page here takes.
//
// WHY NOT KoL'S OWN PAGE. Casting the skill in game lands you on choice 1217 with
// two dropdowns of candy and no way to know what any pair makes. That is the one
// place the decision is already being made, and decorating it would still be no
// use: it is reachable only BY CASTING, so you cannot look at it while deciding
// whether to. A page of its own can be read any time, and acts through
// sweet_synthesis() rather than through the choice.
//
// WHAT IS ON IT. The fifteen effects, then the candy on hand as two tables:
// Candy A, and the candies that pair with it for the effect you picked. The
// tables sort by any heading and narrow behind the Filters box, and the filter
// the page is built around is WHAT A CANDY WOULD COST YOU -- most candy is a
// potion with an effect of its own, so spending one destroys that potion.
//
// WHAT IS DRAWN HERE AND WHAT IS DRAWN IN THE BROWSER, which is not the split
// the other pages here use and is worth saying why. Everything that does not
// depend on a choice is written below: the note, the spleen line, the filter
// box with its counts. THE TABLES CANNOT BE. Candy A's list is the candies that
// have at least one partner for the effect you picked, and Candy B's is the
// partners of the candy you then pick -- so at load there is no effect, no
// candy, and no rows to write. Picking either one re-narrows the other table,
// and a round trip per press would be a request every time a reader changed
// their mind. So the rows are syn.js's, out of the one JSON block below, and
// nothing is fetched: Beret Busking is server-rendered for the opposite reason,
// written down in its own header.

import "relay/syn_data.ash";
import "relay/sms_filters.ash";

// The counts beside the ticks, over the candy actually on hand.
//
// Counted here rather than in the browser so the panel arrives with its numbers
// in it. syn.js moves them as the chosen effect changes -- the question a count
// answers is "how many of THESE have +item" -- but it moves the numbers in the
// spans written below rather than rebuilding the panel, so the markup has one
// author.
void synFilters(buffer out, synRow [int] rows) {
	boolean [string] picked = smsPickedTicks(get_property(SYN_PREF_TICKS));

	int [string] kinds;
	int [string] cats;
	string [string] catText;
	int [string] allows;
	string [string] allowText;

	foreach i, r in rows {
		if (r.held < 1) continue;
		kinds[r.type] = kinds[r.type] + 1;
		float [string] mags;
		synCatsFor(r.it, mags);
		foreach key in mags cats[key] = cats[key] + 1;
		// THE ALLOWANCES COUNT WHAT THEY WOULD LET IN, which is the number that
		// answers "what am I holding back", so they are counted over every
		// candy on hand rather than over what the other ticks leave.
		if (r.choc) allows["choc"] = allows["choc"] + 1;
		if (r.black) allows["black"] = allows["black"] + 1;
	}

	foreach i, c in synCats() {
		// Every category gets a tick, including the ones nothing on hand is in:
		// a box reading 0 says "none of yours does this", and a box that is not
		// there says nothing at all. The counts move with the chosen effect
		// anyway, so a 0 now may not be a 0 in a moment.
		if (!(cats contains c.key)) cats[c.key] = 0;
		catText[c.key] = c.label;
	}
	allowText["choc"] = "chocolates";
	allowText["black"] = "blacklisted candy";
	if (!(allows contains "choc")) allows["choc"] = 0;
	if (!(allows contains "black")) allows["black"] = 0;

	out.append("<label class='sms-find'>Find <input type='search' id='syn-find'"
		+ " placeholder='candy, effect, or what it gives' autocomplete='off'"
		+ " title='Matches the candy&#39;s name, the effect it would have given you,"
		+ " and what that effect does'></label>\n");

	// THE HEADINGS CARRY THE POLARITY, and that is the only reason these three
	// can sit in one panel: two of them narrow and one widens, and nothing but
	// the wording says which. "Also allow as ingredients" is a different
	// instruction from "Show only", and a bare row of ticks had nowhere to
	// write either.
	smsFilterGroup(out, "Show only these kinds", "k", kinds, false, picked);
	smsFilterGroupTokens(out, "Show only candies whose own effect gives", "c",
		cats, catText, true, picked);
	smsFilterGroupTokens(out, "Also allow as ingredients", "a", allows, allowText,
		false, picked);
}

void main() {
	buffer out;
	synRow [int] rows = synRows();

	out.append("<html>\n<head>\n");
	out.append("<title>Sweet Synthesis</title>\n");
	out.append("<meta charset='utf-8'>\n");
	out.append("<meta name='viewport' content='width=device-width, initial-scale=1'>\n");
	out.append(smsStyleLink("sms.css") + "\n");
	out.append("</head>\n<body>\n<div id='syn'>\n");

	smsBoxStart(out, "syn-head", "Sweet Synthesis", true, true);
	out.append("<p class='sms-note'>Two candies, one spleen, thirty turns. Which"
		+ " of the fifteen you get is fixed by the two candies: the tier by"
		+ " whether each is simple or complex, and which of the tier's five by"
		+ " the sum of their item numbers. <b>Held</b> is what a cast can"
		+ " actually reach, which is your inventory plus wherever KoLmafia is"
		+ " allowed to fetch from. The price is what the item is worth where"
		+ " Irrat's file has a row for it, and otherwise what KoLmafia last"
		+ " recorded somebody asking -- which the row says, because the two are"
		+ " not the same claim. Nothing here searches the mall, and nothing"
		+ " here buys.</p>\n");

	// Written here rather than by the script: both numbers are KoLmafia's and
	// neither depends on a choice, so there is no reason for the reader to watch
	// the line appear. syn.js rewrites it after a cast, which is the one moment
	// it can change.
	int used = my_spleen_use();
	int limit = spleen_limit();
	int left = limit - used;
	if (left < 0) left = 0;
	out.append("<div id='syn-spleen' class='syn-spleen'><b>" + used + " of " + limit
		+ " spleen used today</b> &mdash; "
		+ (left > 0 ? left + (left == 1 ? " cast left" : " casts left")
			: "nothing left to spend") + "</div>\n");
	if (!have_skill($skill[Sweet Synthesis])) {
		out.append("<div class='syn-warn'>You do not know Sweet Synthesis, so"
			+ " nothing here can be cast.</div>\n");
	}
	smsBoxEnd(out);

	smsBoxStart(out, "syn-effect-box", "The Effect", true, false);
	out.append("<div id='syn-effects' class='syn-effects'></div>\n");
	smsBoxEnd(out);

	// Closed, so a reader who never opens the filters pays one bar's height for
	// them instead of a screenful. What a folded box would have said is already
	// on the page: each table's heading says how many of its candies are showing
	// whenever anything is narrowing it.
	smsBoxStart(out, "syn-filter-box", "Filters", false, false);
	synFilters(out, rows);
	smsBoxEnd(out);

	out.append("<div id='syn-said' class='syn-said'></div>\n");

	out.append("<div class='syn-tables'>\n");
	out.append("<div class='syn-col'>\n");
	out.append("<h2 id='syn-head-a' class='syn-col-head'>Candy A</h2>\n");
	out.append("<div id='syn-rows-a' class='syn-rows'></div>\n");
	out.append("</div>\n");
	out.append("<div class='syn-col'>\n");
	out.append("<h2 id='syn-head-b' class='syn-col-head'>Candy B</h2>\n");
	out.append("<div id='syn-rows-b' class='syn-rows'></div>\n");
	out.append("</div>\n");
	out.append("</div>\n");

	// ONE PARSE FOR THE LOT, in a script block rather than an attribute a row,
	// the way every other page here hands its facts over. No request at all: the
	// page that used to live elsewhere fetched this, and a fetch buys nothing
	// when the server writing the page is the one with the answers.
	out.append("<script type='application/json' id='syn-data'>");
	out.append(synJson());
	out.append("</script>\n");

	out.append("<script type='text/javascript'>var synPwd = \"" + my_hash() + "\";</script>\n");
	out.append(smsScriptTag("sms.js") + "\n");
	out.append(smsScriptTag("syn.js") + "\n");
	out.append("</div>\n</body>\n</html>\n");

	out.write();
}
