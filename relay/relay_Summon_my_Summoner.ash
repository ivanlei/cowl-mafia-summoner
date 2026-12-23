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
	// A plain & here, not &amp;. This is a URL, not markup: whoever writes it into HTML escapes
	// it there, once. Baking the entity in looked right in the row -- which puts it straight
	// into an href -- and was wrong in the popup, where the script escapes what it is given and
	// the browser then read the parameter as "amp;search". The wiki got go=Go and no search
	// term at all, which looks like a working link right up until you follow one.
	return "https://wiki.kingdomofloathing.com/index.php?go=Go&search=" + looking.url_encode();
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

	// The same three routes answered the other way, and a SECOND group ("nt-") rather than three
	// more ticks in the first, because the filter ORs within a group and ANDs across them: in one
	// group "wish" and "can't fax" would ask for either and narrow nothing, where as two groups
	// they ask for the wishable monsters a bot cannot fax, which is the question.
	if (!row.canFax) f.append(" nt-fax");
	if (!row.wishable) f.append(" nt-wish");
	// Reading an unknown as "cannot", the same way rt-none does. Before the DNA Bank has been
	// read every row's samples is -1, so every row carries this one -- which is why the tick is
	// not offered until the bank has been read (see smsFilters).
	if (row.samples != 0) f.append(" nt-mimic");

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
	j.append("{\"n\":\"" + smsJson(row.name) + "\"");
	j.append(",\"img\":\"" + smsJson(row.image) + "\"");
	j.append(",\"ph\":\"" + smsJson(row.phylum) + "\"");
	j.append(",\"el\":\"" + smsJson(row.element) + "\"");
	j.append(",\"atk\":" + row.atk + ",\"def\":" + row.def + ",\"hp\":" + row.hp);
	j.append(",\"init\":" + row.init);
	j.append(",\"ml\":" + row.meatLow + ",\"mh\":" + row.meatHigh);
	j.append(",\"boss\":" + (row.boss ? "1" : "0"));
	j.append(",\"ik\":" + (row.instakill ? "1" : "0"));
	j.append(",\"fact\":\"" + smsJson(smsPlain(row.fact)) + "\"");
	j.append(",\"fk\":\"" + smsJson(row.factKind) + "\"");
	j.append(",\"ret\":" + (row.retired ? "1" : "0"));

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
	j.append("],\"d\":[");
	foreach i, d in row.drops {
		if (i > 0) j.append(",");
		string dn = smsPlain(d.thing.to_string());
		j.append("{\"n\":\"" + smsJson(dn) + "\"");
		j.append(",\"img\":\"" + smsJson(d.thing.image) + "\"");
		// The descid, which is what KoL's own description page is keyed by -- and the only
		// handle that is reliably the item, since a NAME is not its identity (the prismatic
		// beret alone wears 34 of them, one of which is a different real hat).
		j.append(",\"di\":\"" + smsJson(d.thing.descid) + "\"");
		// To two decimals, not one: a 0.33% boss drop printed as 0.3% beside a Value worked
		// out from 0.33% is the page disagreeing with itself, and the script trims the
		// trailing zeros so an ordinary 25.00 still reads "25".
		j.append(",\"r\":" + to_string(d.rate, "%.2f"));
		j.append(",\"w\":\"" + smsJson(smsDropWords(d.flag)) + "\"");
		// The flag letter as well as its words: the words are for reading, the letter is what
		// decides whether the drop can be counted and whether +item moves it.
		j.append(",\"fg\":\"" + smsJson(d.flag) + "\"");
		// The page's own price and where it came from, which is Irrat's file unless it had
		// none for the item. KoLmafia's answer follows ONLY when it differs -- 36% of prices
		// are identical, and every one of them is when Irrat's file is not installed -- and the
		// script reads a missing pm as "the same as p", exactly as the row attribute does.
		j.append(",\"p\":" + d.price + ",\"pf\":\"" + smsJson(d.priceFrom) + "\"");
		// Two separate questions, because they have different answers. The FIGURE is the same
		// for most drops Irrat prices, so pm is only written where it is not and the script
		// reads a missing one as "the same as p". The LABEL differs whenever Irrat is the one
		// who priced it -- the panel says "irrat price" on one tab and "mall price" on the
		// other -- so pmf is written on its own terms.
		if (d.priceMafia != d.price) j.append(",\"pm\":" + d.priceMafia);
		if (d.priceMafiaFrom != d.priceFrom) {
			j.append(",\"pmf\":\"" + smsJson(d.priceMafiaFrom) + "\"");
		}
		// Only when Irrat's file has a row for the item: a drop it has never listed has no
		// sales figure, and writing 0 for it would say "nobody bought one" where the truth is
		// "nobody counted". The panel shows the difference, so it needs to be able to see it.
		if (d.inFeed) {
			j.append(",\"sv\":" + d.sold + ",\"sl\":" + d.lastSold);
		}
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
// The whole list is in the panel's Where It Lives, and all of it is in the find
// box either way.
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
		+ " href='" + smsAttr(smsWiki(row)) + "'>" + smsAttr(row.name) + "</a></td>");
	out.append("<td class='sms-zone'>" + smsZoneCell(row) + "</td>");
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

// --- KoL's section box ----------------------------------------------------------------------

// A blue bar with the section's name on it in white, the section's contents under it inside a
// thin blue border. KoL divides every page of its own that way -- "Results:", "2002 Mr. Store"
// -- and a page of ours that invents its own heading instead is a page that does not look like
// the game it is part of.
//
// A <details> and its <summary>, not the game's two-row table: the bar then folds the section
// away by itself, with no script, and still does with scripting off. Which way each box was left
// is remembered in a preference of its own, written by the id below -- see sms_prefs.ash.
//
// `heading` makes the bar the page's own <h1>. A summary may hold one heading element, and the
// box whose name IS the page's name should not have that name twice, once as a heading above it
// and once on the bar.
void smsBoxStart(buffer out, string id, string title, boolean open, boolean heading) {
	out.append("<details id='" + id + "' class='sms-box'" + (open ? " open" : "") + ">\n");
	out.append("<summary class='sms-box-bar'>"
		+ (heading ? "<h1>" + title + "</h1>" : title) + "</summary>\n");
	out.append("<div class='sms-box-body'>\n");
}

void smsBoxEnd(buffer out) {
	out.append("</div></details>\n");
}

// A box's own open-or-shut, from its preference. Unset reads as OPEN for everything but the
// filters, which are the one section a reader has to ask for: a page that opens with its own
// name and its own table folded away looks broken rather than tidy.
boolean smsBoxOpen(string pref, boolean byDefault) {
	string was = get_property(pref);
	if (was == "") return byDefault;
	return was == "true";
}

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
void smsFilterPlaces(buffer out, string heading, string prefix, int [string] counts,
	string [string] rootOf, boolean [string] picked) {
	if (count(counts) == 0) return;
	// No tree, so no roots: every place is the raw zone code smsZonePlaces fell back to, and
	// there would be a heading of one above every tick. The flat list is what that path showed
	// before the sub-headings existed and is still the right answer for it.
	if (count(rootOf) == 0) {
		smsFilterGroup(out, heading, prefix, counts, true, picked);
		return;
	}

	// Both levels in key order, so the headings and the names under each read alphabetically
	// without a sort anywhere.
	int [string, string] byRoot;
	int [string] sized;
	foreach label, n in counts {
		string top = (rootOf contains label) ? rootOf[label] : label;
		byRoot[top, label] = n;
		sized[top] = sized[top] + 1;
	}
	// A root naming one single place is not worth a heading: 18 of the 31 are, half of them
	// repeating the tick underneath word for word ("Astral Plane" over "Astral Plane"). They
	// gather under one heading at the end instead, where they still read alphabetically.
	string loner = "Everywhere Else";
	int [string, string] clustered;
	foreach top, label, n in byRoot {
		if (sized[top] > 1) clustered[top, label] = n;
		else clustered[loner, label] = n;
	}

	out.append("<div class='sms-group'><div class='sms-group-head'>" + heading + "</div>\n");
	out.append("<div class='sms-ticks sms-ticks-tall'>\n");
	// The columns live INSIDE the scrolling box, never on it: see sms.css.
	out.append("<div class='sms-ticks-cols'>\n");
	foreach top in clustered {
		if (top == loner) continue;
		smsPlaceCluster(out, prefix, top, clustered[top], picked);
	}
	// Last rather than in its alphabetical place among the roots, because it is the leftovers
	// of the division rather than one more part of it.
	if (clustered contains loner) smsPlaceCluster(out, prefix, loner, clustered[loner], picked);
	out.append("</div>\n");
	out.append("</div></div>\n");
}

void smsFilters(buffer out, smsMon [int] all) {
	// What was ticked last time, so the page draws itself already filtered. Read once here and
	// handed to every writer below rather than left to the script to re-tick on load: a page
	// that draws all 1,461 rows and then hides 1,200 of them a moment later is a flinch the
	// reader sees every single time.
	boolean [string] picked = smsPickedTicks(get_property(SMS_PREF_TICKS));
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
	int noFax = 0;
	int noWish = 0;
	int noMimic = 0;

	foreach i, row in all {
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
		if (!row.canFax) noFax = noFax + 1;
		if (!row.wishable) noWish = noWish + 1;
		if (row.samples != 0) noMimic = noMimic + 1;
	}

	flagText["boss"] = "a boss";
	flagText["instakill"] = "can instakill";
	flagText["fact"] = "has BofA";
	flagText["nozone"] = "must summon";
	flagText["drops"] = "has drops";
	// Its zone's root is Removed: gone from the game, so a summon is the only way to meet it
	// ever again. 264 rows, which is why it is a flag and not a place group of its own.
	flagText["retired"] = "retired";

	// KoL's own section box: a blue bar with the section's name on it in white, the contents
	// under it inside a thin blue border. A <details>, so the bar folds the box away by itself
	// with no script at all, and a reader who never opens the filters pays one bar's height for
	// them instead of a screenful.
	//
	// THE BAR CARRIES THE NAME AND NOTHING ELSE, which is how the game writes one -- no count
	// of what is ticked, no second line. What a folded box would have said is already on the
	// page: the tally line says "N shown." whenever anything is narrowing the table.
	smsBoxStart(out, "sms-filters", "Filters", smsBoxOpen(SMS_PREF_OPEN, false), false);

	boolean haveBank = smsBankRead();

	out.append("<div class='sms-group'><div class='sms-group-head'>Can Summon With</div>\n");
	out.append("<div class='sms-ticks'>\n");
	out.append("<label class='sms-tick'><input type='checkbox' class='sms-f' value='rt-fax'"
		+ smsTicked(picked, "rt-fax") + "> fax <span class='sms-count'>" + withFax
		+ "</span></label>\n");
	out.append("<label class='sms-tick'><input type='checkbox' class='sms-f' value='rt-wish'"
		+ smsTicked(picked, "rt-wish") + "> wish <span class='sms-count'>" + withWish
		+ "</span></label>\n");
	// Before the bank has been read every one of its counts is zero, and a tick
	// offering nought monsters reads as "the bank holds nothing" rather than as
	// "this page has not looked". Say which it is instead of offering the tick.
	if (haveBank) {
		out.append("<label class='sms-tick'><input type='checkbox' class='sms-f' value='rt-mimic'"
			+ smsTicked(picked, "rt-mimic") + "> mimic <span class='sms-count'>" + withMimic
			+ "</span></label>\n");
		if (locked > 0) {
			out.append("<label class='sms-tick'><input type='checkbox' class='sms-f'"
				+ " value='rt-locked'" + smsTicked(picked, "rt-locked")
				+ "> locked <span class='sms-count'>" + locked + "</span></label>\n");
		}
		out.append("<label class='sms-tick'><input type='checkbox' class='sms-f' value='rt-none'"
			+ smsTicked(picked, "rt-none") + "> none <span class='sms-count'>" + neither
			+ "</span></label>\n");
	} else {
		out.append("<span class='sms-none'>Refresh the DNA Bank to filter on it too.</span>\n");
	}
	out.append("</div></div>\n");

	// The same three routes answered the other way. A group of its own, not three more ticks
	// above: see the nt- tokens in smsFacets for why that is the difference between a useful
	// question and one that narrows nothing.
	out.append("<div class='sms-group'><div class='sms-group-head'>Cannot Summon With</div>\n");
	out.append("<div class='sms-ticks'>\n");
	out.append("<label class='sms-tick'><input type='checkbox' class='sms-f' value='nt-fax'"
		+ smsTicked(picked, "nt-fax") + "> fax <span class='sms-count'>" + noFax
		+ "</span></label>\n");
	out.append("<label class='sms-tick'><input type='checkbox' class='sms-f' value='nt-wish'"
		+ smsTicked(picked, "nt-wish") + "> wish <span class='sms-count'>" + noWish
		+ "</span></label>\n");
	// Unread, the bank makes this every row on the page, which is not an answer; same reason
	// the mimic tick above waits for it.
	if (haveBank) {
		out.append("<label class='sms-tick'><input type='checkbox' class='sms-f' value='nt-mimic'"
			+ smsTicked(picked, "nt-mimic") + "> mimic <span class='sms-count'>" + noMimic
			+ "</span></label>\n");
	}
	out.append("</div></div>\n");

	smsFilterGroupTokens(out, "Also", "fl", flags, flagText, false, picked);

	// A GROUP OF ITS OWN, for one tick, on purpose.
	//
	// Within a group any one tick is enough and across groups all must hold (see smsPure.groupOf),
	// so a sales tick dropped in beside "has drops" in Also would OR with it -- and "cheap to kill
	// AND worth selling" is the pair somebody filtering for a farming route actually wants. Its
	// own prefix makes it AND with everything, and the page's rule that one visual group shares
	// one prefix then forces it to be its own group rather than a stranger inside Also.
	//
	// NO COUNT FROM HERE. The number of rows that qualify depends on the reader's +item, kills
	// and conditional tick, which is why the span is empty and sms.js fills it on every redraw.
	// Working it out here as well would be the one thing this page refuses to do with drop
	// arithmetic: have two implementations that can disagree about the same monster.
	out.append("<div class='sms-group'><div class='sms-group-head'>Sales</div>\n");
	out.append("<div class='sms-ticks'>\n");
	out.append("<label class='sms-tick' title='"
		+ "Of the Meat this row would hand you, at least 95% is in drops whose sales last week "
		+ "cover what you would collect. Needs Irrat's prices: KoLmafia's feed has no sales "
		+ "column.'><input type='checkbox' class='sms-f' value='sv-high'"
		+ smsTicked(picked, "sv-high") + "> high sales volume "
		+ "<span class='sms-count' id='sms-count-sv-high'></span></label>\n");
	out.append("</div></div>\n");
	// smsZones() a second time -- the catalogue has already read it -- rather than a global
	// holding the tree between the two. The cache file it just wrote is fresh by definition, so
	// this is a reread and a parse of a 200-line file and never a fetch, which is a cheaper price
	// than hidden state that the tests would then have to arrange.
	smsFilterPlaces(out, "Where It Lives", "zg", areas, smsPlaceRoots(smsZones()), picked);
	// There is no group for a bot's own categories any more. They were a second grouping of the
	// same places, and a worse one: onlyfax's "Twitch Tower" named 5 monsters where the Tower
	// holds 59, one of its 5 lives in the Defiled Cyrpt instead, and easyfax files all 466 of
	// its own under the literal "None". Where a category does name a real zone of KoLmafia's it
	// now feeds the places above (see the fold in smsCatalogue); the rest are still in the find
	// box, which is the only place left that knows them.

	out.append("<div class='sms-panel-foot'><button type='button' class='sms-btn'"
		+ " id='sms-clear'>Clear all</button></div>\n");
	smsBoxEnd(out);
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
	out.append("<script type='text/javascript'>var smsPwd = \"" + my_hash() + "\";"
		// Whether this page has ever saved its settings the way it saves them now. The script
		// reads it for one purpose only: to carry a reader's old browser-stored numbers over
		// the first time, instead of greeting them with an empty toolbar. See
		// bridgeOldSettings.
		+ " var smsRemembered = " + (get_property(SMS_PREF_ITEM) == "" ? "false" : "true")
		+ ";</script>\n");
	out.append("</head>\n<body>\n<div id='sms'>\n");

	// Once: file_to_buffer reads the whole 245KB file, and both the note below and the price
	// tick further down need the same answer.
	boolean havePrices = smsItemPricesRead();

	// The page's own name, on the bar of the box that holds everything the reader sets. The bar
	// IS the heading -- there is no <h1> above it saying the same thing twice.
	smsBoxStart(out, "sms-header", "Summon My Summoner",
		smsBoxOpen(SMS_PREF_HEAD, true), true);

	out.append("<p class='sms-note' id='sms-tally'>" + count(all) + " monsters some route reaches"
		+ " &mdash; " + faxable + " a bot can fax, " + wishable + " a wish can name");
	if (smsBankRead()) {
		out.append(", " + extractable + " the bank can extract");
	} else {
		out.append(", and the DNA Bank has not been read yet");
	}
	out.append(". <span class='sms-found' hidden></span></p>\n");
	// Said once, plainly, rather than left for the reader to wonder why the price tick is dead.
	// Never fatal: the page draws on KoLmafia's prices, which is what it did before Irrat's
	// file was ever read -- see smsItemPrices.
	if (!havePrices) {
		out.append("<p class='sms-note'>Prices here are KoLmafia&rsquo;s own stored ones."
			+ " Irrat&rsquo;s item prices are not installed, so there is nothing to compare"
			+ " them with and no weekly sales to show. KoLmafia installs them with this page;"
			+ " <code>git checkout libraryaddict/KolItemPrices master</code> adds them by"
			+ " hand.</p>\n");
	}

	out.append("<div class='sms-controls'>\n");
	// type=search, so a browser that offers its own clear button in the field
	// offers it here; the page adds none of its own.
	out.append("<label class='sms-find'>Find <input type='search' id='sms-find'"
		+ " placeholder='monster, item, zone or category' autocomplete='off'"
		+ " spellcheck='false'></label>\n");
	// No Filters button: the box below has KoL's own bar, and the bar is the control. The badge
	// that sat on this button counting what was ticked went with it, by the same rule that keeps
	// the bar to a name -- and the tally line's "N shown." already says when something is
	// narrowing the table, which is what the badge was really for.
	out.append("<button type='button' class='sms-btn' id='sms-refresh'>Refresh the DNA Bank"
		+ "</button>\n");
	// The two numbers the Meat columns are worked out from. Both are the reader's own and neither
	// is read off the character: +item is what they will be WEARING for these fights, which is
	// usually not what they have on while looking at this page, and the number of kills is a
	// plan rather than a fact. Both are remembered, in KoLmafia's own preferences, and written
	// into the page here rather than put back by the script for the reason the filters are:
	// a figure that changes a moment after the page draws is a figure the reader has to
	// double-take at.
	string wasItem = get_property(SMS_PREF_ITEM);
	string wasKills = get_property(SMS_PREF_KILLS);
	out.append("<label class='sms-set'>+item <input type='number' id='sms-item' value='"
		+ (wasItem == "" ? "0" : wasItem.to_int().to_string())
		+ "' min='-100' max='10000' step='25' inputmode='numeric'>%</label>\n");
	out.append("<label class='sms-set'>kills <input type='number' id='sms-kills' value='"
		+ (wasKills == "" ? "1" : wasKills.to_int().to_string())
		+ "' min='0' max='9999' step='1' inputmode='numeric'></label>\n");
	out.append("<label class='sms-set sms-set-tick'><input type='checkbox' id='sms-cond'"
		+ (get_property(SMS_PREF_COND) == "true" ? " checked" : "")
		+ "> count conditional drops</label>\n");
	// Which of the two price sources the Meat columns use. It reads the way round it does
	// because Irrat's file is the DEFAULT: the tick turns that off rather than on, so the box
	// names what ticking it gets you. See smsPriceIrrat for why Irrat's is the default.
	//
	// Disabled and ticked when Irrat's file is not installed, because then every price IS
	// KoLmafia's and a box offering a choice nobody has would be a lie. The reason is said in
	// full beside the tally rather than only in a title nobody hovers.
	out.append("<label class='sms-set sms-set-tick' title='"
		+ "Unticked: Irrat&apos;s prices, which carry weekly sales and do not report a parked"
		+ " price as a market one. Ticked: KoLmafia&apos;s own stored mall prices.'>"
		+ "<input type='checkbox' id='sms-mafia-prices'"
		// Never restored onto a DISABLED tick: with Irrat's file missing the page ticks this
		// one and means it, and a remembered "irrat" from a machine that had the file would
		// otherwise set the page to a source it has not got.
		+ (havePrices
			? (get_property(SMS_PREF_SOURCE) == "mafia" ? " checked" : "")
			: " checked disabled")
		+ "> KoLmafia prices</label>\n");
	out.append("</div>\n");
	out.append("<div id='sms-said' class='sms-said'></div>\n");
	smsBoxEnd(out);

	smsFilters(out, all);

	// The table, in a box of its own. Its bar says what a row does, because a row that opens a
	// panel looks exactly like a row that does not until somebody tries one.
	smsBoxStart(out, "sms-monsters", "Monsters (Click For Details)",
		smsBoxOpen(SMS_PREF_MONSTERS, true), false);
	out.append("<div class='sms-wrap'>\n");
	out.append("<table class='sms-table' id='sms-table'><thead><tr>");
	out.append("<th class='sms-th-plain'></th>");
	out.append(smsTh("Monster", "name", false));
	out.append(smsTh("Where", "zone", false));
	// No Drops count column: a tally of drop KINDS is not a quantity anybody acts on -- two
	// worthless drops outrank one worth a million -- and the two Meat columns beside it answer
	// the question it was standing in for. The panel still lists every drop, and the "drops
	// something" filter still finds the rows that have any.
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
	smsBoxEnd(out);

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
