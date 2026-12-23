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

const page = read('relay/relay_Moods_New.ash');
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
const sent = (js.match(/what: '([a-z]+)'/g) || []).map((s) => s.slice(8, -1));
check(sent.length === 4, 'the script sends exactly those four and no fifth');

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
check(js.indexOf("'Remove', 'mds-ask-go'") > 0, 'the word that acts says the act, and is painted as a loss');
check(css.indexOf('.mds-ask-go {') > 0, 'which the stylesheet paints');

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
check(doer.indexOf('get_property("currentMood") != name') > 0,
	'a switch is checked, since `mood <name>` does not fail on a name it will not take');
check((doer.match(/get_property\("currentMood"\) != was/g) || []).length >= 2,
	'and the mood is put back and checked on every path that moved it');
check(/int want = count\(before\) - 1;/.test(doer),
	'a remove checks the mood holds one fewer trigger afterwards');
check(doer.indexOf('inherited contains line') > 0,
	'and puts back only the triggers the mood owns, not a parent\u2019s');
check(doer.indexOf('contains_text(",")') > 0,
	'an effect whose name holds a comma is refused, since the command splits on commas');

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

	// A class earns its place by being DRAWN or by being a HOOK the script goes looking for.
	// One that is neither is dead markup, and this found three of them the first time it ran:
	// a row class left over from before the fold shape was shared, a state nothing styled, and
	// a body class whose padding had moved to the page's own rule.
	[...written].forEach(function (c) {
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
check(js.indexOf('_prefs.ash') < 0 && page.indexOf('set_property') < 0,
	'and neither the page nor its script writes one');

console.log(failed === 0 ? 'all checks passed' : failed + ' check(s) FAILED');
process.exit(failed === 0 ? 0 : 1);
