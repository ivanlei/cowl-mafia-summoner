// bsk_relay.ash -- what Beret Busking would give you, for every power you can
// reach.
//
// Busking is five casts a day and the buffs are not random. From KoLmafia's
// BeretManager, confirmed against the wiki's Beret Busking notes:
//
//   P     = hat * (1+tao) + pants * (1+tao+hammertime) + shirt
//   meat  = ceil(Pcap/5) + 1
//   count = ceil(Pcap/100) effects, 10 turns each (Fishy: 1)
//   seed  = Pcap + casts already made today
//
// where tao is 1 with Tao of the Terrapin, hammertime is 3 while Hammertime is
// up, and Pcap softens P above 1100 to 1100 + (P-1100)^0.8.
//
// So the menu is decided by what you put on, and the whole job of this file is
// to work out which values of P you can reach and ask KoLmafia what each one
// would give. It asks: beret_busking_effects(power, cast) runs the same seeded
// draw the game does, so NONE OF THE RNG IS REIMPLEMENTED HERE and neither is
// the softcap -- that function caps internally, and the numbers it hands back
// are where the meat and the effect count come from.
//
// THE HAT SLOT IS USUALLY FREE, and this is worth a lot. Beret Busking is a
// Conditional Skill (Equipped) of the prismatic beret, which is a 10-power hat,
// so the obvious reading is that the hat slot is spent on the beret. It is not:
// EquipmentManager.manageConditionalSkills says a hat's granted skill survives
// being worn by a Mad Hatrack -- "hat - Mad Hatrack - willowy bonnet - YES" --
// and Beret Busking is tagged nc,self, the noncombat category that passes
// applyNoncombatSkills' filter. Put the beret on the Hatrack and your own hat
// slot is free for the strongest hat you can wear, and KoLCharacter
// .getTotalPower() counts Slot.HAT, so that hat's power is in P.
//
// Measured on the account this was written against: beret worn, 25 reachable
// powers topping out at 510 and 6 effects; beret on the Hatrack, 70 powers
// topping out at 850 and 9 effects.
//
// What a script cannot do is check from here that the beret really is on the
// Hatrack, so the page says so where it matters.
//
// Where the gear comes from is bsk_gear.ash's problem, on the maximizer's terms,
// with this page's own copy of its three controls.

import "relay/bsk_gear.ash";
import "relay/sms_mods.ash";

// --- Settings ---------------------------------------------------------------

string BSK_PREF_PREFIX = "bsk";
string BSK_PREF_HATRACK = "bskHatrack";
string BSK_PREF_HAMMERTIME = "bskHammertime";

// --- Folds ------------------------------------------------------------------
//
// KEYED, NOT TITLED. Every title on this page moves: "Busked at 388 Power" says a
// different number after the next cast, and the result list is called three
// different things depending on what you asked it. A fold keyed by its title
// would come back open the moment the title changed.
//
// HERE RATHER THAN ON THE PAGE, for the one reason mt_data.ash holds its
// siblings' names: the page has a main() of its own, so the save endpoint cannot
// import it. A name spelled in two files is a fold that silently stops being
// remembered the day one of the two is edited -- so neither file spells it.
string BSK_PREF_HEAD = "relayBskHead";
string BSK_PREF_OUTFIT = "relayBskOutfit";
string BSK_PREF_RESULTS = "relayBskResults";

// Unset is not shut. A reader who has never touched a fold should see the page
// the way it was designed, which is why the default is the caller's to give
// rather than false.
boolean bskBoxOpen(string pref, boolean byDefault) {
	return smsBoxOpen(pref, byDefault);
}

record bskSettings {
	bskLimits gear;
	boolean hatrack;      // put the beret on the Mad Hatrack, freeing the hat slot
	boolean hatrackHave;  // ... and whether that is even an option
	boolean hammertime;   // assume Hammertime, for seeing the band it opens
	boolean hammerNow;    // ... or it is actually up, which needs no assuming
	boolean haveBeret;    // no beret, no busking
	int tao;              // 1 with Tao of the Terrapin, which doubles hat and pants
	int used;             // casts already made today, which is half the seed
};

// A boolean preference that defaults to TRUE rather than false. to_boolean("")
// is false, so an unset one has to be told apart from a set-to-false one.
boolean bskFlag(string name, boolean fallback) {
	string stored = get_property(name);
	return stored == "" ? fallback : stored.to_boolean();
}

bskSettings bskSettingsNow() {
	bskSettings s;

	s.gear = bskLimitsNow(BSK_PREF_PREFIX);

	s.hatrackHave = have_familiar($familiar[Mad Hatrack]);
	// On by default when you have one: it is worth three more effects a cast,
	// and the cost of being wrong about it is a page of numbers you cannot use,
	// which the note above the table warns about either way.
	s.hatrack = s.hatrackHave && bskFlag(BSK_PREF_HATRACK, true);

	s.hammerNow = have_effect($effect[Hammertime]) > 0;
	s.hammertime = bskFlag(BSK_PREF_HAMMERTIME, false);

	s.haveBeret = available_amount($item[prismatic beret]) > 0
		|| available_amount($item[packaged prismatic beret]) > 0;

	s.tao = have_skill($skill[Tao of the Terrapin]) ? 1 : 0;
	s.used = get_property("_beretBuskingUses").to_int();

	return s;
}

// KoL's getTotalPower(), with hammertime passed in rather than decided here.
// 3 while Hammertime is up, 0 otherwise -- KoLCharacter.getTotalPower reads it
// from activeEffects, and nothing else can make it 3.
int bskPowerWith(int hat, int pants, int shirt, int tao, int hammer) {
	return hat * (1 + tao) + pants * (1 + tao + hammer) + shirt;
}

// FOR SHOWING, so it honours the "assume Hammertime" tickbox: the whole point of
// that box is to see the band a busk would open if Hammertime were up.
int bskPower(int hat, int pants, int shirt, bskSettings s) {
	return bskPowerWith(hat, pants, shirt, s.tao,
		(s.hammerNow || s.hammertime) ? 3 : 0);
}

// FOR DOING, so it honours only what is actually true.
//
// s.hammertime is a tickbox and s.hammerNow is have_effect(Hammertime) > 0, and
// a cast is resolved by KoL against the latter ALONE -- so anything deciding
// whether to spend one of the day's five busks has to ask this one and not the
// other. The two being the same function is a bug that ships silently: the page
// looks right and the cast lands at a different power than the row promised.
int bskPowerNow(int hat, int pants, int shirt, bskSettings s) {
	return bskPowerWith(hat, pants, shirt, s.tao, s.hammerNow ? 3 : 0);
}

// --- The pieces you could wear ----------------------------------------------

// One way to reach one power in one slot: the piece, and what reaching for it
// would cost. Flattened out of bskGearEntry rather than holding one, because a
// record inside a record is a thing ASH is happier without.
record bskPiece {
	int power;
	item it;
	string where;
	int price;
	string currency;
	string seller;
	string reach;     // "" when you could act on it now, or why you couldn't
	string costs;
	int turns;
};

// How far you would have to go for a piece, nearest first.
//
// THE SAME ORDER bskAvailable() WALKS THE PLACES IN, so "first found is
// cheapest" holds here too. The two have to agree, and this is the half that
// says so as a number. "nothing" is the bare slot, which is free and always
// available.
int bskPlaceRank(string where) {
	switch (where) {
		case "nothing":      return 0;
		case "worn":         return 1;
		case "inventory":    return 2;
		case "closet":       return 3;
		case "display case": return 4;
		case "Hagnk's":      return 5;
		case "craftable":    return 6;
		case "NPC store":    return 7;
		case "coinmaster":   return 8;
		case "mall":         return 9;
	}
	return 10;
}

// Whether a place is inside the chosen scope.
//
// bsk_gear.ash deliberately does not filter by scope -- it answers what exists
// and leaves the gate to its caller -- so the gate lives here.
//
// The three steps are the maximizer's, with ONE JUDGEMENT OF THIS PAGE'S OWN:
// the display case counts as on hand. Taking something out of it is free and
// unlimited, unlike a pull, so a case hat is as good as a closet hat for
// planning a busk -- it only costs a trip.
boolean bskInScope(string where, int scope) {
	switch (where) {
		case "nothing":
		case "worn":
		case "inventory":
		case "closet":
		case "display case":
			return true;
		case "craftable":
			return scope >= 1;
		case "Hagnk's":
		case "NPC store":
		case "coinmaster":
		case "mall":
			return scope >= 2;
	}
	return false;
}

// What a piece really costs you, for choosing between two that give the same
// power: how far you would have to go dominates, and meat only separates two
// things from the same place. A piece you cannot actually get today is worse
// than any you can.
int bskPieceCost(bskPiece p) {
	int blocked = p.reach == "" ? 0 : 1000000;
	return blocked + bskPlaceRank(p.where) * 100000 + p.price;
}

// EVERY PIECE YOU COULD PUT IN A SLOT, each one its own entry, in the order
// bskAvailable() walks the places -- so the nearest way to a thing comes before
// the far ones, which is what bskPieces() below leans on to pick between two of
// the same power.
//
// This is the scan both halves of the page want, and keeping it in one place is
// the point: the table wants it collapsed to one piece per power, and the outfit
// picker wants it whole, because the whole of what the picker is for is naming
// the hat you actually mean to wear rather than the cheapest one that happens to
// share its power.
//
// can_equip() is checked HERE rather than in bsk_gear.ash, which lists what you
// could get hold of rather than what you could wear.
bskPiece [int] bskSlotItems(slot which, bskSettings s) {
	bskPiece [int] out;
	void add(bskPiece p) { out[count(out)] = p; }

	// With the beret on your head rather than on the Hatrack, the hat slot is
	// spent on it: the only hat that can be there is the one granting the skill.
	//
	// TAKEN STRAIGHT FROM available_amount() rather than looked for in
	// bskAvailable(), which walks the places you KEEP things -- inventory, the
	// closet, the case, Hagnk's -- and so cannot see a beret a familiar is
	// wearing. Which is exactly where the Hatrack mode leaves it, so turning
	// that mode off would otherwise empty the hat list entirely and with it the
	// page.
	//
	// AND NO BARE SLOT HERE, where every other slot has one: a bare head grants
	// no skill, so there is no busk to be had from it.
	if (which == $slot[hat] && !s.hatrack) {
		item beret = $item[prismatic beret];
		if (available_amount(beret) > 0) {
			bskPiece one;
			one.power = get_power(beret);
			one.it = beret;
			// Not in inventory but owned means it is on you somewhere -- the hat
			// slot already, or a familiar's. Either way it is to hand.
			one.where = item_amount(beret) > 0 ? "inventory" : "worn";
			add(one);
		}
		return out;
	}

	// The bare slot, first. Always an option, and often the right one: a lower P
	// is how you reach a smaller menu that happens to hold the effect you want.
	bskPiece bare;
	bare.power = 0;
	bare.it = $item[none];
	bare.where = "nothing";
	add(bare);

	foreach i, e in bskAvailable(which, s.gear) {
		if (!bskInScope(e.where, s.gear.scope)) continue;
		if (!can_equip(e.it)) continue;

		bskPiece p;
		p.power = get_power(e.it);
		p.it = e.it;
		p.where = e.where;
		p.price = e.price;
		p.currency = e.currency;
		p.seller = e.seller;
		p.reach = e.reach;
		p.costs = e.costs;
		p.turns = e.turns;
		add(p);
	}

	return out;
}

// The one piece in a slot that is this item, or the bare slot when it is not one
// of them.
//
// A FORM FIELD IS AN ITEM ID AND NOTHING ELSE, so it has to be looked up rather
// than trusted: the gear scope may have narrowed since the page drew the picker,
// and an id that is no longer in the list has to fall back to something wearable
// rather than to a piece with no place to come from. The bare slot is that,
// which is also what an empty field means.
//
// Linear, because the list is a couple of hundred entries at the widest scope
// and this is asked three times a page.
bskPiece bskPieceFor(slot which, int id, bskSettings s) {
	bskPiece [int] all = bskSlotItems(which, s);
	foreach i, p in all {
		if (p.it.to_int() == id) return p;
	}
	// The hat slot with the beret on your head has no bare option, so the first
	// entry is the beret and is the only honest answer there.
	if (count(all) > 0 && which == $slot[hat] && !s.hatrack) return all[0];

	bskPiece bare;
	bare.power = 0;
	bare.it = $item[none];
	bare.where = "nothing";
	return bare;
}

// The cheapest way to reach each distinct power in a slot, keyed by that power.
//
// ONLY DISTINCT POWERS ARE KEPT, because P is all that decides a busk: two
// 150-power hats are the same busk, and listing both would multiply the table by
// nothing.
//
// WALKED IN bskSlotItems()'s OWN ORDER rather than sorted, because the rule below
// keeps the incumbent on a tie and that order is what makes the incumbent the
// nearer one.
bskPiece [int] bskPieces(slot which, bskSettings s) {
	bskPiece [int] best;

	foreach i, p in bskSlotItems(which, s) {
		if (best contains p.power && bskPieceCost(best[p.power]) <= bskPieceCost(p)) continue;
		best[p.power] = p;
	}

	return best;
}

// --- The powers you can reach -----------------------------------------------

// Every reachable P, with the cheapest outfit that reaches it.
//
// KEYED BY -P so that a plain foreach walks them strongest first: ASH iterates an
// int-keyed map in key order, and the strongest busk is the one worth seeing at
// the top.
//
// Built as hat+pants first and shirts after, rather than as one triple loop,
// because the sums collapse: the widest scope offers about 42 hat powers, 37
// pants and 35 shirts, and pairing them up front turns 54,000 combinations into
// a few thousand distinct sums before the third slot is touched.
record bskOutfit {
	int hatPower;
	int pantsPower;
	int shirtPower;
	int cost;        // the three pieces together, for choosing between outfits
};

bskOutfit [int] bskOutfits(bskPiece [int] hats, bskPiece [int] pants, bskPiece [int] shirts, bskSettings s) {
	bskOutfit [int] best;

	void offer(int power, bskOutfit o) {
		int key = -power;
		if (best contains key && best[key].cost <= o.cost) return;
		best[key] = o;
	}

	foreach hp, hat in hats {
		foreach pp, pant in pants {
			foreach sp, shirt in shirts {
				bskOutfit o;
				o.hatPower = hp;
				o.pantsPower = pp;
				o.shirtPower = sp;
				o.cost = bskPieceCost(hat) + bskPieceCost(pant) + bskPieceCost(shirt);
				offer(bskPower(hp, pp, sp, s), o);
			}
		}
	}

	return best;
}

// --- What a busk gives ------------------------------------------------------

// The effects of one busk, without the meat.
//
// beret_busking_effects() answers with THE MEAT AS ITS FIRST ENTRY, keyed
// $effect[none] and carrying the amount where a duration would go -- at P=850 it
// is "none (171)", and ceil(850/5)+1 is 171. So the meat is read off that entry
// and the entry itself is not an effect.
int [effect] bskEffects(int power, int cast) {
	int [effect] out;
	foreach e, turns in beret_busking_effects(power, cast) {
		if (e == $effect[none]) continue;
		out[e] = turns;
	}
	return out;
}

// Whether this busk would hand you Hammertime, which is the one effect that
// changes what the OUTFIT is worth rather than what your character is worth:
// every other effect is a number on your character, and this one triples pants
// power -- so every cast after the one that grants it is drawn at a different P
// from the same three pieces.
//
// HERE RATHER THAN ON THE PAGE because it is a fact about the mechanic, and
// because a page cannot be imported by a test: a relay page has a main() of its
// own.
boolean bskGrantsHammer(int [effect] effects) {
	foreach e in effects if (e == $effect[Hammertime]) return true;
	return false;
}

int bskMeat(int power, int cast) {
	foreach e, amount in beret_busking_effects(power, cast) {
		if (e == $effect[none]) return amount;
	}
	return 0;
}

// --- Which effects are worth a busk -----------------------------------------
//
// A JUDGEMENT, and the only one in this file, so it is written down rather than
// buried in a sort. These are the effects a June 2025 prismatic beret overview
// calls out as turn-saving or hard to get by other means
// (loathers.net/analysis/2025-06-beret). The pool is 1396 effects deep and most
// of it is things you can already buff yourself, so without something like this
// a nine-effect busk reads as nine equally interesting things, which it is not.
//
// EVERYTHING IS STILL LISTED. This only decides what gets a star.
boolean [string] bskNotable() {
	boolean [string] worth;
	worth["Dirty Pear"] = true;                      // doubles sleaze damage: the Zeppelin protestors
	worth["Sinuses For Miles"] = true;               // +200% meat, the pool's best
	worth["Stone-Faced"] = true;                     // stone wool, for the Hidden Temple
	worth["Salty Mouth"] = true;                     // +5 adventures for a beer
	worth["Craft Tea"] = true;                       // a free craft per 5 turns
	worth["Inigo's Incantation of Inspiration"] = true;
	worth["Riboflavin'"] = true;                     // pickpocket on demand
	worth["One Very Clear Eye"] = true;              // the pool's best item drop
	worth["Fat Leon's Phat Loot Lyric"] = true;
	worth["Hammertime"] = true;                      // +300% pants power: a bigger busk
	return worth;
}

// --- What a busk looks like -------------------------------------------------
//
// NAMES ARE DECODED THEN ESCAPED, which is this repository's way and is worth
// stating because the obvious alternative is a trap. A KoL name arrives from
// KoLmafia carrying its own entities -- the Jalapeno Saucesphere comes out with
// an &ntilde; in it -- so a page that escapes the ampersand turns it into
// "Jalape&ntilde;o" on screen, and a page that escapes nothing has an apostrophe
// ending the next attribute it is written into.
//
// smsPlain() decodes it to the real character and smsAttr() escapes all five
// that markup cannot hold, which works everywhere and needs no rule about which
// quote the attribute used. It needs the page to declare a charset, which it
// does.
string bskName(string raw) {
	return smsAttr(smsPlain(raw));
}

string bskWiki(string name) {
	return smsWikiSearch(name);
}

// A piece as a cell: its icon, its name, and under it where it is and what
// getting it would cost.
//
// The same three parts in the same order as an effect row below -- icon, name,
// then the quiet line that says the rest. The icon carries its descid so the
// page's description box can raise what KoL says about it.
string bskPieceHtml(bskPiece p) {
	if (p.where == "nothing") return "<span class='bsk-none'>(nothing)</span>";

	buffer out;
	out.append("<span class='bsk-piece'>");
	out.append("<span class='bsk-piece-icon'>"
		+ "<a href='#' class='sms-desc' data-desc='" + p.it.descid
		+ "' title='What KoL says about it'>"
		+ "<img src='/images/itemimages/"
		+ (p.it.image == "" ? "blank.gif" : p.it.image) + "' alt='' class='sms-img'>"
		+ "</a></span>");
	out.append("<span class='bsk-piece-what'>");
	out.append("<b><a class='sms-wiki' target='_blank' referrerpolicy='no-referrer' href='"
		+ smsAttr(bskWiki(p.it.to_string())) + "'>" + bskName(p.it.to_string()) + "</a></b>");
	out.append(" <span class='bsk-dim'>" + p.power + "</span>");
	out.append("<div class='bsk-where'>");
	out.append(p.where);
	if (p.price > 0) {
		out.append(" &middot; " + p.price + " " + (p.currency == "" ? "meat" : p.currency));
	}
	if (p.seller != "") out.append(" &middot; " + bskName(p.seller));
	if (p.turns > 0) out.append(" &middot; " + p.turns + " adv");
	if (p.reach != "") out.append(" <span class='bsk-blocked'>" + bskName(p.reach) + "</span>");
	out.append("</div></span></span>");
	return out.to_string();
}

// THE WHOLE LIST AS PLAIN TEXT, for the row's title.
//
// The lead below is one line and is cut by the browser wherever the column ends,
// so hovering the row is how you read the rest. One effect a line, named and
// then what it does, because a run-on of forty modifiers in a tooltip is no more
// readable than the cut line it is explaining.
//
// Newlines are what a title attribute breaks on, and &#10; is how one survives
// being written into an attribute. It is appended AFTER each part is escaped, so
// its own ampersand is not escaped along with the text.
string bskEffectTitle(int [effect] effects) {
	buffer out;
	boolean first = true;
	foreach e, turns in effects {
		if (!first) out.append("&#10;");
		out.append(bskName(e.to_string()) + " " + smsTurns(turns));
		string mods = smsEffectModText(e, 0);
		if (mods != "") out.append(" &mdash; " + bskName(mods));
		first = false;
	}
	return out.to_string();
}

// What the whole busk hands you, as one run of boxes, for the row you have not
// opened yet.
//
// The summary said "10 effects" and stopped, so choosing between two busks meant
// opening both.
//
// Not truncated here. The lead is one nowrap line with text-overflow: ellipsis,
// so the browser cuts it at whatever width the column has and the whole list is
// still in the markup for a wider window -- which a server-side cut would have
// thrown away.
string bskEffectLead(int [effect] effects) {
	// ONE RUN HOLDING EVERY EFFECT'S BOXES, not a run each. The comma between two
	// boxes belongs to the box before it, so the last box of a run carries none --
	// and a run of its own per effect put "Spooky Dmg +50Spell Dmg +20%" on the
	// row with nothing between the two effects at all. They are siblings in one
	// run instead, so the commas fall where they are read.
	//
	// The folds still happen per effect, which is why this gathers the boxes
	// rather than concatenating the modifier strings: three effects each granting
	// Muscle +20 are three facts, and a fold across them would say "All Attr +20"
	// about something nothing granted.
	buffer out;
	foreach e, turns in effects {
		if (e == $effect[none]) continue;
		out.append(smsModBoxesBare(string_modifier("Effect:" + e, "Evaluated Modifiers")));
	}
	if (out.to_string() == "") return "";
	return "<span class=\"sms-mods-run\">" + out.to_string() + "</span>";
}

// One effect as a ROW: its icon, its name, how many turns of it this busk hands
// you, and what it does underneath.
//
// Three columns of free-standing blocks read as a wall; one column of rows reads
// down, which is how you compare ten of them.
//
// THE TURN COUNT IS ALWAYS SHOWN. Written only when it was not ten, on the
// grounds that ten is the usual answer and a column of (10) is noise -- true of a
// block, less true of a row, where it lands in the same place every time and the
// eye skips it until it differs. A reader comparing busks is comparing durations
// among other things, and a number that appears only sometimes cannot be
// compared at a glance.
//
// `fresh` is whether this is a list of what a busk JUST HANDED YOU rather than a
// list of what one would. It decides one thing: whether an effect you have
// active is dimmed and labelled.
//
// ON A MENU IT IS WORTH SAYING. A busk that re-ups something you already have is
// still a busk, but it is not what you are shopping for, so the row is quietened
// and says "(active)".
//
// ON A RECEIPT IT IS A LIE BY ARITHMETIC. Every effect a busk just gave you is
// active by definition, so the whole box came out faded with "(active)" after
// every name -- which read as a section greyed out for some reason, and was
// exactly that, for a reason that stopped being true the moment the busk landed.
string bskEffectHtml(effect e, int turns, boolean [string] notable, boolean fresh) {
	boolean have = !fresh && have_effect(e) > 0;
	boolean star = notable contains e.to_string();

	// DIVS RATHER THAN A TABLE ROW, which is what lets the list flow into
	// columns: a busk hands you up to sixteen effects and they were one column
	// down the left third of the page, with the other two thirds empty, so
	// reading one meant a scroll past the ones you had already read.
	buffer out;
	out.append("<div class='bsk-effect" + (have ? " bsk-had" : "") + (star ? " bsk-star" : "") + "'>");

	out.append("<span class='bsk-effect-icon'>"
		+ "<a href='#' class='sms-desc' data-desc='" + e.descid + "' data-desc-kind='effect'"
		+ " title='What KoL says about it'>"
		+ "<img src='/images/itemimages/"
		+ (e.image == "" ? "blank.gif" : e.image) + "' alt='' class='sms-img'>"
		+ "</a></span>");

	out.append("<span class='bsk-effect-what'>");
	// NO STAR CHARACTER. A notable effect is marked by the cell it is in being
	// filled rather than by a character in front of its name; the row already
	// carries the class.
	out.append("<b><a class='sms-wiki' target='_blank' referrerpolicy='no-referrer' href='"
		+ smsAttr(bskWiki(e.to_string())) + "'>" + bskName(e.to_string()) + "</a></b>");
	out.append(" <span class='bsk-turns'>" + smsTurns(turns) + "</span>");
	if (have) out.append(" <span class='bsk-dim'>(active)</span>");
	string boxes = smsEffectBoxes(e);
	if (boxes != "") out.append("<div class='sms-mods'>" + boxes + "</div>");
	out.append("</span></div>");
	return out.to_string();
}

// A list of what a busk WOULD give you, which is every list but the two
// receipts. Under the four-argument form, because ASH resolves a call against
// what it has already read.
string bskEffectHtml(effect e, int turns, boolean [string] notable) {
	return bskEffectHtml(e, turns, notable, false);
}

// A number as it reads on a row: no trailing ".0" on the whole ones, which is
// most of them.
string bskAmount(float v) {
	int whole = v.to_int();
	return whole == v ? whole.to_string() : v.to_string();
}

// --- The furniture both pages wear ------------------------------------------

// THE MENU'S OWN FILENAME, in one place, because three things depend on it and
// two of them are not the file: the result page links back to it, and
// KoLmafia's relay menu takes the entry's name from the filename itself
// (KoLmafiaCLI strips "relay_" and ".ash" and turns underscores into spaces).
// So renaming the page means renaming the file and changing this line, and
// nothing else.
string BSK_PAGE = "relay_Beret_Busking.ash";

// One head for the menu and the result page, which were a copy of each other.
// One of them quietly missing the stylesheet is how a page comes out with no
// surface at all.
void bskHead(buffer out, string title) {
	out.append("<html>\n<head>\n");
	out.append("<title>" + title + "</title>\n");
	// Names carry entities and this page's own text has em dashes in it;
	// KoLmafia's relay server puts no charset on what it serves, so say it here
	// or the browser guesses wrong -- and bskName() leans on this, since it
	// decodes a name to the real character rather than passing the entity on.
	out.append("<meta charset='utf-8'>\n");
	out.append("<meta name='viewport' content='width=device-width, initial-scale=1'>\n");
	// The project's one stylesheet, not a file of this page's own. Its `sms-`
	// prefix names the project rather than the page, which is why this page's
	// own rules live in it under a `bsk-` prefix instead of in a second file
	// holding the same tokens and the same geometry twice.
	out.append(smsStyleLink("sms.css") + "\n");
	out.append("</head>\n<body>\n<div id='bsk'>\n");
}

// AT THE FOOT, where everything they act on already exists. Both pages take both
// files: the result page draws effect icons too, and the description box behind
// them is the same box.
//
// sms.js first -- bsk.js hands it the document to watch as it loads, and a
// deferred file would be read after this one has already looked for it.
void bskFoot(buffer out) {
	// BEFORE bsk.js, AND IN THIS ORDER. sms_combo.js turns a select into a box
	// you can type at, and wants sms_match.js's flattening before it. This page
	// holds the longest lists in the project -- 113 hats, 92 modifiers, 91 pairs
	// of pants -- which is exactly what that file exists for. The short ones say
	// data-sms-combo='off' and stay the dropdowns they should be.
	//
	// THIS IS ENHANCEMENT, which is the only kind of script this page takes; see
	// the head of relay_Beret_Busking.ash. A picker's box deliberately carries no
	// name and the select keeps its own, so with scripting off every form here
	// submits precisely what it always did.
	out.append(smsScriptTag("sms.js") + "\n");
	out.append(smsScriptTag("sms_match.js") + "\n");
	out.append(smsScriptTag("sms_combo.js") + "\n");
	out.append(smsScriptTag("bsk.js") + "\n");
	out.append("</div>\n</body>\n</html>\n");
}

// A section of either page: KoL's blue bar with the name centred on it, and the
// body folded away behind it. A <details>, so folding needs no script at all --
// which is what lets the whole of stage one of this page work with JavaScript
// turned off.
//
// THE SHAPE ITSELF IS sms_data.ash's, now that a second page draws these too.
// These keep the names this page's own code calls, so that moving the markup did
// not touch a single call site here.
void bskBoxStart(buffer out, string id, string title, boolean open, boolean heading) {
	smsBoxStart(out, id, title, open, heading);
}

void bskBoxEnd(buffer out) {
	smsBoxEnd(out);
}
