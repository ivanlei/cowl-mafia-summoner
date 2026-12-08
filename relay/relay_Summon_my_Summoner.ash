// Summon my Summoner -- every monster you can put in front of you on purpose.
//
// The page only arranges what relay/sms_data.ash returns. Everything it knows
// is gathered once, before a row is drawn, and each row carries its own facts
// in a data- attribute, so filtering, searching and the detail panel are the
// browser's work and need no second request. The name in KoLmafia's relay menu
// comes from this file's name, which is why it is spelt the way it is.

import "relay/sms_data.ash";

// --- the wiki -----------------------------------------------------------------------------------

// Searched rather than linked straight at a page, the same way our other pages
// do it: a monster whose wiki page is named for a disambiguation ("Knob Goblin
// Elite Guard (monster)") still lands, and a name we have slightly wrong lands
// on a search instead of a red link.
string smsWiki(smsMon row) {
	string looking = row.mon.wiki_name == "" ? row.name : row.mon.wiki_name;
	return "https://wiki.kingdomofloathing.com/index.php?go=Go&amp;search=" + looking.url_encode();
}

// --- what a row says about itself ---------------------------------------------------------------

// The tokens the filters match on. Space separated in one attribute rather than
// an attribute each, because a filter is then one indexOf over a short string
// and hiding a thousand rows stays instant.
string smsFacets(smsMon row) {
	buffer f;
	// The four route tokens all start "rt-" so that they are ONE group to the
	// filter, which ORs within a group and ANDs across them. Spelt as four
	// unrelated words -- fx1, mm1, route0 -- each was its own group, and ticking
	// "a bot can fax it" and "neither" asked for monsters that were both and
	// showed an empty table.
	if (row.canFax) f.append(" rt-fax");
	if (row.wishable) f.append(" rt-wish");
	if (row.samples == 0) f.append(" rt-mimic");
	if (row.samples > 0) f.append(" rt-locked");
	if (!row.canFax && !row.wishable && row.samples != 0) f.append(" rt-none");

	f.append(" ph-" + smsSlug(row.phylum));
	f.append(" el-" + smsSlug(row.element));
	foreach i, g in row.groups {
		f.append(" zg-" + smsSlug(g));
	}
	if (row.boss) f.append(" fl-boss");
	if (row.instakill) f.append(" fl-instakill");
	if (row.fact != "") f.append(" fl-fact");
	if (count(row.zones) == 0) f.append(" fl-nozone");
	if (count(row.drops) > 0) f.append(" fl-drops");
	if (row.retired) f.append(" fl-retired");
	return f.to_string().substring(1, f.length());
}

// Everything the find box looks through, lower case and already joined: the
// monster's name, every item it drops, every zone and zone group it is in, its
// phylum and element, and any category a bot files it under. Doing this here
// rather than in the browser is what lets the find box search four different
// kinds of thing without parsing 1,400 rows of JSON first.
string smsSearchable(smsMon row) {
	buffer s;
	s.append(row.name);
	s.append(" " + row.phylum);
	if (row.element != "none") s.append(" " + row.element);
	foreach i, d in row.drops {
		s.append(" " + smsPlain(d.thing.to_string()));
	}
	foreach i, z in row.zones {
		s.append(" " + z);
	}
	foreach i, g in row.groups {
		s.append(" " + g);
	}
	foreach i, c in row.botCats {
		s.append(" " + c);
	}
	// The bot's own key too, so "easyfax" in the find box answers "what does that
	// one carry" -- which is the question somebody with one bot in their clan asks.
	foreach i, b in row.bots {
		s.append(" " + b);
	}
	foreach i, t in row.subTypes {
		s.append(" " + t);
	}
	return s.to_string().to_lower_case();
}

// The row's own facts, for the detail panel. Parsed only when a row is opened,
// which is why the whole catalogue can sit in the page at once.
string smsRowJson(smsMon row) {
	buffer j;
	j.append("{\"id\":" + row.id);
	j.append(",\"n\":\"" + smsJson(row.name) + "\"");
	j.append(",\"img\":\"" + smsJson(row.image) + "\"");
	j.append(",\"ph\":\"" + smsJson(row.phylum) + "\"");
	j.append(",\"el\":\"" + smsJson(row.element) + "\"");
	j.append(",\"atk\":" + row.atk + ",\"def\":" + row.def + ",\"hp\":" + row.hp);
	j.append(",\"ml\":" + row.meatLow + ",\"mh\":" + row.meatHigh);
	j.append(",\"boss\":" + (row.boss ? "1" : "0"));
	j.append(",\"wish\":" + (row.wishable ? "1" : "0"));
	j.append(",\"ik\":" + (row.instakill ? "1" : "0"));
	j.append(",\"fact\":\"" + smsJson(smsPlain(row.fact)) + "\"");
	j.append(",\"fk\":\"" + smsJson(row.factKind) + "\"");
	j.append(",\"fax\":" + (row.canFax ? "1" : "0"));
	j.append(",\"copy\":" + (row.copyable ? "1" : "0"));
	j.append(",\"sw\":" + (row.canSword ? "1" : "0"));
	j.append(",\"ret\":" + (row.retired ? "1" : "0"));
	j.append(",\"s\":" + row.samples);

	j.append(",\"st\":[");
	foreach i, t in row.subTypes {
		if (i > 0) j.append(",");
		j.append("\"" + smsJson(t) + "\"");
	}
	j.append("],\"z\":[");
	foreach i, z in row.zones {
		if (i > 0) j.append(",");
		j.append("\"" + smsJson(z) + "\"");
	}
	j.append("],\"g\":[");
	foreach i, g in row.groups {
		if (i > 0) j.append(",");
		j.append("\"" + smsJson(g) + "\"");
	}
	j.append("],\"bots\":[");
	foreach i, b in row.bots {
		if (i > 0) j.append(",");
		j.append("\"" + smsJson(b) + "\"");
	}
	j.append("],\"cats\":[");
	foreach i, c in row.botCats {
		if (i > 0) j.append(",");
		j.append("\"" + smsJson(c) + "\"");
	}
	j.append("],\"d\":[");
	foreach i, d in row.drops {
		if (i > 0) j.append(",");
		string dn = smsPlain(d.thing.to_string());
		j.append("{\"n\":\"" + smsJson(dn) + "\"");
		j.append(",\"img\":\"" + smsJson(d.thing.image) + "\"");
		// To two decimals, not one: a 0.33% boss drop printed as 0.3% beside a Value worked
		// out from 0.33% is the page disagreeing with itself, and the script trims the
		// trailing zeros so an ordinary 25.00 still reads "25".
		j.append(",\"r\":" + to_string(d.rate, "%.2f"));
		j.append(",\"w\":\"" + smsJson(smsDropWords(d.flag)) + "\"");
		// The flag letter as well as its words: the words are for reading, the letter is what
		// decides whether the drop can be counted and whether +item moves it.
		j.append(",\"fg\":\"" + smsJson(d.flag) + "\"");
		j.append(",\"p\":" + d.price + ",\"pf\":\"" + smsJson(d.priceFrom) + "\"");
		// Only for a multidrop: the count and the range it came from. Every other drop gives
		// one, the script reads a missing "ea" as 1, and writing both fields on all 3,861
		// drops would be 46KB of JSON saying nothing 3,782 times.
		if (d.flag == "m") {
			j.append(",\"ea\":" + to_string(d.each, "%.1f"));
			j.append(",\"es\":\"" + smsJson(d.eachSpec) + "\"");
		}
		j.append(",\"q\":" + (d.thing.quest ? "1" : "0") + "}");
	}
	j.append("]}");
	return j.to_string();
}

// --- the table ----------------------------------------------------------------------------------

// Where it lives, in the width of a column: one zone, and a count of the rest.
// The whole list is in the panel, and all of it is in the find box either way.
string smsZoneCell(smsMon row) {
	if (count(row.zones) == 0) return "<span class='sms-none'>nowhere</span>";
	string first = row.zones[0];
	if (count(row.zones) == 1) return smsAttr(first);
	return smsAttr(first) + " <span class='sms-more'>+" + (count(row.zones) - 1) + "</span>";
}

// A wish names a monster rather than copying one, which is why it is a column of
// its own and not a footnote on the other two: 24 monsters here can be reached
// by nothing else, and 209 copyable ones cannot be reached this way at all.
string smsWishCell(smsMon row) {
	if (row.wishable) return "<span class='sms-yes'>yes</span>";
	return "<span class='sms-none'>no</span>";
}

// The mimic column has four answers, not two, and they are not the same answer:
// "yes", "locked and this far off", "no" (the bank does not carry it), and "the
// bank has never been read, so this page does not know". Showing the last as a
// no would be the page making something up.
string smsMimicCell(smsMon row) {
	if (row.samples == 0) return "<span class='sms-yes'>yes</span>";
	if (row.samples > 0) {
		return "<span class='sms-part'>" + row.samples + " short</span>";
	}
	if (!smsBankRead()) return "<span class='sms-unknown' title='Refresh to read the bank'>?</span>";
	return "<span class='sms-none'>no</span>";
}

// The row's own facts are NOT in an attribute. They were, and the page came out
// 2.8MB: a row's JSON holds about forty double quotes, each of which costs six
// characters as &quot; inside an attribute, and that escaping alone was 918KB of
// the page. Written once as a JSON array in a <script> block instead, where a
// double quote is a double quote, the same facts cost a third as much and the
// browser parses them in one call rather than 1,400. Each row says which entry
// of that array is its own.
void smsRow(buffer out, int at, smsMon row) {
	out.append("<tr class='sms-row' data-i='" + at + "' data-f=\"" + smsFacets(row) + "\"");
	out.append(" data-s=\"" + smsAttr(smsSearchable(row)) + "\"");
	// The arithmetic behind the Meat columns, and only that: see smsDropPack.
	if (count(row.drops) > 0) out.append(" data-d='" + smsDropPack(row.drops) + "'");
	out.append(" tabindex='0'>");

	out.append("<td class='sms-pic'><img src='/images/adventureimages/" + smsAttr(row.image)
		+ "' alt='' loading='lazy' class='sms-img'></td>");
	out.append("<td class='sms-name'><a class='sms-wiki' target='_blank' rel='noreferrer'"
		+ " href='" + smsWiki(row) + "'>" + smsAttr(row.name) + "</a></td>");
	out.append("<td>" + smsAttr(row.phylum) + "</td>");
	out.append("<td class='sms-el sms-el-" + smsSlug(row.element) + "'>"
		+ (row.element == "none" ? "<span class='sms-none'>&mdash;</span>" : smsAttr(row.element))
		+ "</td>");
	out.append("<td class='sms-zone'>" + smsZoneCell(row) + "</td>");
	out.append("<td class='sms-num'>" + (count(row.drops) == 0
		? "<span class='sms-none'>&mdash;</span>" : to_string(count(row.drops))) + "</td>");
	// Written empty and filled by the script before the first paint, because their two inputs
	// are the reader's and the server has no idea what they will be. A row with no drops is an
	// em dash the script never touches.
	string blank = count(row.drops) == 0 ? "<span class='sms-none'>&mdash;</span>" : "";
	out.append("<td class='sms-num sms-worth'>" + blank + "</td>");
	out.append("<td class='sms-num sms-worth sms-longrun'>" + blank + "</td>");
	out.append("<td class='sms-route'>" + (row.canFax
		? "<span class='sms-yes'>yes</span>" : "<span class='sms-none'>no</span>") + "</td>");
	out.append("<td class='sms-route'>" + smsWishCell(row) + "</td>");
	out.append("<td class='sms-route'>" + smsMimicCell(row) + "</td>");
	// Not a fourth route: the three before it put the monster in front of you, this one says
	// whether the Sword of S Words can carry its drop table into other fights instead.
	out.append("<td class='sms-route'>" + (row.canSword
		? "<span class='sms-yes'>yes</span>" : "<span class='sms-none'>no</span>") + "</td>");
	out.append("</tr>\n");
}

string smsTh(string label, string key, boolean numeric) {
	return "<th class='sms-th" + (numeric ? " sms-num" : "") + "' data-sort='" + key
		+ "' tabindex='0' role='button'>" + label + "<span class='sms-arrow'></span></th>";
}

// --- the filters ---------------------------------------------------------------------------------

// One group of ticks, from a count per value. Nothing ticked means the group
// does not narrow anything, which is what lets a group hold two dozen phyla
// without the page opening with two dozen decisions already made.
void smsFilterGroup(buffer out, string heading, string prefix, int [string] counts, boolean tall) {
	if (count(counts) == 0) return;
	out.append("<div class='sms-group'><div class='sms-group-head'>" + heading + "</div>\n");
	out.append("<div class='sms-ticks" + (tall ? " sms-ticks-tall" : "") + "'>\n");
	// The columns live INSIDE the scrolling box, never on it: see sms.css, where putting both on
	// one element sent 78 of the 106 places off the right-hand side with nothing to say so.
	if (tall) out.append("<div class='sms-ticks-cols'>\n");
	// An int-keyed-by-string map comes out of KoLmafia in key order, which is the
	// order a reader looks for a name in.
	foreach label, n in counts {
		out.append("<label class='sms-tick'><input type='checkbox' class='sms-f' value='"
			+ prefix + "-" + smsSlug(label) + "'> " + smsAttr(label)
			+ " <span class='sms-count'>" + n + "</span></label>\n");
	}
	if (tall) out.append("</div>\n");
	out.append("</div></div>\n");
}

// The same thing for a group whose token is NOT the slug of its label.
//
// smsFilterGroup derives the token from the label, which is right wherever the ROW derives its
// token the same way from the same text -- a phylum, an element, a place all do. The flags do
// not: a row says " fl-boss" and the label beside the tick is prose, so deriving the tick's
// token from "can be instakilled" produced fl-can-be-instakilled against a row carrying
// fl-instakill, and every tick in that group matched nothing at all. Counts come in keyed by the
// token, with the prose alongside, so the two halves cannot drift again -- and
// tests/sms.test.js pins that the tokens here are exactly the ones smsFacets writes.
void smsFilterGroupTokens(buffer out, string heading, string prefix, int [string] counts,
	string [string] labels, boolean tall) {
	if (count(counts) == 0) return;
	out.append("<div class='sms-group'><div class='sms-group-head'>" + heading + "</div>\n");
	out.append("<div class='sms-ticks" + (tall ? " sms-ticks-tall" : "") + "'>\n");
	// The columns live INSIDE the scrolling box, never on it: see sms.css, where putting both on
	// one element sent 78 of the 106 places off the right-hand side with nothing to say so.
	if (tall) out.append("<div class='sms-ticks-cols'>\n");
	foreach token, n in counts {
		string label = labels contains token ? labels[token] : token;
		out.append("<label class='sms-tick'><input type='checkbox' class='sms-f' value='"
			+ prefix + "-" + token + "'> " + smsAttr(label)
			+ " <span class='sms-count'>" + n + "</span></label>\n");
	}
	if (tall) out.append("</div>\n");
	out.append("</div></div>\n");
}

void smsFilters(buffer out, smsMon [int] all) {
	int [string] phyla;
	int [string] elements;
	int [string] areas;
	// Keyed by the token a row carries, not by the prose beside the tick; see
	// smsFilterGroupTokens.
	int [string] flags;
	string [string] flagText;
	int withFax = 0;
	int withWish = 0;
	int withMimic = 0;
	int locked = 0;
	int neither = 0;

	foreach i, row in all {
		phyla[row.phylum] = phyla[row.phylum] + 1;
		if (row.element != "none") elements[row.element] = elements[row.element] + 1;
		foreach j, g in row.groups {
			areas[g] = areas[g] + 1;
		}
		if (row.boss) flags["boss"] = flags["boss"] + 1;
		if (row.instakill) flags["instakill"] = flags["instakill"] + 1;
		if (row.fact != "") flags["fact"] = flags["fact"] + 1;
		if (count(row.zones) == 0) flags["nozone"] = flags["nozone"] + 1;
		if (count(row.drops) > 0) flags["drops"] = flags["drops"] + 1;
		if (row.retired) flags["retired"] = flags["retired"] + 1;
		if (row.canFax) withFax = withFax + 1;
		if (row.wishable) withWish = withWish + 1;
		if (row.samples == 0) withMimic = withMimic + 1;
		if (row.samples > 0) locked = locked + 1;
		if (!row.canFax && !row.wishable && row.samples != 0) neither = neither + 1;
	}

	flagText["boss"] = "a boss";
	flagText["instakill"] = "can be instakilled";
	flagText["fact"] = "has a Book of Facts fact";
	flagText["nozone"] = "lives nowhere";
	flagText["drops"] = "drops something";
	// Its zone's root is Removed: gone from the game, so a summon is the only way to meet it
	// ever again. 264 rows, which is why it is a flag and not a place group of its own.
	flagText["retired"] = "retired from the game";

	out.append("<div id='sms-panel' class='sms-panel' hidden>\n");

	boolean haveBank = smsBankRead();

	out.append("<div class='sms-group'><div class='sms-group-head'>How It Can Be Summoned</div>\n");
	out.append("<div class='sms-ticks'>\n");
	out.append("<label class='sms-tick'><input type='checkbox' class='sms-f' value='rt-fax'>"
		+ " A bot can fax it <span class='sms-count'>" + withFax + "</span></label>\n");
	out.append("<label class='sms-tick'><input type='checkbox' class='sms-f' value='rt-wish'>"
		+ " A wish can name it <span class='sms-count'>" + withWish + "</span></label>\n");
	// Before the bank has been read every one of its counts is zero, and a tick
	// offering nought monsters reads as "the bank holds nothing" rather than as
	// "this page has not looked". Say which it is instead of offering the tick.
	if (haveBank) {
		out.append("<label class='sms-tick'><input type='checkbox' class='sms-f' value='rt-mimic'>"
			+ " The bank can extract it <span class='sms-count'>" + withMimic + "</span></label>\n");
		if (locked > 0) {
			out.append("<label class='sms-tick'><input type='checkbox' class='sms-f' value='rt-locked'>"
				+ " In the bank but still locked <span class='sms-count'>" + locked
				+ "</span></label>\n");
		}
		out.append("<label class='sms-tick'><input type='checkbox' class='sms-f' value='rt-none'>"
			+ " None of the three <span class='sms-count'>" + neither + "</span></label>\n");
	} else {
		out.append("<span class='sms-none'>Refresh the DNA Bank to filter on it too.</span>\n");
	}
	out.append("</div></div>\n");

	smsFilterGroup(out, "Phylum", "ph", phyla, true);
	smsFilterGroup(out, "Attacks With", "el", elements, false);
	smsFilterGroupTokens(out, "Also", "fl", flags, flagText, false);
	smsFilterGroup(out, "Where It Lives", "zg", areas, true);
	// There is no group for a bot's own categories any more. They were a second grouping of the
	// same places, and a worse one: onlyfax's "Twitch Tower" named 5 monsters where the Tower
	// holds 59, one of its 5 lives in the Defiled Cyrpt instead, and easyfax files all 466 of
	// its own under the literal "None". Where a category does name a real zone of KoLmafia's it
	// now feeds the places above (see the fold in smsCatalogue); the rest are still searchable
	// in the find box and still named in the panel's Filed under line.

	out.append("<div class='sms-panel-foot'><button type='button' class='sms-btn'"
		+ " id='sms-clear'>Clear all</button></div>\n");
	out.append("</div>\n");
}

// --- the page -----------------------------------------------------------------------------------

void main() {
	smsMon [int] all = smsCatalogue();

	int faxable = 0;
	int wishable = 0;
	int extractable = 0;
	foreach i, row in all {
		if (row.canFax) faxable = faxable + 1;
		if (row.wishable) wishable = wishable + 1;
		if (row.samples == 0) extractable = extractable + 1;
	}

	buffer out;
	out.append("<!DOCTYPE html>\n<html><head>\n");
	out.append("<title>Summon my Summoner</title>\n");
	// Monster names carry entities and the page's own text has em dashes in it;
	// KoLmafia's relay server puts no charset on what it serves, so say it here
	// or the browser guesses and guesses wrong.
	out.append("<meta charset='utf-8'>\n");
	out.append("<meta name='viewport' content='width=device-width, initial-scale=1'>\n");
	out.append(smsStyleLink("sms.css") + "\n");
	out.append("<script type='text/javascript'>var smsPwd = \"" + my_hash() + "\";</script>\n");
	out.append("</head>\n<body>\n<div id='sms'>\n");

	out.append("<div class='sms-head'>\n<h1>Summon my Summoner</h1>\n");
	out.append("<p class='sms-lede'>Every monster one of three routes can put in front of you:"
		+ " a <b>fax</b> from one of the bots KoLmafia knows, a <b>wish</b> naming it, or an"
		+ " <b>extraction</b> from the Mimic DNA Bank. Click a row for its drops, its numbers and"
		+ " what each route costs. <b>Sword</b> is not a fourth route: it says whether the Sword"
		+ " of S Words can be told to mark this one, so that your next hundred fights drop its"
		+ " loot instead of their own.</p>\n");
	out.append("</div>\n");

	out.append("<p class='sms-note' id='sms-tally'>" + count(all) + " monsters some route reaches"
		+ " &mdash; " + faxable + " a bot can fax, " + wishable + " a wish can name");
	if (smsBankRead()) {
		out.append(", " + extractable + " the bank can extract");
	} else {
		out.append(", and the DNA Bank has not been read yet");
	}
	out.append(". <span class='sms-found' hidden></span></p>\n");

	out.append("<div class='sms-controls'>\n");
	// type=search, so a browser that offers its own clear button in the field
	// offers it here; the page adds none of its own.
	out.append("<label class='sms-find'>Find <input type='search' id='sms-find'"
		+ " placeholder='monster, item, zone or category' autocomplete='off'"
		+ " spellcheck='false'></label>\n");
	out.append("<button type='button' class='sms-btn' id='sms-filters'>Filters"
		+ " <span class='sms-badge' id='sms-badge' hidden>0</span></button>\n");
	out.append("<button type='button' class='sms-btn' id='sms-refresh'>Refresh the DNA Bank"
		+ "</button>\n");
	// The two numbers the Meat columns are worked out from. Both are the reader's own and neither
	// is read off the character: +item is what they will be WEARING for these fights, which is
	// usually not what they have on while looking at this page, and the number of kills is a
	// plan rather than a fact. The script remembers both across a reload.
	out.append("<label class='sms-set'>+item <input type='number' id='sms-item' value='0'"
		+ " min='-100' max='10000' step='25' inputmode='numeric'>%</label>\n");
	out.append("<label class='sms-set'>kills <input type='number' id='sms-kills' value='1'"
		+ " min='0' max='9999' step='1' inputmode='numeric'></label>\n");
	out.append("<label class='sms-set sms-set-tick'><input type='checkbox' id='sms-cond'>"
		+ " count conditional drops</label>\n");
	out.append("</div>\n");
	out.append("<div id='sms-said' class='sms-said'></div>\n");

	// Said once, in the page, rather than left for the reader to work out from the numbers.
	// Nothing about these two columns is obvious, and the difference between them is the whole
	// reason there are two.
	int age = smsOldestPrice(all);
	out.append("<p class='sms-note'>Each rate is raised by +item and capped at 100%."
		+ " <b>Likely</b> is what those kills most likely hand you: whole drops only, so a rate"
		+ " too small to show up in this many kills counts nothing. <b>Long run</b> is the same"
		+ " arithmetic without the rounding &mdash; what the drops average out to if you did it"
		+ " over and over, which counts fractions of items you will never hold. A 0.1% drop of a"
		+ " 44-million-Meat item is the whole gap between them."
		+ " Prices are KoLmafia's own stored mall prices"
		+ (age <= 1 ? " (refreshed today)" : " (oldest " + age + " days old)")
		+ ", or an untradeable item's autosell. A <b>conditional</b> drop only falls while its"
		+ " quest is open, so those are left out unless you tick them; they are half the Meat on"
		+ " this page. A drop that gives <b>several</b> of the item per kill is counted as"
		+ " several, from KoLmafia's own monster data rather than from anything a script can ask"
		+ " it. A <b>+</b> means something could not be counted &mdash; hover it.</p>\n");

	smsFilters(out, all);

	out.append("<div class='sms-wrap'>\n");
	out.append("<table class='sms-table' id='sms-table'><thead><tr>");
	out.append("<th class='sms-th-plain'></th>");
	out.append(smsTh("Monster", "name", false));
	out.append(smsTh("Phylum", "phylum", false));
	out.append(smsTh("Attacks", "element", false));
	out.append(smsTh("Where", "zone", false));
	out.append(smsTh("Drops", "drops", true));
	out.append(smsTh("Likely", "likely", true));
	out.append(smsTh("Long run", "longrun", true));
	out.append(smsTh("Fax", "fax", false));
	out.append(smsTh("Wish", "wish", false));
	out.append(smsTh("Mimic", "mimic", false));
	out.append(smsTh("Sword", "sword", false));
	out.append("</tr></thead>\n<tbody id='sms-body'>\n");
	foreach i, row in all {
		smsRow(out, i, row);
	}
	out.append("</tbody></table>\n</div>\n");
	out.append("<p class='sms-note sms-empty' id='sms-empty' hidden>Nothing matches that.</p>\n");

	// Every row's facts, in row order, parsed by the script the first time a row is
	// opened and not before. type='application/json' rather than a variable, so the
	// browser never runs it as code and a name carrying something that looks like
	// code is just text.
	out.append("<script id='sms-rows' type='application/json'>[");
	foreach i, row in all {
		if (i > 0) out.append(",");
		out.append(smsRowJson(row));
	}
	out.append("]</script>\n");

	// The detail panel is written empty and filled from the row that was clicked,
	// so one panel serves 1,400 rows and the page carries one copy of its markup.
	out.append("<div id='sms-modal' class='sms-modal' hidden>\n");
	out.append("<div class='sms-modal-back' id='sms-modal-back'></div>\n");
	out.append("<div class='sms-modal-box' role='dialog' aria-modal='true'"
		+ " aria-labelledby='sms-modal-name'>\n");
	out.append("<button type='button' class='sms-close' id='sms-close'"
		+ " aria-label='Close'>&times;</button>\n");
	out.append("<div id='sms-modal-body'></div>\n");
	out.append("</div>\n</div>\n");

	out.append("</div>\n");
	out.append(smsScriptTag("sms.js") + "\n");
	out.append("</body></html>\n");
	write(out.to_string());
}
