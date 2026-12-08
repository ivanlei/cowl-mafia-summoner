// The one thing this project does that touches the game: reading the Mimic DNA
// Bank's own page.
//
// It is a button, never automatic, because it has to equip a familiar to do it.
// The bank's page exists only while the Chest Mimic is the active familiar --
// with anything else out, the spot in town is not there at all -- so the
// sequence is: note what is out, put the Mimic out, read the page, LEAVE
// WITHOUT ANSWERING EITHER OPTION, put the familiar back.
//
// Leaving without answering is the whole care in this file. The page is a
// choice (1517) with two submit buttons on it, one of which spends 100 familiar
// experience and one of the day's eleven eggs, and the other of which gives
// away a monster from your own egg. Neither is what a reader asked for by
// pressing a button labelled Refresh, so this visits main.php to drop the
// choice rather than submitting anything. Verified against the game: no turn
// spent, no egg obtained, no egg donated, handling_choice false afterwards, and
// the familiar back where it was.
//
// It answers JSON, because the page's own script calls it and a half-finished
// HTML page is a worse way to say "the familiar could not be swapped".

import "relay/sms_data.ash";

string smsSaid(boolean ok, string said) {
	return "{\"ok\":" + (ok ? "true" : "false") + ",\"said\":\"" + smsJson(said) + "\"}";
}

void main() {
	if (!have_familiar($familiar[Chest Mimic])) {
		write(smsSaid(false, "You have no Chest Mimic, so there is no bank to read."));
		return;
	}

	// Both of these are asked before the familiar is touched. A fight or a choice
	// already open is what place.php answers with instead of the bank, so this is a
	// true answer where the guard further down could only say the page was wrong.
	// And the walk-away below drops a choice by visiting main.php: with somebody
	// else's choice already open, that would abandon it and whatever it offered.
	// Asking first means the only choice this file can ever walk away from is the
	// one it opened itself.
	if (current_round() > 0) {
		write(smsSaid(false, "You are in a fight, and the game answers with the fight rather"
			+ " than the bank. Finish it, then press Refresh."));
		return;
	}
	if (handling_choice()) {
		write(smsSaid(false, "A choice is already open (" + last_choice() + "), and the game"
			+ " answers with that rather than the bank. Answer it, then press Refresh."));
		return;
	}

	familiar was = my_familiar();
	boolean swapped = false;
	if (was != $familiar[Chest Mimic]) {
		if (!use_familiar($familiar[Chest Mimic])) {
			write(smsSaid(false, "KoLmafia could not put the Chest Mimic out."));
			return;
		}
		swapped = true;
	}

	string page = visit_url("place.php?whichplace=town_right&action=townright_dna");

	// Out of the choice before anything else happens, and before any early
	// return below can leave it hanging: a choice left open is answered by the
	// next thing the browser does, which could be anything at all. Nothing but
	// the bank can be open here -- the guard above refused an already-open one.
	if (handling_choice()) visit_url("main.php");
	if (swapped) use_familiar(was);

	// The page has to actually be the bank, with a list on it. The spot being
	// closed answers with something else entirely, and parsing that would quietly
	// produce an empty bank and cache it as the truth -- but two of the bank's own
	// states write no list either, and those are the reader's familiar rather than
	// anything wrong with the page, so they are told apart and said plainly. See
	// smsBankState for which words mean which.
	string state = smsBankState(page);

	if (state == "tired") {
		write(smsSaid(false, "The bank says the mimic has laid all eleven of today's eggs, so"
			+ " it is not showing its list. Press Refresh again tomorrow."));
		return;
	}
	if (state == "needs") {
		// The number is this file's to add: the page says what it wants and never
		// says how close you are, and the mimic is out as this is read, so the
		// experience is the one the bank was looking at.
		write(smsSaid(false, "The bank shows its list to a mimic with 100 familiar experience"
			+ " to spend, and the Chest Mimic has " + $familiar[Chest Mimic].experience
			+ ". Fight with it out until it has 100, then press Refresh."));
		return;
	}
	if (state == "other") {
		write(smsSaid(false, "That did not come back as the DNA Bank's page."));
		return;
	}

	int [int] bank = smsParseBank(page);
	if (count(bank) == 0) {
		write(smsSaid(false, "The bank's page came back with no monsters in its extract list."));
		return;
	}

	// Only the extract list is written, and it is written as numbers: an id and a
	// count of samples. Nothing from the donate list -- which is the contents of
	// your own egg -- reaches this file, and no monster's name is in it either.
	if (!buffer_to_file(smsBankFileText(bank).to_buffer(), "data/" + SMS_BANK_FILE)) {
		write(smsSaid(false, "The bank was read, but KoLmafia could not write the cache."));
		return;
	}

	int ready = 0;
	foreach id, need in bank {
		if (need == 0) ready = ready + 1;
	}
	write(smsSaid(true, "The bank carries " + count(bank) + " monsters, " + ready
		+ " of them ready to extract."));
}
