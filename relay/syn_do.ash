// syn_do.ash -- one Sweet Synthesis cast, checked first.
//
// THE ONLY FILE HERE THAT CALLS sweet_synthesis(). One press, one cast: no
// quantity, which is the right shape for what this spends -- 1 of a day's spleen
// and two candies that do not come back. Keeping the casting in a file of its
// own is what makes "this page can spend a spleen and destroy two candies" a
// sentence about one named file rather than about the relay folder.
//
// EVERYTHING THE PAGE ASSUMED IS RE-ASKED HERE. The page worked out its pairs
// when it loaded, and in between you may have chewed something, eaten a candy,
// or had a fight hand you one; KoLmafia may also have refreshed inventory
// underneath it. So the spleen, both counts and the resulting effect are checked
// against KoLmafia now rather than taken from the request -- and the effect is
// checked BY NAME, so a request that would make something other than what the
// button said is refused instead of cast.
//
// The browser asks first as well, in smsAsk's box, which is about giving the
// reader a chance to stop; this is about being right. Neither substitutes for
// the other.

import "relay/syn_data.ash";

void answer(boolean ok, string error, string body) {
	buffer out;
	out.append("{\"ok\":" + (ok ? "true" : "false"));
	out.append(",\"error\":" + smsJsonText(error));
	if (body != "") out.append("," + body);
	out.append("}");
	out.write();
}

// What the page needs to put itself right again: the effect it got, and the
// numbers that changed.
string synAfter(effect e, item a, item b) {
	buffer out;
	out.append("\"effect\":" + smsJsonText(e.to_string()));
	out.append(",\"turns\":" + have_effect(e));
	out.append(",\"boxes\":" + smsJsonText(smsEffectBoxes(e)));
	out.append(",\"heldA\":" + synHeld(a));
	out.append(",\"heldB\":" + synHeld(b));
	out.append(",\"spleenUsed\":" + my_spleen_use());
	out.append(",\"spleenLimit\":" + spleen_limit());
	return out.to_string();
}

void main() {
	if (form_field("pwd") != my_hash()) {
		answer(false, "This page is out of date. Reload it.", "");
		return;
	}

	item a = form_field("a").to_int().to_item();
	item b = form_field("b").to_int().to_item();
	string want = form_field("want");

	if (!have_skill($skill[Sweet Synthesis])) {
		answer(false, "You don't know Sweet Synthesis.", "");
		return;
	}

	if (a == $item[none] || b == $item[none] || !a.candy || !b.candy) {
		answer(false, "That is not two candies.", "");
		return;
	}

	if (my_spleen_use() >= spleen_limit()) {
		answer(false, "Your spleen has already taken enough abuse for one day.", "");
		return;
	}

	// TWO PIECES WHEN IT IS THE SAME CANDY TWICE, which is a real pairing -- an
	// even item id doubles to an even sum, so plenty of effects can only be
	// reached that way -- and the one place a count check gets written wrong.
	int need = (a == b) ? 2 : 1;
	if (synHeld(a) < need) {
		answer(false, "You have " + synHeld(a) + " " + a + ", and this needs "
			+ need + ".", "");
		return;
	}
	if (a != b && synHeld(b) < 1) {
		answer(false, "You have no " + b + ".", "");
		return;
	}

	effect got = sweet_synthesis_result(a, b);
	if (got == $effect[none]) {
		answer(false, a + " and " + b + " synthesise nothing.", "");
		return;
	}
	// Checked by name, because the whole point of the page is which effect a
	// pair reaches: a request that has drifted from what the button said is a
	// wasted spleen rather than a surprise worth having.
	// Decoded on both sides, the same as the clip art endpoint: the page sends the
	// name it was given and KoLmafia answers in its own spelling, and whether those
	// two agree character for character depends on whether the effect happens to be
	// one of the ones KoLmafia keeps HTML-encoded. The drift this guards against is
	// a DIFFERENT effect, which no amount of decoding makes look the same.
	if (want != "" && smsPlain(want) != smsPlain(got.to_string())) {
		answer(false, "Those two make " + got + " now, not " + want
			+ ". Reload the page.", "");
		return;
	}

	if (!sweet_synthesis(a, b)) {
		// KoLmafia has already said why in the gCLI; what is left to say here is
		// that nothing happened, which the page cannot otherwise tell from a
		// cast that worked.
		answer(false, "KoLmafia would not cast it. See the gCLI.", "");
		return;
	}

	answer(true, "", synAfter(got, a, b));
}
