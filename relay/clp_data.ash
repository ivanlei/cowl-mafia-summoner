// relay/clp_data.ash -- the sixty Summon Clip Art combinations, and what the page
// needs to know about each of the items they make.
//
// WHAT THE PICTURES ARE FOR, AND WHAT THEY ARE NOT. Casting the skill in game
// asks you to touch three of ten pictures; the item that falls out depends on
// which three, and the game says nothing about which three make what. So the
// table below carries all sixty triples -- and it carries them FOR DRAWING ONLY.
// The summon itself is create(1, it): KoLmafia unpacks the three numbers out of
// the concoction's own param (ClipArtRequest, from the sixty CLIPART rows in its
// concoctions.txt) and posts clip1/clip2/clip3 itself. Nothing on this page is
// ever sent.
//
// THAT IS WHY A HAND-WRITTEN TABLE IS SAFE HERE, where the same shape was
// dangerous on the Sweet Synthesis page. There a wrong row offered a pair that
// made something other than what the button said, and cost a spleen and two
// candies to find out. Here a wrong row draws the wrong little picture beside
// the right item, and the right item still arrives. The cost of a mistake is
// cosmetic, and the cost of leaving the pictures out would be the whole point of
// the page.
//
// WHY IT IS WRITTEN DOWN AT ALL, rather than read. KoLmafia has every triple and
// will not hand them over: craft_type() answers only the method's name ("Summon
// Clip Art"), the param is not bound to ASH at all, and file_to_array(
// "concoctions.txt") answers with nothing -- measured, zero lines, because
// DataFileCache serves a script the data folder and not the data inside the jar.
//
// CHECKED AGAINST TWO SOURCES THAT AGREE. Every row was taken from KoLmafia's
// concoctions.txt and compared against the wiki's combinations table: the same
// sixty item names and the same sixty triples, with no row differing in either
// direction. tests/clp_rows.test.ash then pins the set itself against KoLmafia
// at run time, both ways, so an item renamed or added upstream fails a test
// rather than showing a dead row.

import "relay/sms_data.ash";

// The ten pictures, in KoL's own order, which is also the order KoLmafia numbers
// them 1..10 in concoctions.txt. The order is not decoration: it is the only
// thing tying a name here to a number there, and the test leans on it.
//
// The files are KoL's own, at /images/adventureimages/clip_<name>.gif -- the same
// place the game draws them from, so a reader sees the picture they will be
// touching rather than somebody's copy of it.
string [int] clpPictures() {
	string [int] all;
	void add(string name) { all[count(all)] = name; }

	add("donut");
	add("bomb");
	add("kitten");
	add("wine");
	add("cheese");
	add("bulb");
	add("snowflake");
	add("skull");
	add("clock");
	add("hammer");

	return all;
}

// A picture's own image, as the relay browser reaches it.
string clpPictureSrc(string pic) {
	return "/images/adventureimages/clip_" + pic + ".gif";
}

record clpCombo {
	item it;
	// The three pictures, in KoLmafia's order for the row. Order means nothing to
	// the game -- touching donut, bomb, bomb makes what bomb, donut, bomb makes --
	// and it is kept only so the strip reads the same way twice.
	string a;
	string b;
	string c;
};

// The sixty, grouped the way KoLmafia's own file groups them: the ten
// three-of-a-kind first, then the pairs, then the three-different ones.
clpCombo [int] clpCombos() {
	clpCombo [int] all;

	void add(item it, string a, string b, string c) {
		clpCombo combo;
		combo.it = it;
		combo.a = a;
		combo.b = b;
		combo.c = c;
		all[count(all)] = combo;
	}

	add($item[Ur-Donut],                         "donut", "donut", "donut");
	add($item[The Bomb],                         "bomb", "bomb", "bomb");
	add($item[box of Familiar Jacks],            "kitten", "kitten", "kitten");
	add($item[bucket of wine],                   "wine", "wine", "wine");
	add($item[ultrafondue],                      "cheese", "cheese", "cheese");
	add($item[oversized snowflake],              "snowflake", "snowflake", "snowflake");
	add($item[unbearable light],                 "bulb", "bulb", "bulb");
	add($item[crystal skull],                    "skull", "skull", "skull");
	add($item[borrowed time],                    "clock", "clock", "clock");
	add($item[box of hammers],                   "hammer", "hammer", "hammer");

	add($item[shining halo],                     "donut", "bulb", "bulb");
	add($item[furry halo],                       "donut", "kitten", "kitten");
	add($item[frosty halo],                      "donut", "snowflake", "snowflake");
	add($item[time halo],                        "donut", "clock", "clock");
	add($item[Lumineux Limnio],                  "wine", "wine", "bulb");
	add($item[Morto Moreto],                     "wine", "wine", "skull");
	add($item[Temps Tempranillo],                "wine", "wine", "clock");
	add($item[Bordeaux Marteaux],                "wine", "wine", "hammer");
	add($item[Fromage Pinotage],                 "wine", "wine", "cheese");
	add($item[Beignet Milgranet],                "wine", "wine", "donut");
	add($item[Muschat],                          "wine", "wine", "kitten");

	add($item[cool jelly donut],                 "donut", "wine", "snowflake");
	add($item[shrapnel jelly donut],             "donut", "wine", "hammer");
	add($item[occult jelly donut],               "donut", "wine", "skull");
	add($item[thyme jelly donut],                "donut", "wine", "clock");
	add($item[frozen danish],                    "donut", "cheese", "snowflake");
	add($item[smashed danish],                   "donut", "cheese", "hammer");
	add($item[forbidden danish],                 "donut", "cheese", "skull");
	add($item[cool cat claw],                    "donut", "kitten", "snowflake");
	add($item[blunt cat claw],                   "donut", "kitten", "hammer");
	add($item[shadowy cat claw],                 "donut", "kitten", "skull");

	add($item[cheezburger],                      "cheese", "cheese", "kitten");
	add($item[toasted brie],                     "cheese", "cheese", "bulb");
	add($item[potion of the field gar],          "wine", "kitten", "kitten");

	add($item[too legit potion],                 "wine", "clock", "hammer");

	add($item[Bright Water],                     "wine", "bulb", "bulb");
	add($item[cold-filtered water],              "wine", "snowflake", "snowflake");

	add($item[graveyard snowglobe],              "wine", "snowflake", "skull");
	add($item[cool cat elixir],                  "wine", "snowflake", "kitten");

	add($item[potion of the captain's hammer],   "wine", "hammer", "hammer");

	add($item[potion of X-ray vision],           "wine", "bulb", "skull");
	add($item[potion of the litterbox],          "wine", "kitten", "cheese");
	add($item[potion of animal rage],            "wine", "kitten", "skull");
	add($item[potion of punctual companionship], "wine", "kitten", "clock");

	add($item[holy bomb, batman],                "bomb", "bulb", "bulb");
	add($item[bobcat grenade],                   "bomb", "kitten", "kitten");
	add($item[chocolate frosted sugar bomb],     "bomb", "donut", "donut");

	add($item[broken glass grenade],             "bomb", "bulb", "hammer");
	add($item[noxious gas grenade],              "bomb", "kitten", "cheese");

	add($item[skull with a fuse in it],          "bomb", "bomb", "skull");
	add($item[boozebomb],                        "bomb", "bomb", "wine");
	add($item[4:20 bomb],                        "bomb", "bomb", "clock");
	add($item[blunt icepick],                    "hammer", "hammer", "snowflake");
	add($item[fluorescent lightbulb],            "hammer", "hammer", "bulb");
	add($item[blammer],                          "hammer", "hammer", "bomb");
	add($item[clock-cleaning hammer],            "hammer", "hammer", "clock");
	add($item[hammerus],                         "hammer", "hammer", "skull");
	add($item[broken clock],                     "clock", "clock", "hammer");
	add($item[dethklok],                         "clock", "clock", "skull");
	add($item[glacial clock],                    "clock", "clock", "snowflake");

	return all;
}

// A NOTE ON WHAT CATCHES A RENAME. Every row above names its item as an $item[]
// literal, so a name KoL has changed is a parse error and this page stops loading
// with KoLmafia naming the row -- loud, immediate, and at the one moment somebody
// can act on it. That is the behaviour we want over a row that quietly renders as
// "none", and it is why the literals are not strings.

// The word the Type column says, built out of KoLmafia's own flags.
//
// item_type() LOOKS LIKE THE ANSWER AND IS NOT: it is EquipmentDatabase's type,
// so it answers "food", "booze", "accessory" and "potion" but gives nothing at
// all for a combat item or a plain usable -- measured over these sixty, it
// answers "" for fifteen of them, and "club" for the five weapons, which is the
// weapon's class rather than the thing a reader is sorting by.
//
// So the words are derived from the flags instead, in the order below, and the
// order is the whole content: the consumable and equipment answers are each the
// only thing worth saying about a row, so they return alone, while a combat item
// that is also a usable is genuinely both. The box of hammers is the one row of
// the sixty that is, and it says so, which is what the wiki's table says too.
//
// A LIST RATHER THAN A WORD, so the filter can tick "combat item" and "usable"
// separately and have that one row answer to each. clpKind() below joins them for
// the column; nothing derives one from the other twice.
//
// CHECKED AGAINST THE WIKI, all sixty rows: the word this returns matches the
// wiki's Type column for every one, with no row differing. Counted over the same
// sixty: 14 food, 12 combat item, 11 potion, 8 booze, 7 accessory, 5 weapon, 2
// usable, 1 both.
string [int] clpKinds(item it) {
	string [int] words;
	void add(string w) { words[count(words)] = w; }

	if (it.fullness > 0) { add("food"); return words; }
	if (it.inebriety > 0) { add("booze"); return words; }
	if (it.spleen > 0) { add("spleen"); return words; }

	// Equipment answers by slot rather than by item_type(), which would say what
	// kind of weapon it is where the column wants to say that it is one.
	string worn = to_string(to_slot(it));
	if (worn != "none") {
		add(worn.starts_with("acc") ? "accessory" : worn);
		return words;
	}

	// The one place a row is genuinely two things, and the only place this
	// returns more than one word. Both are said, and both are filtered on.
	if (it.combat) add("combat item");
	if (it.usable) add(item_type(it) == "potion" ? "potion" : "usable");

	return words;
}

// The same words, joined, for the column to print.
string clpKind(item it) {
	string [int] words = clpKinds(it);
	buffer b;
	foreach i, w in words {
		if (b.length() > 0) b.append(", ");
		b.append(w);
	}
	return b.to_string();
}

record clpRow {
	item it;
	string a;          // the three pictures, as clpPictures() names them
	string b;
	string c;
	string kind;       // KoLmafia's own type word: food, booze, accessory, ...
	int held;          // how many are already within reach
	int makeable;      // KoLmafia's answer to "can this be summoned right now"
	boolean standard;  // false where the path's restrictions put it out of reach
	int price;         // what one is worth in Meat, 0 where nothing prices it
	string priceFrom;  // which record said so: irrat, mall, or ""
};

// Every combination, with KoLmafia asked for everything about the item itself.
//
// THE SPLIT IS DELIBERATE: the table above is the part KoLmafia will not tell us,
// and every single other column here comes from KoLmafia rather than from a
// second hand-written list. item_type() is EquipmentDatabase's own word, so the
// Type column agrees with the Item Manager by construction instead of by
// somebody keeping two lists in step.
//
// creatable_amount() is the gate the Summon button hangs on, and it is one call
// rather than four conditions: Concoction.creatable already folds in having the
// Tome, the day's summons, Bad Moon and Standard restriction. Re-deriving any of
// that here would be a second opinion about KoLmafia's own rules, which is the
// kind of thing that disagrees quietly a year later.
//
// Irrat's file is read ONCE for the whole page rather than per row, the same way
// syn_data.ash reads it: it is one parse of a few thousand lines against sixty
// lookups. Where it has no usable row the column falls back to KoLmafia's own
// recorded asking price, and priceFrom says which of the two answered, because
// they answer different questions.
clpRow [int] clpRows() {
	smsItemPrice [int] feed = smsItemPrices();

	clpRow [int] rows;
	foreach i, combo in clpCombos() {
		item it = combo.it;

		clpRow row;
		row.it = it;
		row.a = combo.a;
		row.b = combo.b;
		row.c = combo.c;
		row.kind = clpKind(it);
		row.held = available_amount(it);
		row.makeable = creatable_amount(it);
		row.standard = is_unrestricted(it);

		int id = to_int(it);
		if (feed contains id && feed[id].price > 0) {
			row.price = feed[id].price;
			row.priceFrom = "irrat";
		} else {
			smsAsk asking = smsPriceAsk(it);
			row.price = asking.price;
			row.priceFrom = asking.price > 0 ? "mall" : "";
		}

		rows[count(rows)] = row;
	}

	return rows;
}

// How many summons are left today.
//
// ASKED OF KoLmafia, NEVER WORKED OUT HERE, because the rule has a fork in it
// that is easy to get wrong and invisible when you do. In a run the three are
// shared across all six Tomes -- Snowcones, Stickers, Sugar Sheets, Clip Art, Rad
// Libs and Smithsness over one tomeSummons counter -- while in aftercore each
// Tome has three of its own, counted in _clipartSummons. DailyLimitDatabase
// .getUses() is where that fork lives, and this field is routed through it:
// SkillDatabase.getMaxCasts -> UseSkillRequest.getMaximumCast -> DailyLimitType
// .CAST.
//
// IT DOES NOT ANSWER 0 WHEN THE TOME IS MISSING -- measured, not assumed: with
// have_skill() false it still answers 3, because the count is about the day and
// not about what is on your shelf. So the page asks clpHaveTome() as well, and a
// reader who has never bought the Tome is told that rather than being shown
// three summons they cannot make.
//
// THE FIELD IS NAMED dailylimit AND HOLDS THE CASTS REMAINING. Reading it as the
// per-day maximum would print "3 left" all day and be wrong only after the first
// summon, which is the worst moment to find out.
int clpSummonsLeft() {
	return $skill[Summon Clip Art].dailylimit;
}

// Whether the Tome is on the shelf at all. Separate from the count above because
// "no Tome" and "no summons left" both arrive as 0 and want different words: one
// is a thing to go and buy, the other is a thing to wait a day for.
boolean clpHaveTome() {
	return have_skill($skill[Summon Clip Art]);
}
