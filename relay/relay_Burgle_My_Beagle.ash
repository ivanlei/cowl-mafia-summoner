// Burgle my Beagle -- everything a Cat Burglar could steal, and what one heist is worth.
//
// The sibling page, Summon my Summoner, asks what a batch of kills is worth, so its rows are
// monsters. A heist is not farming: it ignores the drop rate entirely, takes one named item off
// a list, and does not use the monster up -- so one encounter plus the heists you have banked is
// that many copies of the same item. The decision in front of a reader is therefore WHICH ITEM,
// and a row here is one drop.
//
// The name in KoLmafia's relay menu comes from this file's name: KoLmafiaCLI strips "relay_" and
// ".ash" and turns underscores into spaces, which is why it is spelt the way it is.
//
// The page only arranges what relay/bmb_data.ash and relay/sms_data.ash return, and shares its
// stylesheet with the sibling page. Nothing here reaches the game.

import "relay/bmb_data.ash";

// --- the wiki ------------------------------------------------------------------------------------

// Searched rather than linked straight at a page, the same way the sibling page does it: a
// monster whose wiki page is named for a disambiguation still lands, and a name we have slightly
// wrong lands on a search instead of a red link.
string bmbWiki(smsMon mon) {
	string looking = mon.mon.wiki_name == "" ? mon.name : mon.mon.wiki_name;
	// A plain & here, not &amp;. This is a URL, not markup: whoever writes it into HTML escapes
	// it there, once. Baking the entity in looked right in the row -- which puts it straight
	// into an href -- and was wrong in the popup, where the script escapes what it is given and
	// the browser then read the parameter as "amp;search". The wiki got go=Go and no search
	// term at all, which looks like a working link right up until you follow one.
	return "https://wiki.kingdomofloathing.com/index.php?go=Go&search=" + looking.url_encode();
}

// --- what a row says about itself ------------------------------------------------------------------

// The facet tokens, which the filter box reads with the sibling page's rule: ANY tick within a
// group, ALL across groups (smsPure.matches). Worked out once per monster and concatenated with
// the drop's own below, since a monster here is two or three rows and slugging its places again
// for each of them is the whole catalogue's places slugged three times over.
//
// The take- ticks are NOT here. They are in data-h and they are ANDed, which is the opposite
// rule: "count fixed-rate drops" has to mean "also show these", where a facet tick means "show
// only these". Two rules, two attributes, two predicates -- see bmb.js.
string bmbMonFacets(smsMon mon) {
	buffer f;
	// The four summon routes, one group, exactly as the sibling page spells them so that a
	// reader moving between the pages ticks the same words. "unsummonable" is this page's own:
	// 206 monsters here are reachable by no route at all, which on a page about summoning was a
	// reason to leave them out and on a page about robbery is not.
	if (mon.canFax) f.append(" rt-fax");
	if (mon.wishable) f.append(" rt-wish");
	if (mon.samples == 0) f.append(" rt-mimic");
	if (mon.samples > 0) f.append(" rt-locked");
	if (!mon.canFax && !mon.wishable && mon.samples != 0) f.append(" rt-unsummonable");

	// The same routes answered the other way, in a SECOND group: within one group "wish" and
	// "cannot fax" would OR and narrow nothing, where as two groups they ask for the wishable
	// monsters no bot carries, which is the question somebody ticking both has in mind.
	if (!mon.canFax) f.append(" nt-fax");
	if (!mon.wishable) f.append(" nt-wish");
	if (mon.samples != 0) f.append(" nt-mimic");

	foreach i, g in mon.groups {
		f.append(" zg-" + smsSlug(g));
	}
	if (mon.retired) f.append(" fl-retired");
	// It lives in no zone at all, so you cannot walk into it either. Beside rt-unsummonable in
	// the same reader's head, the pair says "there is no way to meet this at all" -- which is
	// worth being able to see rather than guess at.
	if (count(mon.zones) == 0) f.append(" fl-nozone");
	return f.to_string();
}

// The drop's own facets, appended to its monster's.
string bmbDropFacets(smsDrop d) {
	buffer f;
	// A kill gives several of it, which changes how many turns you would otherwise spend and so
	// changes the Per Turn column -- but not what a heist hands over. See the Per Turn comment.
	if (d.flag == "m") f.append(" fl-multi");
	// Its own group, so it ANDs with everything rather than ORing inside Also: "in the Hidden
	// City AND worth selling" is the pair somebody filtering for Meat actually wants. Unlike
	// the sibling page's sales tick this one is a fact about one drop and does not move with
	// the toolbar, so its count can be written here rather than by the script.
	if (d.inFeed && d.sold > 0) f.append(" sv-sold");
	return f.to_string();
}

// Everything the find box looks through for one row: the item, then its monster's name, places
// and phylum.
//
// The monster's half is worked out once and handed in, because it is the same string for every
// row of that monster and there are 4,659 rows. Its ZONES are deliberately not in it -- the
// places above are the same information in fewer and better words, and 4,659 copies of a zone
// list is a quarter of a megabyte of attribute saying what the places already say.
string bmbMonSearch(smsMon mon) {
	buffer s;
	s.append(mon.name);
	s.append(" " + mon.phylum);
	foreach i, g in mon.groups {
		s.append(" " + g);
	}
	return s.to_string().to_lower_case();
}

// --- the panel's facts -----------------------------------------------------------------------------

// What each doubt means, in the words the tick beside it uses. The marker on a row carries all
// of its own, joined, so a reader can see what the row is leaning on without opening anything.
string bmbDoubtWords(string token) {
	switch (token) {
	case "hr-fixed":
		return "a fixed-rate gear drop \u2014 the wiki neither allows these nor forbids them";
	case "hr-pp":
		return "pickpocket-only \u2014 Hugs and Kisses cannot take it, and a heist is only"
			+ " known to be a superset of that";
	case "hr-quest":
		return "a quest item \u2014 \u201cmost quest items cannot be stolen\u201d, with"
			+ " exceptions";
	case "hr-cond":
		return "conditional \u2014 stealable only while its condition holds, which this page"
			+ " cannot see";
	case "hr-nopp":
		return "not pickpocketable \u2014 the wiki leaves out \u201cnearly everything\u201d"
			+ " from the Sea, not everything";
	case "hr-ultrarare":
		return "an ultra-rare monster \u2014 nothing forbids it and nothing confirms it";
	}
	return token;
}

string bmbWhyTitle(string doubts) {
	buffer t;
	t.append("This row assumes: ");
	foreach i, token in doubts.split_string(" ") {
		if (i > 0) t.append("; ");
		t.append(bmbDoubtWords(token));
	}
	t.append(".");
	return t.to_string();
}

// One monster, for the panel. Parsed only when a row is opened, which is why 1,674 of them can
// sit in the page at once.
//
// It carries the monster's WHOLE drop list, verdicts and all, because that is what the panel is
// for: the row says what to steal, the panel says what else was on the menu and which rule each
// of those is leaning on.
string bmbMonJson(smsMon mon) {
	buffer j;
	j.append("{\"n\":\"" + smsJson(mon.name) + "\"");
	j.append(",\"img\":\"" + smsJson(mon.image) + "\"");
	j.append(",\"ph\":\"" + smsJson(mon.phylum) + "\"");
	j.append(",\"el\":\"" + smsJson(mon.element) + "\"");
	j.append(",\"atk\":" + mon.atk + ",\"def\":" + mon.def + ",\"hp\":" + mon.hp);
	j.append(",\"init\":" + mon.init);
	j.append(",\"ml\":" + mon.meatLow + ",\"mh\":" + mon.meatHigh);
	j.append(",\"fact\":\"" + smsJson(smsPlain(mon.fact)) + "\"");
	j.append(",\"fk\":\"" + smsJson(mon.factKind) + "\"");
	// boss and ik are read by smsPure.manuelHead, which both pages' panels are drawn by, so
	// they are written here even though no boss reaches this page -- the shared head decides
	// what it says about a monster, and a field it looks for and does not find is a line
	// missing from one page and present on the other.
	j.append(",\"boss\":" + (mon.boss ? "1" : "0"));
	j.append(",\"ik\":" + (mon.instakill ? "1" : "0"));
	j.append(",\"fax\":" + (mon.canFax ? "1" : "0"));
	j.append(",\"wish\":" + (mon.wishable ? "1" : "0"));
	j.append(",\"samples\":" + mon.samples);
	j.append(",\"ur\":" + (mon.ultraRare ? "1" : "0"));
	j.append(",\"ret\":" + (mon.retired ? "1" : "0"));
	j.append(",\"wiki\":\"" + smsJson(bmbWiki(mon)) + "\"");

	j.append(",\"st\":[");
	foreach i, t in mon.subTypes {
		if (i > 0) j.append(",");
		j.append("\"" + smsJson(t) + "\"");
	}
	j.append("],\"z\":[");
	foreach i, z in mon.zones {
		if (i > 0) j.append(",");
		j.append("\"" + smsJson(z) + "\"");
	}
	// The places the zones belong to, which the shared Where It Lives prints under them.
	j.append("],\"g\":[");
	foreach i, g in mon.groups {
		if (i > 0) j.append(",");
		j.append("\"" + smsJson(g) + "\"");
	}
	j.append("],\"d\":[");
	int wrote = 0;
	foreach i, d in mon.drops {
		if (wrote > 0) j.append(",");
		wrote = wrote + 1;
		j.append("{\"n\":\"" + smsJson(smsPlain(d.thing.to_string())) + "\"");
		j.append(",\"img\":\"" + smsJson(d.thing.image) + "\"");
		// The descid, not the item id: KoL's own description popup is keyed by it, and an
		// item's NAME is not its identity either -- the prismatic beret alone wears 34 of
		// them, one of which is a different real hat. This is the only handle that always
		// opens the right description.
		j.append(",\"di\":\"" + smsJson(d.thing.descid) + "\"");
		// Two decimals, as the sibling writes it and for the same reason: no drop in
		// KoLmafia's data has a third, and printing 0.3 beside a figure worked out from 0.33
		// is the page disagreeing with itself about its own richest rows.
		j.append(",\"r\":" + to_string(d.rate, "%.2f"));
		j.append(",\"fg\":\"" + smsJson(d.flag) + "\"");
		j.append(",\"w\":\"" + smsJson(smsDropWords(d.flag)) + "\"");
		j.append(",\"p\":" + d.price + ",\"pf\":\"" + smsJson(d.priceFrom) + "\"");
		if (d.priceMafia != d.price) j.append(",\"pm\":" + d.priceMafia);
		if (d.priceMafiaFrom != d.priceFrom) {
			j.append(",\"pmf\":\"" + smsJson(d.priceMafiaFrom) + "\"");
		}
		// Only when Irrat's file has a row for the item: a drop it has never listed has no
		// sales figure at all, and writing 0 would say "nobody bought one" where the truth is
		// "nobody counted".
		if (d.inFeed) j.append(",\"sv\":" + d.sold + ",\"sl\":" + d.lastSold);
		if (d.flag == "m") {
			j.append(",\"ea\":" + to_string(d.each, "%.1f"));
			j.append(",\"es\":\"" + smsJson(d.eachSpec) + "\"");
		}
		// The two things the panel needs that the sibling's JSON has no use for: whether a cat
		// could ever take this, and which doubts it rests on if so. A drop that can never be
		// taken is still LISTED -- the panel's job is the whole menu, including the greyed-out
		// half of it, because "why is the Chest of the Bonerdagon not on this page" is a
		// question the page should answer rather than leave to silence.
		j.append(",\"take\":" + (bmbCanEverTake(mon, d) ? "1" : "0"));
		string doubts = bmbDoubts(mon, d);
		j.append(",\"h\":\"" + smsJson(doubts) + "\"");
		// The doubts in words, written here rather than rebuilt in the browser: the panel marks
		// such a drop with the same ? the row does, and the two have to say the same thing. The
		// alternative was bmbDoubtWords spelt a second time in JavaScript, which is a pair of
		// wordings that agree on the day they are written and not for long after.
		if (doubts != "") j.append(",\"hw\":\"" + smsJson(bmbWhyTitle(doubts)) + "\"");
		j.append(",\"q\":" + (d.thing.quest ? "1" : "0") + "}");
	}
	j.append("]}");
	return j.to_string();
}

// --- the table -----------------------------------------------------------------------------------

// Where it lives, in the width of a column. The whole list is in the panel, and the places are
// in the find box either way.
string bmbZoneCell(smsMon mon) {
	if (count(mon.zones) == 0) return "<span class='sms-none'>nowhere</span>";
	string first = mon.zones[0];
	if (count(mon.zones) == 1) return smsAttr(first);
	return smsAttr(first) + " <span class='sms-more'>+" + (count(mon.zones) - 1) + "</span>";
}

// A row is a drop. Its monster's facts are not in it -- they are in the catalogue block at the
// end of the page, and the row says which entry is its own.
void bmbRowOut(buffer out, bmbRow row, smsMon mon, string monFacets, string monSearch) {
	out.append("<tr class='sms-row' data-m='" + row.monAt + "'");
	// Both halves are written with a leading space, so the join needs nothing between them and
	// the first space comes off here. smsPure.matches pads both ends itself.
	string facets = monFacets + bmbDropFacets(row.drop);
	out.append(" data-f=\"" + facets.substring(1, facets.length()) + "\"");
	if (row.doubts != "") out.append(" data-h=\"" + smsAttr(row.doubts) + "\"");
	string thing = smsPlain(row.drop.thing.to_string());
	out.append(" data-s=\"" + smsAttr(thing.to_lower_case() + " " + monSearch) + "\"");
	// One drop, packed exactly as the sibling page packs a row's whole list, so smsPure.unpack
	// reads it and the two pages cannot come to different views of the same drop's price.
	smsDrop [int] one;
	one[0] = row.drop;
	out.append(" data-d='" + smsDropPack(one) + "'");
	out.append(" tabindex='0'>");

	out.append("<td class='sms-pic'><img src='/images/itemimages/"
		+ smsAttr(row.drop.thing.image) + "' alt='' loading='lazy' class='sms-img'></td>");
	out.append("<td class='sms-name'>" + smsAttr(thing));
	if (row.doubts != "") {
		out.append(" <span class='bmb-why' title='" + smsAttr(bmbWhyTitle(row.doubts))
			+ "'>?</span>");
	}
	out.append("</td>");
	// The name in plain text. A whole column of blue on 4,675 rows reads as a column of
	// things to click, and the one worth clicking is the row itself -- which opens the panel,
	// where the name IS the wiki link. One link per monster, at the point where a reader has
	// already said they want to know more about this one.
	out.append("<td class='sms-name'>" + smsAttr(mon.name) + "</td>");
	out.append("<td class='sms-zone'>" + bmbZoneCell(mon) + "</td>");
	// The four numbers are written empty and filled by the script before the first paint: every
	// one of them depends on the reader's +item, heists or price source, and the server has no
	// idea what those will be.
	out.append("<td class='sms-num bmb-rate'></td>");
	out.append("<td class='sms-num bmb-each'></td>");
	out.append("<td class='sms-num bmb-worth'></td>");
	out.append("<td class='sms-num bmb-score'></td>");
	out.append("</tr>\n");
}

string bmbTh(string label, string key, boolean numeric, string why) {
	return "<th class='sms-th" + (numeric ? " sms-num" : "") + "' data-sort='" + key
		+ "' tabindex='0' role='button'"
		+ (why == "" ? "" : " title='" + smsAttr(why) + "'")
		+ ">" + label + "<span class='sms-arrow'></span></th>";
}

// --- KoL's section box -----------------------------------------------------------------------

// The same box the sibling page uses -- a blue bar with the section's name on it in white, the
// contents under it inside a thin blue border -- because that is how KoL divides a page of its
// own, and because the two pages should look like two parts of one thing. A <details> and its
// <summary>, so a bar folds its section away with no script at all.
void bmbBoxStart(buffer out, string id, string title, boolean open, boolean heading) {
	out.append("<details id='" + id + "' class='sms-box'" + (open ? " open" : "") + ">\n");
	out.append("<summary class='sms-box-bar'>"
		+ (heading ? "<h1>" + title + "</h1>" : title) + "</summary>\n");
	out.append("<div class='sms-box-body'>\n");
}

void bmbBoxEnd(buffer out) {
	out.append("</div></details>\n");
}

boolean bmbBoxOpen(string pref, boolean byDefault) {
	string was = get_property(pref);
	if (was == "") return byDefault;
	return was == "true";
}

// --- what a cat can take, as six ticks ----------------------------------------------------------

// The box that decides which rows exist at all.
//
// Separate from Filters, and above it, because these are not filters: a filter narrows a true
// table, and these say what the table is claiming. Every one of them is a question the wiki does
// not answer, so the honest page is the one that shows you which answer it is assuming and lets
// you change it.
void bmbTakeTick(buffer out, string id, string field, string pref, boolean byDefault,
	string label, string why, int n) {
	out.append("<label class='sms-tick' title='" + smsAttr(why) + "'>"
		+ "<input type='checkbox' class='bmb-take' id='" + id + "' data-field='" + field + "'"
		+ (bmbTake(pref, byDefault) ? " checked" : "") + "> " + smsAttr(label)
		+ " <span class='sms-count'>" + n + "</span></label>\n");
}

void bmbTakes(buffer out, int [string] doubted) {
	bmbBoxStart(out, "bmb-takes", "What A Cat Can Take",
		bmbBoxOpen(BMB_PREF_TAKES, true), false);
	out.append("<p class='sms-note'>A heist cannot take a conditional drop, most quest items, a"
		+ " boss&rsquo;s drop, or an accordion steal &mdash; and the wiki leaves out"
		+ " &ldquo;nearly everything&rdquo; from the Sea. Bosses and accordion steals are not on"
		+ " this page at all. Everything else below is a rule we are <em>not sure of</em>: tick"
		+ " it and the page assumes a cat can take it. A row leaning on one says so with a"
		+ " <span class='bmb-why'>?</span>.</p>\n");
	out.append("<div class='sms-group'><div class='sms-ticks'>\n");
	bmbTakeTick(out, "bmb-take-fixed", "fixed", BMB_PREF_FIXED, true,
		"fixed-rate gear",
		"KoLmafia's `f` flag: the 0.1%-0.33% drops +item does not move. Nothing in the wiki's"
		+ " exclusion list covers them, and Hugs and Kisses -- which a heist is a superset of"
		+ " -- ignores the drop rate entirely. Against that: if these could be heisted, the"
		+ " wiki's collection counts for them would not top out in single figures.",
		doubted["hr-fixed"]);
	bmbTakeTick(out, "bmb-take-pp", "pp", BMB_PREF_PP, true,
		"pickpocket-only",
		"Never falls off the corpse. Hugs and Kisses cannot take one, and all the wiki says is"
		+ " that a heist can take anything Hugs and Kisses can -- which rules these neither in"
		+ " nor out.",
		doubted["hr-pp"]);
	bmbTakeTick(out, "bmb-take-quest", "quest", BMB_PREF_QUEST, true,
		"quest items",
		"\"Most quest items cannot be stolen (notable exception: filthworm scent glands).\""
		+ " KoLmafia's own quest flag is the closest a script gets to that rule, and it is a"
		+ " near fit rather than the rule itself.",
		doubted["hr-quest"]);
	bmbTakeTick(out, "bmb-take-cond", "cond", BMB_PREF_COND, false,
		"conditional drops",
		"\"Conditional drops cannot be stolen\" -- except that some modern ones can be, while"
		+ " their condition is met. This page cannot see whether yours is, and the usual case"
		+ " is that the quest is shut and the drop is not there at all.",
		doubted["hr-cond"]);
	bmbTakeTick(out, "bmb-take-nopp", "nopp", BMB_PREF_NOPP, false,
		"not pickpocketable",
		"KoLmafia's `n` flag, which is how the Sea's drops are written. The wiki's reason for"
		+ " leaving the Sea out is that nearly everything there is impervious to"
		+ " pickpocketing -- nearly.",
		doubted["hr-nopp"]);
	bmbTakeTick(out, "bmb-take-ultrarare", "ultrarare", BMB_PREF_UR, false,
		"ultra-rare monsters",
		"Nothing in the wiki excludes them and KoLmafia's data flags their drops as ordinary,"
		+ " so by both sources a heist should work. But no route can summon one, their items"
		+ " sell for hundreds of millions, and nobody's collection looks like they can be"
		+ " minted. Off by default.",
		doubted["hr-ultrarare"]);
	out.append("</div></div>\n");
	bmbBoxEnd(out);
}

// --- the filters ---------------------------------------------------------------------------------

// One group of ticks from a count per label, token derived from the label's slug -- exactly as
// the row derives its own, which is what keeps the two halves spelling a place the same way.
void bmbFilterGroup(buffer out, string heading, string prefix, int [string] counts,
	boolean [string] picked) {
	if (count(counts) == 0) return;
	out.append("<div class='sms-group'><div class='sms-group-head'>" + heading + "</div>\n");
	out.append("<div class='sms-ticks'>\n");
	foreach label, n in counts {
		string token = prefix + "-" + smsSlug(label);
		out.append("<label class='sms-tick'><input type='checkbox' class='sms-f' value='"
			+ token + "'" + smsTicked(picked, token) + "> " + smsAttr(label)
			+ " <span class='sms-count'>" + n + "</span></label>\n");
	}
	out.append("</div></div>\n");
}

// The same, for a group whose token is NOT the slug of its label. The flags are prose beside a
// tick -- "lives nowhere" -- while the row carries fl-nozone, so deriving one from the other
// would give fl-lives-nowhere and a tick that matched nothing at all. The sibling page learnt
// that the hard way; see smsFilterGroupTokens.
void bmbFilterGroupTokens(buffer out, string heading, string prefix, int [string] counts,
	string [string] labels, boolean [string] picked) {
	if (count(counts) == 0) return;
	out.append("<div class='sms-group'><div class='sms-group-head'>" + heading + "</div>\n");
	out.append("<div class='sms-ticks'>\n");
	foreach token, n in counts {
		string label = labels contains token ? labels[token] : token;
		out.append("<label class='sms-tick'><input type='checkbox' class='sms-f' value='"
			+ prefix + "-" + token + "'" + smsTicked(picked, prefix + "-" + token) + "> "
			+ smsAttr(label) + " <span class='sms-count'>" + n + "</span></label>\n");
	}
	out.append("</div></div>\n");
}

void bmbPlaceCluster(buffer out, string prefix, string heading, int [string] counts,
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

// The places: ONE group, sub-headed by the root of each place's chain. One group because a
// monster lives in one or two of them and two groups would AND a tick from each; sub-headed
// because a hundred-odd names in one alphabetical strip is a thing to scroll rather than read.
// Counts here are ROWS, not monsters, which is the right unit on a page whose row is a drop.
void bmbFilterPlaces(buffer out, string heading, string prefix, int [string] counts,
	string [string] rootOf, boolean [string] picked) {
	if (count(counts) == 0) return;
	if (count(rootOf) == 0) {
		bmbFilterGroup(out, heading, prefix, counts, picked);
		return;
	}

	int [string, string] byRoot;
	int [string] sized;
	foreach label, n in counts {
		string top = (rootOf contains label) ? rootOf[label] : label;
		byRoot[top, label] = n;
		sized[top] = sized[top] + 1;
	}
	// A root naming one single place is a heading above one tick, half of them repeating it
	// word for word. They gather at the end instead.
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
		bmbPlaceCluster(out, prefix, top, clustered[top], picked);
	}
	if (clustered contains loner) bmbPlaceCluster(out, prefix, loner, clustered[loner], picked);
	out.append("</div>\n");
	out.append("</div></div>\n");
}

void bmbFilters(buffer out, bmbTable t) {
	boolean [string] picked = smsPickedTicks(get_property(BMB_PREF_TICKS));
	int [string] areas;
	int [string] flags;
	string [string] flagText;
	int withFax = 0;
	int withWish = 0;
	int withMimic = 0;
	int locked = 0;
	int unsummonable = 0;
	int noFax = 0;
	int noWish = 0;
	int noMimic = 0;
	int sold = 0;

	// Counted over ROWS rather than monsters, because a row is what a tick hides: a place
	// holding one monster with four stealable drops narrows the table to four lines, and a
	// count of 1 beside it would be the page counting something the reader cannot see.
	foreach i, row in t.rows {
		smsMon mon = t.mons[row.monAt];
		foreach j, g in mon.groups {
			areas[g] = areas[g] + 1;
		}
		if (mon.retired) flags["retired"] = flags["retired"] + 1;
		if (count(mon.zones) == 0) flags["nozone"] = flags["nozone"] + 1;
		if (row.drop.flag == "m") flags["multi"] = flags["multi"] + 1;
		if (mon.canFax) withFax = withFax + 1;
		if (mon.wishable) withWish = withWish + 1;
		if (mon.samples == 0) withMimic = withMimic + 1;
		if (mon.samples > 0) locked = locked + 1;
		if (!mon.canFax && !mon.wishable && mon.samples != 0) {
			unsummonable = unsummonable + 1;
		}
		if (!mon.canFax) noFax = noFax + 1;
		if (!mon.wishable) noWish = noWish + 1;
		if (mon.samples != 0) noMimic = noMimic + 1;
		if (row.drop.inFeed && row.drop.sold > 0) sold = sold + 1;
	}

	flagText["retired"] = "retired content";
	flagText["nozone"] = "lives nowhere";
	flagText["multi"] = "a kill gives several";

	bmbBoxStart(out, "bmb-filters", "Filters", bmbBoxOpen(BMB_PREF_FILTERS, false), false);

	boolean haveBank = smsBankRead();

	out.append("<div class='sms-group'><div class='sms-group-head'>Can Summon With</div>\n");
	out.append("<div class='sms-ticks'>\n");
	out.append("<label class='sms-tick'><input type='checkbox' class='sms-f' value='rt-fax'"
		+ smsTicked(picked, "rt-fax") + "> fax <span class='sms-count'>" + withFax
		+ "</span></label>\n");
	out.append("<label class='sms-tick'><input type='checkbox' class='sms-f' value='rt-wish'"
		+ smsTicked(picked, "rt-wish") + "> wish <span class='sms-count'>" + withWish
		+ "</span></label>\n");
	// Before the bank has been read every one of its counts is zero, and a tick offering nought
	// rows reads as "the bank holds nothing" rather than as "this page has not looked". The
	// Refresh that reads it is on the sibling page; both pages share the cache it writes.
	if (haveBank) {
		out.append("<label class='sms-tick'><input type='checkbox' class='sms-f' value='rt-mimic'"
			+ smsTicked(picked, "rt-mimic") + "> mimic <span class='sms-count'>" + withMimic
			+ "</span></label>\n");
		if (locked > 0) {
			out.append("<label class='sms-tick'><input type='checkbox' class='sms-f'"
				+ " value='rt-locked'" + smsTicked(picked, "rt-locked")
				+ "> locked <span class='sms-count'>" + locked + "</span></label>\n");
		}
	}
	// This page's own, and the reason it exists: these are the monsters no route reaches, so
	// walking into them where they live is the only way to put one on the heist list at all.
	out.append("<label class='sms-tick' title='No fax, no wish, no DNA extract &mdash; you have"
		+ " to meet it where it lives.'><input type='checkbox' class='sms-f'"
		+ " value='rt-unsummonable'" + smsTicked(picked, "rt-unsummonable")
		+ "> unsummonable <span class='sms-count'>" + unsummonable + "</span></label>\n");
	if (!haveBank) {
		out.append("<span class='sms-none'>Refresh the DNA Bank on Summon my Summoner to"
			+ " filter on it too.</span>\n");
	}
	out.append("</div></div>\n");

	out.append("<div class='sms-group'><div class='sms-group-head'>Cannot Summon With</div>\n");
	out.append("<div class='sms-ticks'>\n");
	out.append("<label class='sms-tick'><input type='checkbox' class='sms-f' value='nt-fax'"
		+ smsTicked(picked, "nt-fax") + "> fax <span class='sms-count'>" + noFax
		+ "</span></label>\n");
	out.append("<label class='sms-tick'><input type='checkbox' class='sms-f' value='nt-wish'"
		+ smsTicked(picked, "nt-wish") + "> wish <span class='sms-count'>" + noWish
		+ "</span></label>\n");
	if (haveBank) {
		out.append("<label class='sms-tick'><input type='checkbox' class='sms-f' value='nt-mimic'"
			+ smsTicked(picked, "nt-mimic") + "> mimic <span class='sms-count'>" + noMimic
			+ "</span></label>\n");
	}
	out.append("</div></div>\n");

	bmbFilterGroupTokens(out, "Also", "fl", flags, flagText, picked);

	// A group of its own for one tick, on purpose: its own prefix is what makes it AND with
	// everything else rather than OR inside Also. See the sibling page's Sales group.
	out.append("<div class='sms-group'><div class='sms-group-head'>Sales</div>\n");
	out.append("<div class='sms-ticks'>\n");
	out.append("<label class='sms-tick' title='At least one sold in the last week, by"
		+ " Irrat&apos;s count. A price with no sales behind it is a price nobody has paid"
		+ " &mdash; which matters more here than anywhere, since a heist hands you exactly one"
		+ " of the thing.'><input type='checkbox' class='sms-f' value='sv-sold'"
		+ smsTicked(picked, "sv-sold") + "> sold last week <span class='sms-count'>" + sold
		+ "</span></label>\n");
	out.append("</div></div>\n");

	bmbFilterPlaces(out, "Where It Lives", "zg", areas, smsPlaceRoots(smsZones()), picked);

	out.append("<div class='sms-panel-foot'><button type='button' class='sms-btn'"
		+ " id='bmb-clear'>Clear all</button></div>\n");
	bmbBoxEnd(out);
}

// --- the page ------------------------------------------------------------------------------------

void main() {
	// true: every monster with an id, not only the ones some route reaches. A heist works on
	// whatever you last fought, so the 206 monsters you can only walk into belong here -- and
	// so, behind a tick that starts off, do the 14 ultra-rares. See smsCatalogue.
	bmbTable t = bmbBuild(smsCatalogue(true));

	// How many rows lean on each doubt, for the counts beside the six ticks.
	int [string] doubted;
	doubted["hr-fixed"] = 0;
	doubted["hr-pp"] = 0;
	doubted["hr-quest"] = 0;
	doubted["hr-cond"] = 0;
	doubted["hr-nopp"] = 0;
	doubted["hr-ultrarare"] = 0;
	int plain = 0;
	foreach i, row in t.rows {
		if (row.doubts == "") {
			plain = plain + 1;
			continue;
		}
		foreach j, token in row.doubts.split_string(" ") {
			doubted[token] = doubted[token] + 1;
		}
	}

	buffer out;
	out.append("<!DOCTYPE html>\n<html><head>\n");
	out.append("<title>Burgle my Beagle</title>\n");
	// Item names carry entities and the page's own text has em dashes in it; KoLmafia's relay
	// server puts no charset on what it serves, so say it here or the browser guesses wrong.
	out.append("<meta charset='utf-8'>\n");
	out.append("<meta name='viewport' content='width=device-width, initial-scale=1'>\n");
	// The sibling page's stylesheet, not one of our own. The two pages are two parts of one
	// project and should look it, and a second file would be the same tokens and the same table
	// geometry maintained twice. Its `sms-` prefix therefore names the project rather than the
	// page -- which is why the root div below is #bmb and sms.css names both.
	out.append(smsStyleLink("sms.css") + "\n");
	out.append("<script type='text/javascript'>var bmbPwd = \"" + my_hash() + "\";</script>\n");
	out.append("</head>\n<body>\n<div id='bmb'>\n");

	boolean havePrices = smsItemPricesRead();

	bmbBoxStart(out, "bmb-header", "Burgle My Beagle", bmbBoxOpen(BMB_PREF_HEAD, true), true);

	out.append("<p class='sms-note' id='bmb-tally'>" + count(t.rows) + " things a Cat Burglar"
		+ " might steal, from " + count(t.mons) + " monsters &mdash; " + plain
		+ " of them by a rule the wiki states outright."
		+ " <span class='sms-found' hidden></span></p>\n");
	// A heist does not use the monster up, which is the fact the whole page turns on and the one
	// a reader is least likely to know.
	out.append("<p class='sms-note'>A heist takes one named item and ignores its drop rate, and"
		+ " spending one does not remove the monster from your target list &mdash; so a monster"
		+ " you meet once can be robbed as many times as you have heists banked. Only your last"
		+ " three monsters are on that list, and a fight you do not resolve properly never"
		+ " reaches it.</p>\n");
	if (!havePrices) {
		out.append("<p class='sms-note'>Prices here are KoLmafia&rsquo;s own stored ones."
			+ " Irrat&rsquo;s item prices are not installed, so there is nothing to compare"
			+ " them with and no weekly sales to show.</p>\n");
	}

	out.append("<div class='sms-controls'>\n");
	out.append("<label class='sms-find'>Find <input type='search' id='bmb-find'"
		+ " placeholder='item, monster or place' autocomplete='off'"
		+ " spellcheck='false'></label>\n");
	// +item is the reader's own and is not read off the character: it is what they would be
	// WEARING if they farmed this the hard way, which is the comparison Per Turn makes.
	string wasItem = get_property(BMB_PREF_ITEM);
	out.append("<label class='sms-set' title='What you would be wearing if you farmed this the"
		+ " hard way. A heist ignores the drop rate, so this changes what a heist SAVES you and"
		+ " never what it gives you.'>+item <input type='number' id='bmb-item' value='"
		+ (wasItem == "" ? "0" : wasItem.to_int().to_string())
		+ "' min='-100' max='10000' step='25' inputmode='numeric'>%</label>\n");
	// Prefilled from KoLmafia's counters the first time, then from the reader's own preference.
	// See bmbHeistsInHand: that figure is arithmetic on mafia's bookkeeping rather than an
	// answer from the game, which is why it is an input you can type over and why the line
	// below says where it came from.
	int inHand = bmbHeistsInHand();
	string wasHeists = get_property(BMB_PREF_HEISTS);
	out.append("<label class='sms-set'>heists <input type='number' id='bmb-heists' value='"
		+ (wasHeists == "" ? (inHand > 0 ? inHand : 1).to_string()
			: wasHeists.to_int().to_string())
		+ "' min='0' max='9999' step='1' inputmode='numeric'></label>\n");
	out.append("<label class='sms-set sms-set-tick' title='"
		+ "Unticked: Irrat&apos;s prices, which carry weekly sales and do not report a parked"
		+ " price as a market one. Ticked: KoLmafia&apos;s own stored mall prices.'>"
		+ "<input type='checkbox' id='bmb-mafia-prices'"
		+ (havePrices
			? (get_property(BMB_PREF_SOURCE) == "mafia" ? " checked" : "")
			: " checked disabled")
		+ "> KoLmafia prices</label>\n");
	out.append("</div>\n");
	out.append("<p class='sms-note'>KoLmafia&rsquo;s own counters say you have <strong>"
		+ inHand + "</strong> heist" + (inHand == 1 ? "" : "s")
		+ " banked. That is its bookkeeping rather than the game&rsquo;s answer &mdash; this"
		+ " page asks KoL nothing &mdash; so type over it if it is wrong.</p>\n");
	bmbBoxEnd(out);

	bmbTakes(out, doubted);
	bmbFilters(out, t);

	bmbBoxStart(out, "bmb-drops", "Things To Steal (Click For Details)",
		bmbBoxOpen(BMB_PREF_DROPS, true), false);
	out.append("<div class='sms-wrap'>\n");
	out.append("<table class='sms-table' id='bmb-table'><thead><tr>");
	out.append("<th class='sms-th-plain'></th>");
	out.append(bmbTh("Item", "item", false, ""));
	out.append(bmbTh("Monster", "name", false, ""));
	out.append(bmbTh("Where", "zone", false, ""));
	out.append(bmbTh("Rate", "rate", true,
		"How often it falls on its own, at your +item. A heist ignores this entirely; it is"
		+ " here because it is what the heist is saving you. Sort it the other way for the"
		+ " rarest things first."));
	out.append(bmbTh("Meat each", "each", true, ""));
	out.append(bmbTh("Worth", "worth", true,
		"One of the item for every heist you spend, at the price beside it."));
	// NOT a quantity of Meat, and the title says so. See bmbPure.worthStealing for why a page
	// about a scarce resource needs one number that is high for "expensive" and high for "hard
	// to get otherwise", rather than two columns that each answer half the question.
	out.append(bmbTh("Worth stealing", "score", true,
		"Its price multiplied by the number of fights a heist saves you. High means expensive"
		+ " AND hard to get any other way, which is what a heist is for. A ranking, not an"
		+ " amount of Meat \u2014 the default sort."));
	out.append("</tr></thead>\n<tbody id='bmb-body'>\n");
	foreach i, row in t.rows {
		smsMon mon = t.mons[row.monAt];
		// Worked out per monster rather than per row. Slugging a monster's places again for
		// each of its drops is the whole catalogue's places slugged three times over, and
		// smsSlug builds a matcher per call.
		bmbRowOut(out, row, mon, bmbMonFacets(mon), bmbMonSearch(mon));
	}
	out.append("</tbody></table>\n</div>\n");
	out.append("<p class='sms-note sms-empty' id='bmb-empty' hidden>Nothing matches that.</p>\n");
	bmbBoxEnd(out);

	// The monsters, once each, in the order the rows refer to them. type='application/json'
	// rather than a variable, so the browser never runs it as code and a name carrying
	// something that looks like code is just text.
	out.append("<script id='bmb-mons' type='application/json'>[");
	foreach i, mon in t.mons {
		if (i > 0) out.append(",");
		out.append(bmbMonJson(mon));
	}
	out.append("]</script>\n");

	out.append("<div id='bmb-modal' class='sms-modal' hidden>\n");
	out.append("<div class='sms-modal-back' id='bmb-modal-back'></div>\n");
	out.append("<div class='sms-modal-box' role='dialog' aria-modal='true'"
		+ " aria-labelledby='sms-modal-name'>\n");
	out.append("<button type='button' class='sms-close' id='bmb-close'"
		+ " aria-label='Close'>&times;</button>\n");
	out.append("<div id='bmb-modal-body'></div>\n");
	out.append("</div>\n</div>\n");

	out.append("</div>\n");
	// sms.js first: it carries smsPure, which this page's arithmetic is built on, and its own
	// page script stands down when it cannot find the sibling page's table.
	out.append(smsScriptTag("sms.js") + "\n");
	out.append(smsScriptTag("bmb.js") + "\n");
	out.append("</body></html>\n");
	write(out.to_string());
}
