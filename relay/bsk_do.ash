// bsk_do.ash -- dress for a busk, cast it, and put everything back.
//
// The Beret Busking page says which outfit reaches which menu; assembling it by
// hand is several clicks across screens KoL's own equip page cannot even reach
// (the display case, Hagnk's). This does the round trip:
//
//   remember what you are wearing  ->  fetch and wear the three pieces  ->
//   Mad Hatrack out, beret onto it  ->  check the power came out right  ->
//   cast  ->  put all five back
//
// TWO CLICKS, NOT ONE. A busk is one of five a day and cannot be taken back, and
// the fetching can spend a Ronin pull or a craft's ingredients, so the first
// click asks and the second acts. The page it asks with says exactly what it is
// about to do.
//
// THE POWER IS CHECKED BEFORE IT CASTS. Everything the menu claims rests on the
// outfit producing the P it was drawn for, so if what you end up wearing does
// not total that, this puts your gear back and casts nothing rather than
// spending a busk on a menu nobody predicted. That is also the in-game proof of
// the Mad Hatrack claim: if the beret on the familiar did not keep the skill, or
// the hat slot did not count, the number comes out wrong and the cast never
// happens.
//
// Everything is put back in a finally, so a failure half way through still
// leaves you dressed as you were -- which is the whole reason it is safe to let
// this move your gear at all.

import "relay/bsk_relay.ash";
import "relay/bsk_equip.ash";

// What you had on before this started, and what it all goes back to.
record bskWorn {
	familiar fam;
	item famItem;
	item hat;
	item pants;
	item shirt;
};

bskWorn bskWornNow() {
	bskWorn was;
	was.fam = my_familiar();
	was.famItem = equipped_item($slot[familiar]);
	was.hat = equipped_item($slot[hat]);
	was.pants = equipped_item($slot[pants]);
	was.shirt = equipped_item($slot[shirt]);
	return was;
}

// Put one slot into a known state and say whether it got there. equip() with
// $item[none] runs KoLmafia's "unequip", so bare is a state like any other.
boolean bskSet(slot which, item want) {
	if (equipped_item(which) == want) return true;
	equip(which, want);
	return equipped_item(which) == want;
}

// Back to how it was. Gear first, familiar last: changing familiar is the
// slowest part and the least likely to fail.
void bskPutBack(bskWorn was) {
	bskSet($slot[hat], was.hat);
	bskSet($slot[pants], was.pants);
	bskSet($slot[shirt], was.shirt);

	// AND THE BERET COMES OFF THE HATRACK, which a restore of the original
	// familiar's own item does not do: when the familiar before the busk was not
	// the Mad Hatrack, the beret simply stayed on the Hatrack -- from a function
	// whose header promises all five pieces go back.
	//
	// Nothing is lost by leaving it: available_amount() still counts the beret,
	// because InventoryManager.getAccessibleCount ends with
	// getEquippedCount(item, true), which walks every owned familiar's item. But
	// the Hatrack goes on wearing it for everything else, and a hat left on a
	// familiar is the kind of thing that later reads as a different bug.
	//
	// Addressed to the Hatrack by name and done before the switch, since ASH's
	// equip(familiar, item) posts a FamiliarRequest for that familiar whoever
	// happens to be out. Only when the Hatrack is not what we are restoring to --
	// if it is, the line below puts its real item back anyway.
	if (was.fam != $familiar[Mad Hatrack]
			&& my_familiar() == $familiar[Mad Hatrack]
			&& equipped_item($slot[familiar]) == $item[prismatic beret]) {
		equip($familiar[Mad Hatrack], $item[none]);
	}

	if (my_familiar() != was.fam) use_familiar(was.fam);
	if (was.fam != $familiar[none]) equip(was.fam, was.famItem);
}

item bskAsked(string field) {
	string given = form_field(field);
	if (!given.is_integer()) return $item[none];
	return to_item(given.to_int());
}

string bskPlanRow(string label, item want, string place) {
	return "<tr><th>" + label + "</th><td>"
		+ (want == $item[none] ? "<span class='bsk-none'>(nothing)</span>"
			: "<b><a class='sms-wiki' target='_blank' rel='noreferrer' href='"
				+ smsAttr(bskWiki(want.to_string())) + "'>" + bskName(want.to_string())
				+ "</a></b> <span class='bsk-dim'>" + get_power(want) + "</span>")
		+ "</td><td class='bsk-where'>"
		+ (want == $item[none] ? ""
			: (item_amount(want) > 0 ? "in inventory" : bskName(place)))
		+ "</td></tr>";
}

void bskBackLink(buffer out) {
	out.append("<p class='sms-note'><a href='" + BSK_PAGE + "'>Back to the busk menu</a></p>\n");
}

void main() {
	bskSettings s = bskSettingsNow();

	item wantHat = bskAsked("hat");
	item wantPants = bskAsked("pants");
	item wantShirt = bskAsked("shirt");
	string hatFrom = form_field("hatfrom");
	string pantsFrom = form_field("pantsfrom");
	string shirtFrom = form_field("shirtfrom");
	int wantPower = form_field("power").is_integer() ? form_field("power").to_int() : -1;
	boolean useHatrack = form_field("hatrack") != "";

	buffer out;

	if (wantPower < 0) {
		bskHead(out, "Busk");
		bskBoxStart(out, "bsk-nothing", "Nothing Asked For", true, true);
		out.append("<p class='sms-note'>This page is the busk menu's button, not a page"
			+ " to visit.</p>\n");
		bskBoxEnd(out);
		bskBackLink(out);
		bskFoot(out);
		out.write();
		return;
	}

	// --- First click: say what it would do -----------------------------------
	if (form_field("go") == "") {
		bskHead(out, "Busk?");
		bskBoxStart(out, "bsk-ask", "Busk at " + wantPower + " Power?", true, true);

		out.append("<table class='bsk-menu'>\n");
		out.append(bskPlanRow("Hat", wantHat, hatFrom));
		out.append(bskPlanRow("Pants", wantPants, pantsFrom));
		out.append(bskPlanRow("Shirt", wantShirt, shirtFrom));
		if (useHatrack) {
			out.append("<tr><th>Familiar</th><td><b>Mad Hatrack</b> wearing the"
				+ " <b>prismatic beret</b></td>"
				+ "<td class='bsk-where'>yours goes back afterwards</td></tr>\n");
		}
		out.append("</table>\n");

		// EVERY COST SAID BEFORE IT IS SPENT, because this is the click that
		// spends them and there is no undo for any of the three.
		out.append("<div class='bsk-note'>");
		out.append("This spends <b>one of your " + (5 - s.used) + " remaining busks</b>,"
			+ " which can't be taken back. ");
		out.append("Anything not already in inventory is fetched from where the menu said"
			+ " it was &mdash; which can spend a pull, a craft's ingredients or meat. ");
		out.append("Your gear and familiar go back to what they are now, whether or not the"
			+ " cast works, and if the outfit doesn't come out to " + wantPower
			+ " power it puts everything back without casting.");
		out.append("</div>\n");

		out.append("<form method='get'>\n");
		out.append("<input type='hidden' name='hat' value='" + to_int(wantHat) + "'>\n");
		out.append("<input type='hidden' name='pants' value='" + to_int(wantPants) + "'>\n");
		out.append("<input type='hidden' name='shirt' value='" + to_int(wantShirt) + "'>\n");
		out.append("<input type='hidden' name='hatfrom' value='" + smsAttr(hatFrom) + "'>\n");
		out.append("<input type='hidden' name='pantsfrom' value='" + smsAttr(pantsFrom) + "'>\n");
		out.append("<input type='hidden' name='shirtfrom' value='" + smsAttr(shirtFrom) + "'>\n");
		out.append("<input type='hidden' name='power' value='" + wantPower + "'>\n");
		if (useHatrack) out.append("<input type='hidden' name='hatrack' value='1'>\n");
		out.append("<input type='hidden' name='go' value='1'>\n");
		out.append("<button type='submit'>Dress, Busk, and Put It All Back</button>\n");
		out.append("</form>\n");
		bskBoxEnd(out);

		bskBackLink(out);
		bskFoot(out);
		out.write();
		return;
	}

	// --- Second click: do it -------------------------------------------------
	bskWorn was = bskWornNow();
	int usedBefore = get_property("_beretBuskingUses").to_int();

	buffer log;
	void note(string said) { log.append("<li>" + said + "</li>\n"); }

	boolean cast = false;
	int reached = -1;
	string stopped = "";

	try {
		// Fetch anything that is not in inventory, from the place the row named.
		void bring(item want, string place) {
			if (want == $item[none] || item_amount(want) > 0) return;
			string took = bskFetchFrom(want, place);
			if (took == "") {
				note("Couldn't get <b>" + bskName(want.to_string()) + "</b> out of "
					+ bskNamedPlace(place) + ".");
			} else {
				note("Took <b>" + bskName(want.to_string()) + "</b> out of " + took + ".");
			}
		}

		bring(wantHat, hatFrom);
		bring(wantPants, pantsFrom);
		bring(wantShirt, shirtFrom);

		boolean dressed = bskSet($slot[hat], wantHat)
			&& bskSet($slot[pants], wantPants)
			&& bskSet($slot[shirt], wantShirt);

		if (!dressed) {
			stopped = "Couldn't put the whole outfit on.";
		} else {
			note("Wore the outfit.");

			if (useHatrack) {
				use_familiar($familiar[Mad Hatrack]);
				if (my_familiar() != $familiar[Mad Hatrack]) {
					stopped = "Couldn't take the Mad Hatrack out.";
				} else {
					equip($familiar[Mad Hatrack], $item[prismatic beret]);
					if (equipped_item($slot[familiar]) != $item[prismatic beret]) {
						stopped = "Couldn't put the prismatic beret on the Mad Hatrack.";
					} else {
						note("Mad Hatrack out, wearing the prismatic beret.");
					}
				}
			}
		}

		if (stopped == "") {
			// THE CHECK THE WHOLE PAGE RESTS ON, and the one place where using the
			// wrong one of the two power functions is invisible.
			//
			// bskPower() adds the Hammertime +3 when the effect is up OR the
			// "assume Hammertime" box is ticked -- and that box is offered
			// precisely when Hammertime is NOT up. So with it ticked, a check
			// written against bskPower would compute the same wrong number as the
			// menu, agree with itself, and cast: KoL resolves the cast against its
			// own getTotalPower(), which takes hammertime from activeEffects, so
			// the real P would be lower and BeretManager would draw from a
			// different seed. One of the day's five spent on a band nobody
			// predicted -- exactly what this check exists to prevent.
			//
			// bskPowerNow() honours only what is true, so the two numbers genuinely
			// differ when the assumption was wrong.
			reached = bskPowerNow(get_power(equipped_item($slot[hat])),
				get_power(equipped_item($slot[pants])),
				get_power(equipped_item($slot[shirt])), s);

			// AND THE BAND ITSELF, asked of KoLmafia on both sides, because the
			// power matching is not quite the question -- the question is whether
			// the effects the page promised are the effects this cast will give.
			// beret_busking_effects() with no arguments is BeretManager's answer
			// from the real getTotalPower() and the real _beretBuskingUses; the
			// two-argument form is what the menu promised. NEITHER SIDE IS OURS,
			// which is the point.
			int [effect] promised = beret_busking_effects(wantPower, usedBefore);
			int [effect] coming = beret_busking_effects();
			boolean sameBand = count(promised) == count(coming);
			if (sameBand) {
				foreach e, n in promised {
					if (!(coming contains e) || coming[e] != n) sameBand = false;
				}
			}

			if (reached != wantPower) {
				stopped = "Dressed, but that came to " + reached + " power rather than "
					+ wantPower + ", so nothing was cast."
					+ (s.hammertime && !s.hammerNow
						? " \"Assume Hammertime\" is ticked and Hammertime is not up,"
							+ " which is worth "
							+ (3 * get_power(equipped_item($slot[pants]))) + " of that."
						: "");
			} else if (!sameBand) {
				// Belt and braces, and it is the one that would catch a gear power
				// this script reads differently from KoLmafia.
				stopped = "Dressed to " + reached + " power as asked, but KoLmafia's own"
					+ " busking effects for right now are not the ones the menu promised,"
					+ " so nothing was cast.";
			} else if (!have_skill($skill[Beret Busking])) {
				// Only reachable with the beret on the Hatrack: if KoLmafia's
				// "hat - Mad Hatrack - willowy bonnet - YES" did not hold, this is
				// where it shows, and it costs nothing.
				stopped = "Dressed to " + reached + " power, but Beret Busking isn't"
					+ " available &mdash; the beret doesn't seem to grant it from the Mad"
					+ " Hatrack after all.";
			} else {
				note("Power came out at <b>" + reached + "</b>, as the menu said.");
				use_skill(1, $skill[Beret Busking]);
				cast = get_property("_beretBuskingUses").to_int() > usedBefore;
				if (!cast) stopped = "KoLmafia didn't manage to cast Beret Busking.";
			}
		}
	} finally {
		bskPutBack(was);
	}

	bskHead(out, cast ? "Busked" : "Didn't busk");

	// WHAT HAPPENED IS THE FIRST SECTION'S BAR: the answer to the question the
	// previous page asked, named the way every other section on these two pages
	// is named.
	if (cast) {
		bskBoxStart(out, "bsk-done", "Busked at " + reached + " Power", true, true);
		if (stopped != "") out.append("<div class='bsk-note'>" + stopped + "</div>\n");
		out.append("<div class='bsk-effects'>\n");
		foreach e, turns in bskEffects(reached, usedBefore) {
			// fresh: you have every one of these because the cast just gave it to
			// you, so dimming them would dim the whole answer.
			out.append(bskEffectHtml(e, turns, bskNotable(), true));
		}
		out.append("</div>\n");
		out.append("<p class='sms-note'>" + (5 - get_property("_beretBuskingUses").to_int())
			+ " busks left today.</p>\n");
		bskBoxEnd(out);
	} else {
		bskBoxStart(out, "bsk-done", "Nothing Was Cast", true, true);
		out.append(stopped == ""
			? "<p class='sms-note'>No busk was cast and nothing was spent.</p>\n"
			: "<div class='bsk-note'>" + stopped + "</div>\n");
		bskBoxEnd(out);
	}

	// What it did, and what everything went back to, which is the same account:
	// the put-back is the last step of it rather than a line after.
	bskBoxStart(out, "bsk-log", "What It Did", true, false);
	out.append("<ul class='bsk-log'>\n" + log.to_string() + "</ul>\n");
	out.append("<p class='sms-note'>Put back: <b>" + bskName(was.hat.to_string())
		+ "</b> / <b>" + bskName(was.pants.to_string())
		+ "</b> / <b>" + bskName(was.shirt.to_string())
		+ "</b>, familiar <b>" + bskName(was.fam.to_string()) + "</b>");
	if (was.famItem != $item[none]) {
		out.append(" wearing <b>" + bskName(was.famItem.to_string()) + "</b>");
	}
	out.append(".</p>\n");
	bskBoxEnd(out);

	bskBackLink(out);
	bskFoot(out);
	out.write();
}
