// bsk_gear.ash -- where a piece of equipment could come from, on the
// maximizer's terms.
//
// Beret Busking is decided entirely by the power of three slots, so the page's
// first job is to know every hat, every pair of pants and every shirt you could
// have on when you cast -- not just the ones you are wearing. That means asking
// a question the maximizer already answers: what could you get hold of, and
// what would getting it cost.
//
// ON THE MAXIMIZER'S TERMS, deliberately. A piece this offers to buy should be
// a piece the maximizer would have offered to buy, so the three controls are
// its three controls, meaning what they mean there -- how far to reach, whether
// to check prices, and the most to pay.
//
// BUT IN PREFERENCES OF THIS PAGE'S OWN. They started out reading and writing
// maximizerEquipmentScope, maximizerPriceLevel and maximizerMaxPrice directly,
// which is wrong in a way worth recording: MaximizerFrame reads those three
// once when its window is built and never writes them back, so they are what
// the Preferences pane sets -- the values that window opens with. Writing them
// from here would change what the maximizer does next time somebody ran it, and
// the maximizer SPENDS MEAT where this only browses. Reading them is fine and
// still happens: an unset setting here falls back to the maximizer's, so the
// two agree until you change one.
//
// Nothing here checks whether you could WEAR a piece. This lists what you could
// get hold of; can_equip() is the caller's question, and bsk_relay.ash asks it.

import "relay/sms_data.ash";

record bskLimits {
	int scope;             // 0 on hand, 1 creatable, 2 pullable/buyable (EquipScope.byIndex)
	int priceLevel;        // 0 don't check, 1 buyable only (PriceLevel.byIndex)
	int maxPriceSet;       // the price field as typed, 0 when it is empty

	int maxPrice;          // the most this will pay for one piece, after the fallback
	string maxPriceFrom;   // which preference that came from
	boolean noAdventures;  // maximizerNoAdventures: skip anything costing turns
	boolean mallOpen;      // can_interact(): out of Ronin, so the mall is reachable
	int meat;

	// And whether each place you might take a piece out of will let you today.
	boolean caseOpen;      // KoL: "While in Hardcore or Ronin mode, you can put
	                       // items in the case, but not take them out."
	int pulls;             // pulls_remaining(): -1 unlimited, 0 none, n in Ronin
	string limited;        // limit_mode(): "" in ordinary play, "spelunky" and
	                       // friends otherwise, where none of this is reachable
	boolean inChoice;      // sitting in a choice, where CreateItemRequest refuses
	                       // to make anything (shouldAbortIfInChoice)
};

bskLimits bskLimitsNow(string prefix) {
	bskLimits l;

	string scope = get_property(prefix + "EquipmentScope");
	l.scope = (scope == "" ? get_property("maximizerEquipmentScope") : scope).to_int();

	string level = get_property(prefix + "PriceLevel");
	l.priceLevel = (level == "" ? get_property("maximizerPriceLevel") : level).to_int();

	// AN UNSET PRICE IS NOT A PRICE OF ZERO: unset means "whatever the
	// maximizer's field says", zero means "I emptied the field", and both then
	// fall through to autoBuyPriceLimit.
	string typed = get_property(prefix + "MaxPrice");
	l.maxPriceSet = (typed == "" ? get_property("maximizerMaxPrice") : typed).to_int();
	l.maxPriceFrom = typed == "" ? "maximizerMaxPrice" : prefix + "MaxPrice";

	// Maximizer.maximize(): an empty price field falls back to the same
	// preference the "buy" command uses.
	l.maxPrice = l.maxPriceSet;
	if (l.maxPrice <= 0) {
		l.maxPrice = get_property("autoBuyPriceLimit").to_int();
		l.maxPriceFrom = "autoBuyPriceLimit";
	}

	l.noAdventures = get_property("maximizerNoAdventures").to_boolean();
	l.mallOpen = can_interact();
	l.meat = my_meat();

	l.caseOpen = can_interact();
	l.pulls = pulls_remaining();
	l.limited = limit_mode();
	l.inChoice = handling_choice();

	return l;
}

// Why you could not act on a row right now, or "" when you could.
//
// SAID RATHER THAN HIDDEN: a hat in the case is still worth knowing about in
// Ronin, it just is not worth clicking.
//
// Only the places this will actually fetch from are gated. Craftable and mall
// rows are never clickable -- making a thing and shopping the mall are
// decisions of their own -- so there is nothing to explain about them.
string bskReachFor(string place, int price, string currency, int have, string missing, bskLimits limits) {
	if (limits.limited != "") return "not while " + limits.limited;

	switch (place) {
		case "display case":
			return limits.caseOpen ? "" : "can't take out in Ronin";
		case "Hagnk's":
			// -1 is unlimited, 0 is Hardcore, or a Ronin day already spent.
			return limits.pulls == 0 ? "no pulls left" : "";
		case "NPC store":
			return limits.meat < price ? "not enough meat" : "";
		case "craftable":
			// CreateItemRequest.run() begins with abortIfInChoice() unless a
			// concoction says otherwise, and the default says otherwise is rare.
			return limits.inChoice ? "not while you're in a choice" : "";
		case "coinmaster":
			// sell_cost() names every currency a row wants, so the shortfall is
			// known rather than guessed at; see bskCoinmasterFor().
			return missing == "" ? "" : "not enough " + missing;
	}

	return "";
}

// Could you make one now?
//
// creatable_amount() is KoLmafia's own answer -- Concoction.creatable, the same
// number CheckedItem reads -- so what counts as an ingredient you have is
// decided by your autoSatisfyWith* settings, exactly as it is for the maximizer.
boolean bskCanCraft(item it, bskLimits limits) {
	if (creatable_amount(it) < 1) return false;

	// CheckedItem zeroes a concoction that would cost adventures when
	// maximizerNoAdventures is set.
	if (limits.noAdventures && creatable_turns(it, 1) > 0) return false;

	// "We never want to suggest turning Mr. Accessories into other items" --
	// CheckedItem, which checks the first ingredient. This checks all of them,
	// which can only be more cautious.
	foreach ingredient in get_ingredients(it) {
		if (ingredient == $item[Mr. Accessory] || ingredient == $item[Uncle Buck]) return false;
	}

	return true;
}

// What a coinmaster wants for a piece, as far as a script can tell.
//
// KoLmafia treats a coinmaster purchase as a way of MAKING the item rather than
// a way of buying it: the concoction's crafting type is COINMASTER, and
// ConcoctionDatabase permits that type only when autoSatisfyWithCoinmasters is
// set. That is the whole of how the maximizer sees these -- CheckedItem reads
// Concoction.creatable and no more -- so with the preference off the maximizer
// does not offer them either, and with it on they arrive as "creatable".
//
// This asks the coinmaster directly instead, so the answer does not depend on a
// preference about what KoLmafia may spend unasked. Same reasoning as the
// display case: a click here is the asking.
record bskCoinOffer {
	boolean found;      // an accessible coinmaster sells it, and you hold some of what it wants
	string seller;      // whose counter it is
	string costs;       // what it wants, in full: "5 star + 3 line + 1 star chart"
	string missing;     // the first of those you are short of, or ""
};

// sell_cost() is the function for this and it took a while to find. It answers
// with a map of currency to count -- shopRow.getCosts(), so a multi-currency row
// comes back whole -- where sell_price() gives only a number and throws the
// currency away.
//
// ONE WRINKLE. A currency the master keeps in a preference rather than in your
// inventory -- swagger, Sept-Embers -- comes back keyed by $item[none] with the
// right count. The name and your balance are on the master itself, so those two
// are read from there.
bskCoinOffer bskCoinmasterFor(item it) {
	bskCoinOffer offer;
	if (!is_coinmaster_item(it)) return offer;

	foreach master in $coinmasters[] {
		if (!master.sells_item(it)) continue;

		// is_accessible() is the right question, and most of KoLmafia's
		// coinmasters answer it with a check of their own. The rest have none,
		// and CoinmasterData.accessibleInternal() then says yes to anything
		// whose zone is not marked "Removed" -- which is how a traveling
		// Thanksgiving salesman comes to be selling gravy boats in March, his
		// stall being a Feast of Boris affair. See below for the second test
		// that catches those.
		if (!master.is_accessible()) continue;

		int [item] cost = master.sell_cost(it);
		if (count(cost) == 0) continue;

		string costs = "";
		string missing = "";
		boolean anyHeld = false;

		foreach part, many in cost {
			string named = part == $item[none] ? master.token : to_string(part);
			int held = part == $item[none] ? master.available_tokens : item_amount(part);

			costs = costs + (costs == "" ? "" : " + ") + many + " " + named;
			if (held > 0) anyHeld = true;
			if (held < many && missing == "") missing = named;
		}

		// The second test, for the counters KoLmafia does not gate: a currency
		// you hold none of is a shop you do not shop at. It errs only one way --
		// it can hide something you could have bought if you hold none of its
		// currency and could go and get some today, which is the same day you
		// would have had to go and get it.
		if (!anyHeld) continue;

		offer.found = true;
		offer.seller = to_string(master);
		offer.costs = costs;
		offer.missing = missing;
		return offer;
	}

	return offer;
}

// What a piece is made out of, as a list a person can read.
//
// Built by hand rather than with join_strings(), which wants a real array:
// "string [int]" declares a MAP, and handing one over throws a
// ClassCastException inside the interpreter.
string bskRecipe(item it) {
	string said = "";
	foreach part, many in get_ingredients(it) {
		said = said + (said == "" ? "" : ", ") + many + " x " + part;
	}
	return said;
}

// --- What you can reach -----------------------------------------------------

record bskGearEntry {
	item it;
	string where;
	int price;        // what one costs, where you'd buy it
	string currency;  // and in what -- "" for meat, a token's name otherwise
	string seller;    // whose counter it is, for a coinmaster
	float age;        // how old the mall price is, in days
	int turns;        // adventures making one would spend, for a craftable
	string costs;     // and what it would be made out of
	string reach;     // "" when you could act on it now, or why you couldn't
};

// Which items are in the display case, by item id.
//
// READ FROM THE PAGE rather than through KoLmafia's get_display(), because
// get_display() posts a DisplayCaseRequest, and that -- like EquipmentRequest
// and ClosetRequest -- begins with GenericRequest.abortIfInFightOrChoice(). From
// inside a choice the request never goes out, the case comes back empty, and the
// gCLI gets a red "You are currently in a choice." for its trouble.
//
// The ids alone are wanted: this asks WHICH items are in the case, not how many.
// A player with no display case gets a page with no addform() calls in it, and
// so does a request KoL bounces back to a choice, which is the whole of "if they
// have access" either way.
//
// READ ONCE PER RUN AND KEPT, because the read is a page load and bskAvailable()
// is called once per slot: this page asks about three slots and must not ask KoL
// three times. Whole-case rather than per-slot for the same reason -- one read
// answers for every slot a caller goes on to want.
boolean bskCaseWasRead;
int [item] bskCaseContents;

int [item] bskCaseAll() {
	if (bskCaseWasRead) return bskCaseContents;

	int [item] found;
	string page = visit_url("managecollectionshelves.php").to_string();
	matcher entry = create_matcher("addform\\((\\d+)", page);
	while (entry.find()) {
		item it = to_item(entry.group(1).to_int());
		if (it != $item[none]) found[it] = 1;
	}

	bskCaseContents = found;
	bskCaseWasRead = true;
	return bskCaseContents;
}

int [item] bskCaseItems(slot which) {
	int [item] found;
	foreach it in bskCaseAll() {
		if (to_slot(it) == which) found[it] = 1;
	}
	return found;
}

// Every piece you could get a busk out of today, nearest first, each listed
// once.
//
// The places are walked in the order a piece is cheapest to reach from -- what
// you are wearing, then inventory, then the closet, then the case, and only then
// the ones you would have to make or buy -- and each piece keeps the FIRST place
// it turns up in. bskPlaceRank() in bsk_relay.ash states the same order as a
// number, and the two have to agree.
bskGearEntry [int] bskAvailable(slot which, bskLimits limits) {
	bskGearEntry [int] found;
	boolean [item] seen;

	// What the coinmaster being considered wants, set just before the add() that
	// uses it. Only one piece is ever in flight, so there is nothing to collide.
	string sellingNow = "";
	string costingNow = "";
	string missingNow = "";

	void add(item it, string where, int price, string currency, int have, float age) {
		if (it == $item[none]) return;
		if (to_slot(it) != which) return;
		if (seen contains it) return;
		seen[it] = true;

		bskGearEntry e;
		e.it = it;
		e.where = where;
		e.price = price;
		e.currency = currency;
		e.seller = sellingNow;
		e.age = age;
		// Only a craft spends adventures, and only when maximizerNoAdventures is
		// off -- with it on, nothing costing a turn is in the list to begin with.
		// The ingredients go over too: making a piece consumes them whether or
		// not it costs a turn, and that is what the click is really spending.
		e.turns = where == "craftable" ? creatable_turns(it, 1) : 0;
		e.costs = where == "craftable" ? it.bskRecipe() : costingNow;
		e.reach = bskReachFor(where, price, currency, have, missingNow, limits);
		found[count(found)] = e;
	}

	// The places you already have one, where nothing is paid.
	void have(item it, string where) {
		add(it, where, 0, "", 0, 0.0);
	}

	have(equipped_item(which), "worn");

	foreach it in get_inventory() have(it, "inventory");
	foreach it in get_closet() have(it, "closet");
	foreach it in bskCaseItems(which) have(it, "display case");

	// Hagnk's LAST of the places you already own it, because out of Ronin a pull
	// is free but in Ronin it is one of the day's twenty, and the case and the
	// closet never cost anything.
	foreach it in get_storage() have(it, "Hagnk's");

	// And then the rest of the game's equipment, on the maximizer's terms. One
	// pass, and each piece stops at the first source that can supply it, so
	// nothing is offered for sale that you could make and nothing is offered at
	// all that you already have.
	foreach it in $items[] {
		if (to_slot(it) != which) continue;
		if (seen contains it) continue;

		// ItemDatabase.isAllowed: a standard-restricted piece cannot be bought
		// or pulled, so there is nothing to offer.
		if (!is_unrestricted(it)) continue;

		if (it.bskCanCraft(limits)) {
			add(it, "craftable", 0, "", 0, 0.0);
			continue;
		}

		// CheckedItem.npcBuyable: affordable at all is maxPrice / price >= 1.
		// The daily limit some NPC stores put on an item (NPCStoreDatabase's
		// quantity, which CheckedItem caps by) is not reachable from a script,
		// so a limited piece is listed like any other.
		int store = npc_price(it);
		if (store > 0 && store <= limits.maxPrice) {
			add(it, "NPC store", store, "meat", limits.meat, 0.0);
			continue;
		}

		// A coinmaster that is open to you now, on its own terms rather than on
		// the maximizer's: the price limit is about meat, and none of this is
		// paid in meat.
		if (is_coinmaster_item(it)) {
			bskCoinOffer offer = it.bskCoinmasterFor();
			if (offer.found) {
				sellingNow = offer.seller;
				costingNow = offer.costs;
				missingNow = offer.missing;
				add(it, "coinmaster", 0, "", 0, 0.0);
				sellingNow = "";
				costingNow = "";
				missingNow = "";
				continue;
			}
		}

		// CheckedItem.mallBuyable, minus the live price check -- see
		// smsPriceAsk()'s comment in sms_data.ash for why that check is left out.
		//
		// PRICE LEVEL 0 IS "DON'T CHECK", and CheckedItem means it: the price
		// test is skipped entirely and validate() returns before looking one up.
		// So at that setting a piece is offered whatever it costs, which is what
		// the maximizer would do.
		if (limits.mallOpen && is_tradeable(it)) {
			smsAsk asking = smsPriceAsk(it);
			int price = asking.price;
			boolean affordable = limits.priceLevel == 0
				|| (price <= limits.maxPrice && price <= limits.meat);
			if (price > 0 && affordable) {
				add(it, "mall", price, "meat", limits.meat, asking.age);
			}
		}
	}

	return found;
}
