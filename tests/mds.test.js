// tests/mds.test.js -- the tokens the Moods page, its script and its endpoint have to spell the
// same way.
//
// Run: node tests/mds.test.js   (.github/check.py runs it too)
//
// None of this needs a browser, and none of it is about what the script DOES. It is about the
// names three files have to agree on, every one of which breaks in silence when they drift. On
// this page the silence is worse than most: a verb the script sends and the endpoint does not
// know comes back "Don't know how to ..." at best, and a selector spelt two ways gives a button
// that is simply inert. Nothing throws, nothing is logged, and the page looks finished.
//
// The one check here that is not about names is the backup file, and it is the most important:
// the script TELLS YOU where the list was saved before a remove, and if that sentence and the
// endpoint ever disagree the page is lying about where your data went.

const fs = require('fs');
const path = require('path');

const here = path.join(__dirname, '..');
const read = (f) => fs.readFileSync(path.join(here, f), 'utf8');

const page = read('relay/relay_Moods.ash');
const lib = read('relay/mds_relay.ash');
const doer = read('relay/mds_do.ash');
const js = read('relay/mds.js');
const css = read('relay/sms.css');
const smsjs = read('relay/sms.js');

let failed = 0;
function check(ok, what) {
	console.log((ok ? 'ok   ' : 'FAIL ') + what);
	if (!ok) failed++;
}

// --- the page the script goes looking for ----------------------------------------------------

// The script does getElementById('mds') and returns silently if it is not there, so the whole
// page working or being completely dead rests on this one string.
check(/<div id='mds'/.test(page), 'the page is the element the script looks for');
check(js.indexOf("getElementById('mds')") > 0, 'and the script looks for that element');

// Every request carries the hash, and the endpoint refuses without it. Spelt two ways, every
// button answers "This page is out of date. Reload it." and reloading never helps.
check(/data-pwd='" \+ my_hash\(\)/.test(page), 'the page writes the password hash into the page');
check(js.indexOf("getAttribute('data-pwd')") > 0, 'the script reads it from there');
check(js.indexOf("'pwd=' + encodeURIComponent(pwd)") > 0, 'and sends it with every request');
check(/form_field\("pwd"\) != my_hash\(\)/.test(doer), 'and the endpoint refuses without it');

// --- the four verbs --------------------------------------------------------------------------

// THE CHECK MOST WORTH HAVING. The script names what it wants in a `what` field and the endpoint
// switches on it. A verb only one side knows is not an error anywhere: the endpoint falls through
// to "Don't know how to ...", which reaches the reader as a sentence about a word they never
// typed.
['add', 'remove', 'create', 'switch'].forEach((verb) => {
	check(js.indexOf("what: '" + verb + "'") > 0, 'the script sends what=' + verb);
	check(doer.indexOf('what == "' + verb + '"') > 0, 'and the endpoint knows ' + verb);
});

// And nothing else: a fifth verb in the script with no handler is the same silent failure.
//
// Comparing the NAMES, not just how many there are. The old check counted them and never
// looked at them, which hid an off-by-one in its own slice: it had been reading "dd", "emove",
// "reate" and "witch" for as long as it existed and passing, because four wrong names still
// count four. A check that cannot print what it saw cannot be wrong out loud.
//
// The DISTINCT verbs, not the number of places they are sent from. `switch` had two callers
// while the use button existed -- it sent one mood where a tick sends the whole combination --
// and counting call sites would have made the second look like a new verb. The button is gone
// and the verb is not, which is the case this spelling was always meant to survive.
const sent = [...new Set((js.match(/what: '([a-z]+)'/g) || []).map((s) => s.slice(7, -1)))].sort();
check(
	sent.join(',') === 'add,create,remove,switch',
	'the script sends exactly those four verbs and no fifth (sends: ' + sent.join(',') + ')'
);

// The fields each verb carries. A name the endpoint reads and the script never sends arrives as
// the empty string, which for `mood` means "No mood named." and for `type` means the remove
// quietly matches the wrong trigger.
['mood', 'effect', 'type', 'name'].forEach((field) => {
	check(doer.indexOf('form_field("' + field + '")') > 0, 'the endpoint reads ' + field);
	check(js.indexOf(field + ':') > 0, 'and the script sends ' + field);
});

// It posts to the file that exists, and posts rather than gets: the endpoint changes a mood.
check(js.indexOf("fetch('mds_do.ash'") > 0, 'the script posts to the endpoint by name');
check(fs.existsSync(path.join(here, 'relay/mds_do.ash')), 'and that endpoint is a file');
check(/method: 'POST'/.test(js), 'by POST, since every verb changes something');

// --- what the row writes onto its own buttons --------------------------------------------------

// The remove button carries the three things the endpoint needs to find one trigger. An attribute
// spelt one way in the ASH and another in the script reads back null, and the `|| ''` behind it
// turns that into nothing -- so the question comes up saying 'Remove "" from undefined'.
['mood', 'type', 'effect'].forEach((attr) => {
	check(page.indexOf('data-' + attr + '=\\"') > 0, 'the remove button writes data-' + attr);
	check(js.indexOf("getAttribute('data-" + attr + "')") > 0, 'and the script reads it');
});

// --- removing asks first ------------------------------------------------------------------------

// Removing one trigger is, in KoLmafia, clearing the mood and putting the rest back. It works and
// it is checked afterwards, but it is not a thing to do on a mis-tap.
//
// Comments stripped before looking for the dialog, because the files carry a note naming the very
// thing they warn about.
const code = (src) => src.replace(/\/\*[\s\S]*?\*\//g, '').replace(/^\s*\/\/.*$/gm, '');
check(js.indexOf('window.smsAsk.show(') > 0, 'the remove button asks through the shared box');
check(code(js).indexOf('window.confirm') < 0, 'and not through a browser dialog, which is dead here');
check(/window\.smsAsk = \{/.test(smsjs), 'and that box is there to ask with');
check(js.indexOf("'Remove', 'sms-ask-go'") > 0, 'the word that acts says the act, and is painted as a loss');
check(css.indexOf('.sms-ask-go {') > 0, 'which the stylesheet paints, once, for every page that asks');

// The other three verbs do NOT ask. Switching, adding and creating are all reversible from this
// same page, and a question on each would train the reader to dismiss the one that matters.
check((js.match(/window\.smsAsk\.show\(/g) || []).length === 1,
	'and it is the only button on the page that asks');

// --- the backup the question promises -----------------------------------------------------------

// THE PAGE MUST NOT LIE ABOUT WHERE YOUR DATA WENT. The question says the list was saved to a
// path, and the endpoint writes it to one. These drifting apart is a reader looking in the wrong
// place for the only copy of a mood they just cleared.
const backup = /string MDS_BACKUP = "([^"]+)"/.exec(doer);
check(!!backup, 'the endpoint names the file it writes the list to');
if (backup) {
	check(js.indexOf(backup[1]) > 0, 'and the question names that same file: ' + backup[1]);
	check(doer.indexOf('buffer_to_file(backup, MDS_BACKUP)') > 0, 'and actually writes it');
	// Before the clear, not after: after is a backup of the damage.
	check(doer.indexOf('buffer_to_file(backup, MDS_BACKUP)')
		< doer.indexOf('mdsRun("trigger clear")'), 'before the clear, not after it');
}

// --- the dangerous things the endpoint checks ----------------------------------------------------

// Each of these is a way a mood edit goes wrong quietly, and each is checked rather than assumed.
check(doer.indexOf('mdsSameMoods(get_property("currentMood"), name)') > 0,
	'a switch is checked, since `mood <name>` does not fail on a name it will not take');

// AND CHECKED BY MOODS, NOT BY STRING. The Swing window rewrites the preference's punctuation
// on its own -- setMood ends by selecting the combo item, whose listener sets the mood back
// from Mood.toString(), which joins a combination's parts with ", ". Comparing strings means
// racing that window: it raised the restore alarm over two spaces in a live client. Pinned in
// both places, because `== was` and `!= name` are exactly what a tidying hand would write back.
check(
	!/get_property\("currentMood"\) *[!=]= *(name|was)\b/.test(doer + lib),
	'and by which moods are current, never by comparing the setting as a string'
);
check(
	lib.indexOf('mdsSameMoods(get_property("currentMood"), was)') > 0,
	'the restore check compares moods too, for the same reason'
);
check((doer.match(/mdsSameMoods\(get_property\("currentMood"\), was\)/g) || []).length >= 2,
	'and the mood is put back and checked on every path that moved it');
check(/int want = count\(before\) - 1;/.test(doer),
	'a remove checks the mood holds one fewer trigger afterwards');
check(doer.indexOf('inherited contains line') > 0,
	'and puts back only the triggers the mood owns, not a parent\u2019s');
check(doer.indexOf('contains_text(",")') > 0,
	'an effect whose name holds a comma is refused, since the command splits on commas');

// --- the page is divided the way every page here is ---------------------------------------------

// KoL's own blue-barred box, and the page's name on the first bar. This page drew its name as an
// <h1> of its own above a flat list, which is the one thing these pages are not allowed to do:
// the bar IS how the game separates one part of a page from the next, and a page that invents a
// heading instead does not look like the game it is part of.
//
// THE FIRST BOX ASKS FOR THE HEADING AND THE SECOND DOES NOT. A <summary> may hold one heading
// element, and a page whose every bar is an h1 is a page with no heading at all.
check(/smsBoxStart\(out, "mds-head", "Moods", true, true\)/.test(page),
	'the page\u2019s name is the bar of its first box, as that box\u2019s heading');
check((page.match(/smsBoxStart\(out, "mds-[a-z-]+", "[^"]+", true, true\)/g) || []).length === 1,
	'and it is the only bar that asks to be one');
check(page.indexOf('<h1') < 0,
	'so the page writes no heading of its own beside that bar');
check((page.match(/smsBoxStart\(/g) || []).length === (page.match(/smsBoxEnd\(/g) || []).length,
	'every box the page opens is closed');

// --- every class the page writes is one the stylesheet draws ----------------------------------------

// The same failure the sms-fold family has: a class renamed on one side still parses, passes
// everything else, and shows up only as a page that has quietly lost its shape.
//
// Classes the script sets at runtime (the state classes on the answer line) are included, since
// those are the ones nobody sees until something goes wrong -- which is the moment they are read.
(function () {
	const drawn = new Set((css.match(/\.mds-[a-z-]+/g) || []).map((s) => s.slice(1)));
	const written = new Set();
	[page, js].forEach(function (src) {
		(src.match(/['"][^'"]*mds-[a-z-][^'"]*['"]/g) || []).forEach(function (lit) {
			lit.slice(1, -1).split(/\s+/).forEach(function (c) {
				if (/^mds-[a-z-]+$/.test(c)) written.add(c);
			});
		});
	});
	check(drawn.size > 0 && written.size > 0, 'the page writes mds- classes and the stylesheet draws them');

	// A BOX'S ID IS NOT A CLASS. smsBoxStart takes the id of the <details> it writes, and the
	// ids on this page are spelled the way every page here spells one -- mds-head, mds-list --
	// so a sweep of string literals cannot tell them from class names by looking at them. They
	// are read off the calls that write them rather than listed here, so that a third box is
	// not also a test to edit; and they are still required to BE box ids, which is what the
	// match asserts, rather than quietly excused by name.
	const boxIds = new Set((page.match(/smsBoxStart\(out, "mds-[a-z-]+"/g) || [])
		.map((call) => call.match(/"(mds-[a-z-]+)"/)[1]));
	check(boxIds.size === 2, 'the page divides itself into two of the project\u2019s boxes');

	// A class earns its place by being DRAWN or by being a HOOK the script goes looking for.
	// One that is neither is dead markup, and this found three of them the first time it ran:
	// a row class left over from before the fold shape was shared, a state nothing styled, and
	// a body class whose padding had moved to the page's own rule.
	[...written].forEach(function (c) {
		if (boxIds.has(c)) return;
		const hook = js.indexOf("'." + c + "'") > 0 || js.indexOf("closest('." + c + "')") > 0
			|| js.indexOf('.' + c + '[') > 0;
		check(drawn.has(c) || hook,
			'the page writes ' + c + ', and ' + (hook ? 'the script looks for it' : 'the stylesheet draws it'));
	});
	[...drawn].forEach(function (c) {
		check(written.has(c), 'the stylesheet draws ' + c + ', and the page writes it');
	});
}());

// --- the page is drawn by the library, not by a second copy of it -------------------------------

// The page asks mds_relay.ash the questions and draws the answers. A page that worked any of this
// out again could disagree with the endpoint about what a trigger is, which is how a remove
// targets the wrong row.
['mdsReadAll', 'mdsRestored', 'mdsCastable', 'mdsEffects', 'mdsHas'].forEach((fn) => {
	check(page.indexOf(fn + '(') > 0, 'the page asks ' + fn);
	check(lib.indexOf(fn + '(') > 0, 'and the library answers it');
});
check(doer.indexOf('mdsParse(line)') > 0, 'and the endpoint reads a trigger the same way the page does');

// The reading moved a real setting, and the page says so when it did not move back.
check(page.indexOf('mds-alarm') > 0, 'the page can say the current mood did not come back');
check(page.indexOf('if (!restored)') > 0, 'and only says it when that happened');

// --- the README says what the code does -----------------------------------------------------

// A README cannot be run, so what it claims is only checked if something checks it. The backup
// path is now written in THREE places -- the endpoint that creates it, the question that
// promises it, and the README that tells you where to look -- and the README is the one a reader
// consults when the mood they just cleared is gone.
const readme = read('README.md');
if (backup) {
	check(readme.indexOf(backup[1]) > 0, 'the README names the backup file the endpoint writes');
}
check(/## Moods/.test(readme), 'the README has a section for the page');
check(readme.indexOf('mds_relay.test.ash') > 0 && readme.indexOf('tests/mds.test.js') > 0,
	'and says how to run both of its suites');

// It claims the page keeps no preferences. That is a claim about the code, and the code is what
// settles it: a page that grew one and left the README saying otherwise would be telling a
// reader their folds are not remembered while quietly writing a setting.
check(/keeps \*\*no preferences of its own\*\*/.test(readme), 'the README claims no preferences');

// The README describes combinations, and describes the one rule a reader could not guess and
// could plausibly "fix" later. A section that said the page joins with ", " would be an
// instruction to reintroduce the repeat-count bug.
check(/Several moods at once/.test(readme), 'the README covers combinations');
check(
	/bare comma and \*\*no space\*\*/.test(readme),
	'and says the join carries no space, with the reason'
);
check(/apathetic/.test(readme), 'and what unticking everything does');
check(js.indexOf('_prefs.ash') < 0 && page.indexOf('set_property') < 0,
	'and neither the page nor its script writes one');

// --- several moods at once -----------------------------------------------------------------

// THE JOIN CHARACTER, WHICH TWO FILES HAVE TO AGREE ABOUT.
//
// A combination is one mood name with commas in it, built in the script and taken apart by
// KoLmafia. mdsJoin in the library documents why there is no space after the comma --
// MoodCommand reads the text after the last space as a repeat count when it is numeric, so a
// mood named "3" at the end of a combination would be dropped and the rest cast three times.
// The script builds the string that actually gets sent, so the rule has to hold THERE, and
// nothing about the library's copy would catch it drifting.
check(js.indexOf(".join(',')") > 0, 'the script joins ticked moods with a bare comma');
check(js.indexOf(".join(', ')") < 0, 'and never with a comma and a space');
check(/b\.append\(",'"'"'\)/.test(lib) || lib.indexOf('b.append(",");') > 0,
	'and the library joins the same way');
check(lib.indexOf('b.append(", ");') < 0, 'with no space on its side either');

// Nothing ticked is a real state and has a real answer. An empty name is NOT that answer:
// `mood ` with nothing after it is MoodCommand's own `list` subcommand, so it switches
// nothing and the page would report a change that never happened.
check(js.indexOf("'apathetic'") > 0, 'nothing ticked sends apathetic, KoLmafia\'s do-nothing mood');
check(
	/wanted\.length \? wanted\.join\(','\) : 'apathetic'/.test(js),
	'and the empty list is the only thing that sends it'
);

// A tick sends what EVERY box says, not what one box did -- there is no command to add a mood
// to a running combination, only one that names the whole set.
check(
	js.indexOf("page.querySelectorAll('.mds-tick')") > 0,
	'a tick reads every box before it sends anything'
);

// The ticks are derived from currentMood and stored nowhere. If the page ever kept its own
// idea of which moods are on, it could disagree with KoLmafia about what is being cast --
// which is the one thing a page about moods must never do.
check(/mdsParents\(was\)/.test(page), 'the page works the ticks out from currentMood');
check(
	page.indexOf("checked") > 0 && page.indexOf('ticked contains m.name') > 0,
	'and ticks a row only when that mood is one of its parts'
);

// THE NAMELESS MOOD IS THE COMBINATION, so it is skipped only when there is a combination for
// it to be. A nameless mood with no combination current is something else and keeps its row.
// An empty name is always mafia's composite: one cannot be created (`mood ` is the `list`
// subcommand) and one is never written to the file (toSettingString returns "" for it), so
// the only way into get_moods() is setMood adding the composite -- which mafia then leaves
// there after you switch away. Skipping it only while a combination is current put the row
// back the moment you unticked down to one mood, which a live client found and this pins.
check(
	/if \(m\.name == ""\) continue;/.test(page),
	'the nameless row is skipped whether or not a combination is current'
);
check(
	!/m\.name == "" && compound/.test(page),
	'and not only while one is, which left it reappearing'
);

// --- one way to change the mood ---------------------------------------------------------------

// THE TICK IS THE ONLY CONTROL. A "use" button used to sit beside it sending this mood alone,
// which is the same `switch` verb -- so nothing here can catch its return by watching the
// endpoint. These watch the markup and the handler instead, which is where it lived.
//
// Fault-injected: putting either string back fails the matching check.
check(!/mds-switch/.test(page), 'no row carries a use button');
check(!/mds-switch/.test(js), 'and the script has no handler listening for one');
check(
	!/>use</.test(page),
	'and no button on the page is labelled "use", whatever class it carries'
);

// The marker for a mood that cannot be ticked goes IN the tick cell. In a column of its own it
// was a second thing to align; blank in the tick cell it would read as "not ticked", which is a
// different claim from "cannot be".
check(
	/mds-tickcell[\s\S]{0,400}?m\.readable[\s\S]{0,400}?else[\s\S]{0,200}?mds-dim/.test(page),
	'an unreadable mood shows its marker where its tick would be'
);

// --- the picker says each spell once ------------------------------------------------------------

// A skill whose effect shares its name rendered as "X -> X" for half the list. The arrow is kept
// only where the names differ, so the test is that the page CHOOSES rather than always joining.
check(
	/skName == efName \? skName : skName \+ " &rarr; " \+ efName/.test(page),
	'the picker drops the arrow where a skill and its effect share a name'
);
check(
	/string skName = smsAttr\(smsPlain\(/.test(page) && /string efName = smsAttr\(smsPlain\(/.test(page),
	'and escapes each name before joining, so the arrow entity survives'
);

// --- the spell picker is a box you can type at -------------------------------------------------

// Forty spells is a list you should not have to scroll. sms_combo.js converts every select on a
// page that loads it, so the page opts in by LOADING IT, in an order that matters: sms_combo.js
// wants sms_match.js's flattening, and both want to be in place before mds.js runs.
(function () {
	const order = [...page.matchAll(/smsScriptTag\("([a-z_]+\.js)"\)/g)].map((m) => m[1]);
	check(
		order.indexOf('sms_match.js') >= 0 && order.indexOf('sms_combo.js') > order.indexOf('sms_match.js'),
		'the page loads sms_match.js before sms_combo.js (loads: ' + order.join(', ') + ')'
	);
	check(
		order.indexOf('mds.js') > order.indexOf('sms_combo.js'),
		'and both before mds.js'
	);
})();

// The row is wider than the shared max-width, which exists to keep a list on screen and would
// otherwise hand back exactly what filling the row won.
(function () {
	const css = read('relay/sms.css').replace(/\/\*[\s\S]*?\*\//g, '');
	check(
		/\.mds-add \.smscombo-box,\s*\.mds-add \.smscombo-list \{[^}]*max-width: none;/.test(css),
		'the combo on a mood row is not held to the shared maximum width'
	);
})();

// Its own wording. The shared default is "type to find an item", which this list has none of.
check(
	/data-sms-ask='type to find a spell'/.test(page),
	'and the box says what this list holds'
);

// --- the page goes dead while it is working -------------------------------------------------

// post() has always refused to send while a request is out, but it used to refuse silently.
// That is fine for a button and wrong for a checkbox: the browser draws the tick before this
// code runs, so a swallowed tick looks like it took and is then undone by the reload. The
// controls have to say so.
check(js.indexOf('function freeze(') > 0, 'the script can disable every control at once');
check(/freeze\(true\)/.test(js), 'and does so when a request goes out');
check(
	(js.match(/freeze\(false\)/g) || []).length === 2,
	'and hands them back on both failure paths, and only those'
);
check(
	js.indexOf("querySelectorAll('input, button, select')") > 0,
	'the freeze covers the ticks, the buttons and the pickers'
);

// A tick inside a <summary> would open or close the row as well. The listener has to be in the
// CAPTURE phase: on the way back up the summary has already acted, and preventDefault would
// untick the box it was meant to protect.
check(
	/\}, true\);/.test(js),
	'the tick-vs-fold guard listens in the capture phase'
);

console.log(failed === 0 ? 'all checks passed' : failed + ' check(s) FAILED');
process.exit(failed === 0 ? 0 : 1);
