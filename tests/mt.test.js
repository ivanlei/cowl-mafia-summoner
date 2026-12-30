// tests/mt.test.js -- the take- tick rule, the heist arithmetic, and the tokens that have to be
// spelt the same way in three files.
//
// Run: node tests/mt.test.js   (.github/check.py runs it too)
//
// The parts needing a browser are not here. What is here is what would be wrong in front of a
// reader without anyone noticing: a tick rule that is the opposite of the sibling page's, a
// chance that two flags opt out of, and a page whose rows name a doubt the script never looks
// for -- which would hide a whole category in silence.

const assert = require('assert');
const fs = require('fs');
const path = require('path');

const mt = require('../relay/mt.js');
const sms = require('../relay/sms.js');
const here = path.join(__dirname, '..');
const read = (f) => fs.readFileSync(path.join(here, f), 'utf8');

let failed = 0;
function check(ok, what) {
	console.log((ok ? 'ok   ' : 'FAIL ') + what);
	if (!ok) failed++;
}

// --- the take- ticks are ANDed, and that is the whole point ---------------------------------

// A row with nothing to doubt is always shown, whatever is ticked. Most of the page is this row.
check(mt.allowed('', {}) === true, 'a row resting on no doubt shows with every tick off');
check(mt.allowed('', { 'hr-fixed': true }) === true, 'and with ticks on');

check(mt.allowed('hr-fixed', { 'hr-fixed': true }) === true,
	'one doubt, its tick on: shown');
check(mt.allowed('hr-fixed', {}) === false, 'one doubt, its tick off: hidden');
check(mt.allowed('hr-fixed', { 'hr-quest': true }) === false,
	'a different tick does not stand in for it');

// The case the separate attribute exists for. Under the sibling page's rule -- any tick within a
// group -- a quest item that is also pickpocket-only would appear as soon as EITHER tick went
// on, which is the page claiming a cat can take it on half the evidence the reader asked for.
check(mt.allowed('hr-quest hr-pp', { 'hr-quest': true, 'hr-pp': true }) === true,
	'two doubts, both ticks on: shown');
check(mt.allowed('hr-quest hr-pp', { 'hr-quest': true }) === false,
	'two doubts, one tick on: hidden -- an AND, not the filter box\u2019s OR');
check(mt.allowed('hr-quest hr-pp', { 'hr-pp': true }) === false,
	'and hidden the other way round too');

// A doubt the script has never heard of hides the row rather than showing it. The page and the
// ticks are checked against each other below; this is what happens if that check ever stops
// being true, and hiding a row is the failure a reader can see.
check(mt.allowed('hr-invented', { 'hr-fixed': true }) === false,
	'an unknown doubt hides its row rather than passing');

// --- the chance of one drop landing on one kill ----------------------------------------------

check(mt.heistChance('', 10, 0) === 0.1, 'an ordinary 10% drop at +0% item is 0.1');
check(mt.heistChance('', 10, 100) === 0.2, 'and 0.2 at +100%');
check(mt.heistChance('', 60, 200) === 1, 'a chance cannot pass 100%');
check(mt.heistChance('', 0, 500) === null,
	'a rate of 0 is unmeasured, not a chance of nothing');
check(mt.heistChance('', 10, -100) === 0,
	'+item cannot take a chance below nothing');

// The two flags that part company with the sibling page, and the reason this module exists.
check(mt.heistChance('f', 0.1, 1000) === 0.001,
	'a fixed-rate drop ignores +item, the same as next door');
check(mt.heistChance('p', 25, 1000) === 0.25,
	'a pickpocket-only drop ignores +item too, because +pickpocket is what moves it');
// Next door the same drop is null: you never get one by killing the thing, so it is no part of
// what a batch of kills is worth. Here it is a fight a heist saves you, so it counts.
check(sms.dropChance('p', 25, 0) === null,
	'and the sibling page still answers null for it, on its own question');

// --- what a heist saves you --------------------------------------------------------------

check(mt.turnsSaved(0.1, 1) === 10, 'a 10% drop takes ten fights');
check(mt.turnsSaved(0.001, 1) === 1000, 'a 0.1% drop takes a thousand');
// The count belongs on the farming side of the comparison and nowhere else: one heist is one
// item, whatever a kill would have handed over.
// Within a tolerance, because 0.1 * 3 is not 0.3 in binary and the page never shows the
// difference: savedText rounds it to 3.3 either way.
check(Math.abs(mt.turnsSaved(0.1, 3) - 10 / 3) < 1e-9,
	'a kill giving three of it takes a third as many fights');
check(mt.turnsSaved(0.1, 0) === 10, 'a count of 0 reads as the ordinary one');

// --- the ranking ---------------------------------------------------------------------------

// Rare and expensive beats expensive and common, which is the whole claim the column makes.
const commonAndRich = mt.worthStealing(1000000, 1, 1);
const rareAndRich = mt.worthStealing(1000000, 0.001, 1);
check(rareAndRich > commonAndRich,
	'a million-Meat 0.1% drop outranks a million-Meat certainty');
const rareAndPoor = mt.worthStealing(10, 0.001, 1);
check(rareAndRich > rareAndPoor, 'and a rich rarity outranks a poor one');
check(commonAndRich > rareAndPoor,
	'a certainty worth a million still outranks a rarity worth ten');

// Both of the ways a row can have nothing to say come out 0, so they sort to the bottom rather
// than above everything on a comparison against undefined.
check(mt.worthStealing(1000000, null, 1) === 0, 'an unmeasured rate ranks 0');
check(mt.worthStealing(0, 0.001, 1) === 0, 'and so does a drop worth no Meat');

check(mt.savedText(null) === '', 'no count, no words');
check(mt.savedText(3.5) === '3.5', 'under ten fights keeps its half');
check(mt.savedText(3) === '3', 'and does not grow a pointless .0');
check(mt.savedText(1000) === '1,000', 'a thousand fights is grouped and whole');

// --- will the thing you stole actually sell ----------------------------------------------------

// The denominator is what this is here for. Next door the question is whether a farming
// session's worth will sell, so the comparison is the likely count over those kills; a heist
// hands you exactly one of the item, so here it is the heists you would spend. Marking the wrong
// half of the panel green is not something anybody can see by looking.
check(mt.sellsEnough(9, 3) === 'yes', 'nine sold covers three heists');
check(mt.sellsEnough(0, 3) === 'no', 'nothing sold covers nothing');
// The same figure, two answers, because the number you are trying to sell changed.
check(mt.sellsEnough(3, 1) === 'yes' && mt.sellsEnough(3, 40) === 'no',
	'three sold is plenty for one heist and nothing for forty');

// Nobody counted is not nobody bought: Irrat's file has no row for the item at all, and 0 is a
// real and common answer meaning it is listed and nothing moved.
check(mt.sellsEnough(null, 3) === 'untold', 'an item Irrat has never listed says untold');
check(mt.sellsEnough(undefined, 3) === 'untold', 'and so does one whose field is absent');
check(mt.sellsEnough(0, 3) !== 'untold', 'while nothing sold is an answer, not a gap');

// No heists, nothing to sell, nothing to judge the figure against -- and no colour either way,
// rather than a verdict the reader did not ask for.
check(mt.sellsEnough(0, 0) === '', 'with no heists there is no verdict');
check(mt.sellsEnough(500, 0) === '', 'however well it sells');

// The two fields the cells read, written by the page only where Irrat has a row for the item.
const mtPage = read('relay/relay_Meowster_Thief.ash');
check(mtPage.indexOf('\\"sv\\":') > 0 && mtPage.indexOf('\\"sl\\":') > 0,
	'the page writes the weekly sales and the last price');
check(read('relay/mt.js').indexOf('smsPure.dropLiquid(') > 0,
	'and the bar is the sibling page\u2019s own, not a second one');

// --- the description is drawn here, not handed to a window ------------------------------------

const script = read('relay/mt.js');
// The box itself is smsPure's file, shared with the sibling page and pinned in sms.test.js.
// What belongs to THIS page is the two ends of it: pictures marked for the shared handler, and
// the panel handed over so that handler can reach them. A picture with no .sms-desc is a
// picture that silently does nothing, which is exactly the failure a reader cannot report.
check(script.indexOf("class=\"sms-desc\" data-desc=") > 0,
	'the panel marks its item pictures for the shared description');
check(script.indexOf('smsDescribe.wire(modalBody)') > 0,
	'and hands over the element it rewrites');
// Escape with a description up is the description going away, not the panel behind it.
check(script.indexOf('smsDescribe.showing()') > 0, 'Escape takes one layer at a time');
check(script.indexOf('window.open(') < 0, 'no description is handed to a browser window');

// --- the three files have to spell a token the same way ---------------------------------------

// The trap this is here for: the page writes hr-fixed on a row, the tick carries
// data-field="fixed", and the script joins the two with a prefix. Any one of the three renamed
// on its own hides every row of that category without a word anywhere.
const page = read('relay/relay_Meowster_Thief.ash');
const data = read('relay/mt_data.ash');
const prefs = read('relay/mt_prefs.ash');
const DOUBTS = ['fixed', 'pp', 'quest', 'nopp', 'ultrarare'];
DOUBTS.forEach(function (name) {
	check(data.indexOf('"hr-' + name + '"') > 0 || data.indexOf(' hr-' + name) > 0,
		'mtDoubts can write hr-' + name);
	check(page.indexOf('"hr-' + name + '"') > 0,
		'the page counts and names hr-' + name);
});

// Every tick the page draws, read out of the page rather than listed here: listing them would
// make this test agree with whatever the page says instead of checking it. mt.js's ticked()
// joins "hr-" to a tick's data-field, so the field has to be the token's own tail -- and the
// ultra-rare tick shipped for about an hour as data-field="ur" against rows carrying
// hr-ultrarare, which hid all fourteen of them with no error anywhere.
const TICKS = [];
const tickRe = /mtTakeTick\(out, "mt-take-([a-z]+)", "([a-z]+)"/g;
let hit;
while ((hit = tickRe.exec(page)) !== null) TICKS.push({ id: hit[1], field: hit[2] });
check(TICKS.length === DOUBTS.length,
	'the page draws one tick per doubt, got ' + TICKS.length);
TICKS.forEach(function (tick) {
	check(tick.id === tick.field,
		'the ' + tick.field + ' tick names its element after its field');
	check(DOUBTS.indexOf(tick.field) >= 0,
		'hr-' + tick.field + ' is a doubt a row can carry');
	// The join mt.js makes, against the token mtDoubts writes.
	check(data.indexOf('" hr-' + tick.field + '"') > 0,
		'mtDoubts writes the token the ' + tick.field + ' tick asks for');
	check(prefs.indexOf('"' + tick.field + '"') > 0,
		'mt_prefs.ash reads the ' + tick.field + ' field');
});

// A conditional drop is not a doubt and not a tick: it is never a row at all (settled
// 2026-12-30). The three files are checked for the token rather than just left without it,
// because the tick that was here read "off" by default and a half-removed one would look
// exactly like a tick nobody had ticked.
[['mt_data.ash', data], ['relay_Meowster_Thief.ash', page], ['mt_prefs.ash', prefs]]
	.forEach(function (pair) {
		check(pair[1].indexOf('hr-cond') < 0 && pair[1].indexOf('MT_PREF_COND') < 0,
			pair[0] + ' carries no conditional tick');
	});

// Every other field the script posts is a field the endpoint reads by name. A field read nowhere
// is a control that silently forgets itself between visits.
['ticks', 'item', 'heists', 'source', 'head', 'filters', 'drops'].forEach(
	function (field) {
		check(prefs.indexOf('"' + field + '"') > 0,
			'mt_prefs.ash reads the ' + field + ' field');
	});

// The page and the endpoint have to agree on every preference name too, and the endpoint takes
// none of them from the request -- which is the thing that keeps a relay script from being a
// way to write any preference at all.
check(prefs.indexOf('f["pref"]') < 0 && prefs.indexOf('get_property(f[') < 0
	&& prefs.indexOf('set_property(f[') < 0,
	'no preference name in mt_prefs.ash comes out of the request');

// The script asks for the two prices through the sibling's own function, so "KoLmafia prices"
// cannot come to mean one thing on one page and something else on the other.
check(read('relay/mt.js').indexOf('smsPure.priceAt(') > 0,
	'the rows price a drop through smsPure.priceAt');

console.log(failed === 0 ? 'all checks passed' : failed + ' check(s) FAILED');
process.exit(failed === 0 ? 0 : 1);
