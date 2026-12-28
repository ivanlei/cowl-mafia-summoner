// clp_do.ash -- one clip art summon, checked first.
//
// THE ONLY FILE HERE THAT SUMMONS ANYTHING. One press, one item: no quantity,
// which is the right shape for what this spends -- 1 of the day's 3 Tome summons,
// which do not come back and which in a run are shared with five other Tomes.
// Keeping it in a file of its own is what makes "this page can spend a Tome
// summon" a sentence about one named file rather than about the relay folder.
//
// IT DOES NOT POST THE PICTURES, and that is the whole shape of this file.
// create() hands the job to KoLmafia, which looks the item up in its own
// concoctions.txt, unpacks the three clip numbers out of the concoction's param
// and posts clip1/clip2/clip3 itself (ClipArtRequest). So the triples the page
// draws are never sent anywhere: the worst a wrong one can do is draw the wrong
// picture beside the right item.
//
// EVERYTHING THE PAGE ASSUMED IS RE-ASKED HERE. The page was written at load, and
// in between a summon may have been spent in another tab, rollover may have
// happened, or a fight may have handed you one of these already. So the skill, the
// day's allowance and KoLmafia's own creatable answer are all asked again rather
// than taken from the request.
//
// AND THE ITEM IS CHECKED TO BE A CLIP ART SUMMON AT ALL. This endpoint is
// reachable from any page in the browser, so an item id arriving here is not
// trusted to be one of the sixty: craft_type() has to agree before create() is
// called. Without that check this would be a general-purpose "make me one of
// these" endpoint, which is a much larger thing than the page it belongs to.
//
// The browser asks first as well, in smsAsk's box, which is about giving the
// reader a chance to stop; this is about being right. Neither substitutes for the
// other.

import "relay/clp_data.ash";

void answer(boolean ok, string error, string body) {
	buffer out;
	out.append("{\"ok\":" + (ok ? "true" : "false"));
	out.append(",\"error\":" + smsJsonText(error));
	if (body != "") out.append("," + body);
	out.append("}");
	out.write();
}

// What the page needs to put itself right again: how many of the thing you now
// have, and how many summons are left.
string clpAfter(item it) {
	buffer out;
	out.append("\"item\":" + smsJsonText(it.to_string()));
	out.append(",\"held\":" + available_amount(it));
	out.append(",\"left\":" + clpSummonsLeft());
	return out.to_string();
}

void main() {
	if (form_field("pwd") != my_hash()) {
		answer(false, "This page is out of date. Reload it.", "");
		return;
	}

	item it = form_field("item").to_int().to_item();
	string want = form_field("want");

	if (it == $item[none]) {
		answer(false, "That is not an item.", "");
		return;
	}

	// The gate described above. KoLmafia's own word for the method, so an item it
	// does not consider a clip art summon is refused whatever the page thought.
	if (craft_type(it) != "Summon Clip Art") {
		answer(false, it + " is not a clip art summon.", "");
		return;
	}

	// Checked by name as well, the same way the Sweet Synthesis endpoint checks
	// its effect: if what the row said and what the id means have come apart, a
	// Tome summon is a poor way to find out.
	// COMPARED DECODED ON BOTH SIDES. The row carries the name a reader can see --
	// smsPlain'd, because that is what goes on the page -- while it.to_string() is
	// KoLmafia's own spelling, entities and all. For these sixty the two are the
	// same string, and for the 371 KoLmafia keeps encoded they are not, so a check
	// written against one spelling would start refusing good requests the day a
	// clip art item with an accent in it arrives.
	if (want != "" && smsPlain(want) != smsPlain(it.to_string())) {
		answer(false, "That row is for " + want + " and the request says " + it
			+ ". Reload the page.", "");
		return;
	}

	if (!clpHaveTome()) {
		answer(false, "You don't have the Tome of Clip Art.", "");
		return;
	}

	if (clpSummonsLeft() < 1) {
		answer(false, "No Tome summons left today.", "");
		return;
	}

	// KoLmafia's own answer, which folds in the Tome, the day's summons, Bad Moon
	// and the path's restrictions. Asked last of the four because the three above
	// can each say something more useful about why.
	if (creatable_amount(it) < 1) {
		answer(false, "KoLmafia says " + it + " cannot be summoned right now.", "");
		return;
	}

	int before = item_amount(it);
	if (!create(1, it)) {
		// KoLmafia has already said why in the gCLI; what is left to say here is
		// that nothing happened, which the page cannot otherwise tell from a
		// summon that worked.
		answer(false, "KoLmafia would not summon it. See the gCLI.", "");
		return;
	}

	// CHECKED RATHER THAN ASSUMED: ClipArtRequest reports "Creation failed, no
	// results detected" on its own terms, and a true return with nothing in
	// inventory is exactly the case where the page would otherwise tell a reader
	// they had got something.
	if (item_amount(it) <= before) {
		answer(false, "The summon reported success but no " + it + " arrived."
			+ " See the gCLI.", "");
		return;
	}

	answer(true, "", clpAfter(it));
}
