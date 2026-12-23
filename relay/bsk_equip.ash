// bsk_equip.ash -- bring a piece of equipment into inventory from wherever the
// page said it was.
//
// THE PLACE COMES FROM THE ROW THAT WAS CLICKED rather than being worked out
// here, so that a click on a hat in the display case cannot quietly turn into a
// purchase because the take failed. Each one is checked again before it is acted
// on: the page may have been open a while, and a row is only as fresh as the
// moment it was drawn.
//
// Most of the work goes out as a URL through visit_url() rather than through
// KoLmafia's own take_closet(), take_display() and take_storage(), because those
// begin with GenericRequest.abortIfInFightOrChoice() -- so a caller sitting in a
// choice gets nothing and a red line in the gCLI. A caller that is not in a
// choice would be fine either way, so the URL path is kept for both rather than
// branching on something the caller cannot promise.

// A FUNCTION RATHER THAN A FILE-SCOPE CONSTANT: a relay script's interpreter is
// kept and reused between requests, so anything worked out once at the top would
// outlive the session it was worked out in.
//
// my_hash() and never anything typed. The password itself is never handled here;
// this is the same way KoL's own pages hand it over.
string bskPwd() {
	return my_hash();
}

// A place as it reads in the middle of a sentence.
string bskNamedPlace(string place) {
	switch (place) {
		case "closet": return "your closet";
		case "display case": return "your display case";
		case "Hagnk's": return "Hagnk's";
		case "craftable": return "the ingredients for it";
		case "coinmaster": return "the coinmaster";
		case "NPC store": return "the store";
	}
	return "anywhere this can reach";
}

// Bring one into inventory from the place the table said it was in, and only
// from there.
//
// Returns "" when nothing was fetched, which the caller reads as failure only if
// the piece still is not in inventory.
string bskFetchFrom(item it, string place) {
	if (item_amount(it) > 0) return "";

	switch (place) {
		case "closet":
			if (closet_amount(it) < 1) return "";
			visit_url("inventory.php?action=closetpull&ajax=1&qty=1&whichitem="
				+ to_int(it) + "&pwd=" + bskPwd());
			return item_amount(it) > 0 ? "closet" : "";

		case "display case":
			// KoL: "While in Hardcore or Ronin mode, you can put items in the
			// case, but not take them out."
			if (!can_interact()) return "";
			visit_url("managecollection.php?action=take&ajax=1&howmany1=1&whichitem1="
				+ to_int(it) + "&pwd=" + bskPwd());
			return item_amount(it) > 0 ? "display case" : "";

		case "Hagnk's":
			if (storage_amount(it) < 1) return "";
			// pulls_remaining() is -1 out of Ronin, 0 in Hardcore or on a Ronin
			// day already spent, and the count left otherwise.
			if (pulls_remaining() == 0) return "";
			visit_url("storage.php?action=pull&ajax=1&howmany1=1&whichitem1="
				+ to_int(it) + "&pwd=" + bskPwd());
			return item_amount(it) > 0 ? "Hagnk's" : "";

		case "craftable":
			// KoLmafia's own create, which knows every way a thing can be made
			// and which ingredients go into it. It refuses while a choice is open
			// (CreateItemRequest.run calls abortIfInChoice).
			create(1, it);
			return item_amount(it) > 0 ? "craftable" : "";

		case "coinmaster":
			// Which master is worked out here rather than sent, for the same
			// reason the place is: a row is only as fresh as the moment it was
			// drawn. KoLmafia knows what the master wants even where the table
			// could not read it, and refuses the purchase if you cannot pay.
			foreach master in $coinmasters[] {
				if (!master.sells_item(it)) continue;
				if (!master.is_accessible()) break;
				buy(master, 1, it);
				break;
			}
			return item_amount(it) > 0 ? "coinmaster" : "";

		case "NPC store":
			int price = npc_price(it);
			if (price < 1 || my_meat() < price) return "";
			// PRICED AT WHAT THE ROW PROMISED, so you cannot pay more than it
			// said. Out of Ronin KoLmafia looks at the mall as well and takes
			// whichever is cheaper, which can only be better than the promise.
			buy(1, it, price);
			return item_amount(it) > 0 ? "NPC store" : "";
	}

	return "";
}
