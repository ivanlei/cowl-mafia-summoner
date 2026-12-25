#!/usr/bin/env node
// tests/syn.test.js -- Sweet Synthesis: what pairs with what, and the contract between the page
// and its script.
//
//     node tests/syn.test.js
//
// WHAT IS WORTH PINNING, and it is not the page's looks:
//
//  * THE RESIDUE ARITHMETIC. Which effect a pair makes is (idA + idB) % 5 and a tier from the two
//    candy types. Get it wrong and the page offers pairs that make something else -- and a wrong
//    pair costs a spleen and two candies to discover, which is the most expensive kind of mistake
//    this page can make. syn_rows.test.ash checks the same thing from the other end, against
//    KoLmafia's own sweet_synthesis_result(); this half covers the cases a real account may hold
//    no pair for.
//  * THAT THE SAME CANDY TWICE NEEDS TWO PIECES. A real pairing, reachable no other way for
//    several effects, and the one count check that is easy to write as ">= 1" twice.
//  * THAT THE SORT TOKEN SURVIVES THE PREFERENCE. The page writes it, sms_prefs.ash checks it
//    against a shape before storing it, and a token the checker refuses is stored as nothing --
//    so the page would forget its sort with no error anywhere to explain it. The regex is read
//    out of the ASH rather than copied here, so the two cannot drift.
//  * THE CONTRACT BETWEEN THE TWO FILES. The script reads elements the page writes, and nothing
//    tells it when one is renamed.

'use strict';

const fs = require('fs');
const path = require('path');

const synPure = require('../relay/syn.js');

let failed = 0;
function check(ok, what) {
	if (ok) {
		console.log('  ok   ' + what);
		return;
	}
	failed += 1;
	console.error('  FAIL ' + what);
}

const read = name => fs.readFileSync(path.join(__dirname, '..', name), 'utf8');
const page = read('relay/relay_Sweet_Synthesis.ash');
const js = read('relay/syn.js');
const data = read('relay/syn_data.ash');
const doer = read('relay/syn_do.ash');
const prefs = read('relay/sms_prefs.ash');
const smsData = read('relay/sms_data.ash');
const css = read('relay/sms.css');

console.log('syn:');

// --- the tier, from the two kinds -----------------------------------------------------------

const simple = (id, held) => ({id: id, type: 'simple', held: held === undefined ? 1 : held});
const complex = (id, held) => ({id: id, type: 'complex', held: held === undefined ? 1 : held});

check(synPure.tierOf(simple(1), simple(2)) === 1, 'two simple candies are tier 1');
check(synPure.tierOf(complex(1), complex(2)) === 3, 'two complex candies are tier 3');
check(synPure.tierOf(simple(1), complex(2)) === 2, 'one of each is tier 2');
// BOTH WAYS ROUND, because a tier that depended on which slot a candy was in would make the
// two tables disagree about what they could reach.
check(synPure.tierOf(complex(1), simple(2)) === 2, 'and still tier 2 the other way round');

// --- which of the tier's five --------------------------------------------------------------

const eff = (tier, mod) => ({name: 'tier' + tier + 'mod' + mod, tier: tier, mod: mod});

check(synPure.makes(simple(10), simple(15), eff(1, 0)),
	'10 + 15 is 25, which is 0 mod 5, so it makes the tier-1 effect at 0');
check(!synPure.makes(simple(10), simple(15), eff(1, 1)),
	'and not the one at 1');
check(!synPure.makes(simple(10), simple(16), eff(1, 0)),
	'while 10 + 16 is 26, which is not');
// THE TIER AND THE MODULUS BOTH HAVE TO HOLD. A pair with the right residue but the wrong kinds
// makes a different effect entirely, which is exactly the mistake that costs a spleen.
check(!synPure.makes(simple(10), complex(15), eff(1, 0)),
	'the right residue with the wrong kinds makes something else');
check(synPure.makes(simple(10), complex(15), eff(2, 0)),
	'namely the tier-2 effect at the same residue');

// --- two of the same candy -------------------------------------------------------------------

check(synPure.enough(simple(4, 2), simple(4, 2)) === true,
	'the same candy twice is a pair when you hold two');
check(synPure.enough(simple(4, 1), simple(4, 1)) === false,
	'and is not when you hold one, however the count is written');
check(synPure.enough(simple(4, 1), simple(6, 1)) === true,
	'two different candies need one each');
check(synPure.enough(simple(4, 0), simple(6, 1)) === false, 'and none of either will not do');

// --- how many pairs an effect has --------------------------------------------------------------

{
	// Two simple candies, ids 10 and 15: 10+10=20, 10+15=25, 15+15=30 -- every one 0 mod 5.
	const held2 = [simple(10, 2), simple(15, 2)];
	const counts = synPure.pairCounts(held2, [eff(1, 0), eff(1, 1)]);
	// UNORDERED: a with b is the same cast as b with a, so three pairs and not four.
	check(counts.tier1mod0 === 3, 'two candies held twice over make three pairs, not four');
	check(counts.tier1mod1 === 0, 'and none at all for a residue nothing reaches');

	const held1 = [simple(10, 1), simple(15, 1)];
	const thin = synPure.pairCounts(held1, [eff(1, 0)]);
	// Holding one of each drops the two self-pairs and leaves the one real pair.
	check(thin.tier1mod0 === 1, 'holding one of each leaves only the pair that needs one of each');

	const none = synPure.pairCounts([], [eff(1, 0)]);
	check(none.tier1mod0 === 0, 'an empty hand reaches nothing');
	// Every effect gets a key even at zero, so the grid can say "none" rather than "undefined".
	check(Object.prototype.hasOwnProperty.call(none, 'tier1mod0'),
		'and every effect is still named in the answer');
}

// --- the tokens a candy answers to ------------------------------------------------------------

{
	const facets = synPure.facetsOf({type: 'simple', cats: {item: 3, init: 1}});
	check(facets.indexOf(' k-simple ') >= 0, 'a candy carries its kind as a tick token');
	check(facets.indexOf(' c-item ') >= 0, 'and one token per property its effect gives');
	check(facets.indexOf(' c-init ') >= 0, 'all of them, not just the first');
	// PADDED AT BOTH ENDS, so a test for " c-item " cannot match inside " c-items ".
	check(facets[0] === ' ' && facets[facets.length - 1] === ' ',
		'padded at both ends, so one token cannot match inside another');
	// HYPHENS, NOT DOTS. smsPure.groupOf takes the group from the word before the first dash, so
	// a dotted token would put every tick in one group and ticking two would ask for a candy that
	// was both.
	check(facets.indexOf('.') === -1, 'and spelt with hyphens, which is what groupOf reads');
	check(synPure.facetsOf({type: 'complex'}) === ' k-complex ',
		'a candy whose effect gives nothing still carries its kind');
}

// --- the sort token, and the preference that has to accept it ----------------------------------

check(synPure.sortToken('held', true) === 'held:desc', 'a column sorted downwards');
check(synPure.sortToken('candy', false) === 'candy:asc', 'and upwards');
check(synPure.sortToken('', true) === '', 'nothing sorted is no token at all');
check(synPure.sortToken('cat-item', true) === 'cat-item:desc', 'a property sort names the property');

{
	const read = synPure.readSortToken('cat-item:desc');
	check(read && read.cat === 'item' && read.descending === true, 'and reads back as what it was');
	const plain = synPure.readSortToken('price:asc');
	check(plain && plain.which === 'price' && plain.cat === null && plain.descending === false,
		'a column token reads back with no property');
	check(synPure.readSortToken('') === null, 'nothing reads back as nothing');
	check(synPure.readSortToken('rubbish') === null, 'and so does a token with no direction in it');
	check(synPure.readSortToken(':desc') === null, 'or one naming no column');
}

{
	// THE CROSS-FILE CHECK. smsCleanSort stores only what matches its pattern and silently stores
	// everything else as nothing, so a token this file writes that the pattern refuses would make
	// the page forget its sort with no error to explain it. The pattern is read OUT OF THE ASH so
	// the two cannot drift apart.
	const found = smsData.match(/create_matcher\("\^\(cat-\)\?\[a-z\]\+:\(asc\|desc\)\$"/);
	check(!!found, 'smsCleanSort still guards the sort preference with the pattern this expects');
	const guard = /^(cat-)?[a-z]+:(asc|desc)$/;
	const columns = ['candy', 'type', 'held', 'price'];
	const cats = ['item', 'meat', 'stats', 'init', 'ml', 'damage', 'res', 'hpmp', 'familiar',
		'exp', 'other', 'none'];
	let refused = [];
	columns.forEach(c => [true, false].forEach(d => {
		const token = synPure.sortToken(c, d);
		if (!guard.test(token)) refused.push(token);
	}));
	cats.forEach(c => [true, false].forEach(d => {
		const token = synPure.sortToken('cat-' + c, d);
		if (!guard.test(token)) refused.push(token);
	}));
	check(refused.length === 0,
		'every sort token the page can write survives that pattern, refused: ' + refused.join(' '));
}

// --- which way a column opens ------------------------------------------------------------------

check(synPure.opensDescending('held') === true, 'a number opens most-first');
check(synPure.opensDescending('price') === true, 'both of them');
check(synPure.opensDescending('candy') === false, 'a name opens A to Z');
check(synPure.opensDescending('type') === false, 'and so does the kind');

// --- the contract between the page and the script ------------------------------------------------

['syn', 'syn-spleen', 'syn-effects', 'syn-said', 'syn-head-a', 'syn-head-b', 'syn-rows-a',
	'syn-rows-b', 'syn-find', 'syn-data'].forEach(id => {
	check(page.indexOf("'" + id + "'") >= 0 || page.indexOf('"' + id + '"') >= 0,
		'the page writes #' + id);
	check(js.indexOf("'" + id + "'") >= 0, 'and the script reads it');
});

// ONE PARSE, NO FETCH. The page carries its own facts, so nothing is requested to draw it -- and
// a page that went back to fetching would be a round trip before the first row.
check(page.indexOf("type='application/json' id='syn-data'") >= 0,
	'the facts are in the page, in a json block');
check(js.indexOf("JSON.parse(document.getElementById('syn-data')") >= 0,
	'and the script parses that block rather than asking for them');
check(js.indexOf('syn_list') === -1, 'there is no list endpoint to ask');

// THE ONLY REQUESTS. A cast, and remembering a tick.
{
	const urls = (js.match(/fetch\(url/g) || []).length;
	check(urls === 2, 'the script makes exactly two kinds of request, found ' + urls);
	check(js.indexOf("'/syn_do.ash?pwd='") >= 0, 'one of them casts');
	check(js.indexOf("'/sms_prefs.ash?pwd='") >= 0, 'and one remembers');
}

// THE CASTING LIVES IN ONE NAMED FILE, which is what makes "this page can spend a spleen and
// destroy two candies" a sentence about syn_do.ash rather than about the relay folder.
// Read past the comments: all three files TALK about sweet_synthesis(), and the first draft of
// this check matched the prose in syn_data.ash's own header rather than a call.
const code = text => text.split('\n').filter(line => !/^\s*\/\//.test(line)).join('\n');
const casts = text => /sweet_synthesis\s*\(/.test(code(text).replace(/sweet_synthesis_result/g, ''));
check(casts(doer), 'syn_do.ash is the file that casts');
check(!casts(data), 'and syn_data.ash does not cast');
check(!casts(page), 'nor does the page');

// EVERYTHING THE PAGE ASSUMED IS RE-ASKED. The page worked its pairs out when it loaded, and a
// fight may have handed you a candy since.
check(doer.indexOf('my_spleen_use()') >= 0, 'the cast re-asks the spleen');
check(doer.indexOf('synHeld(a)') >= 0 && doer.indexOf('synHeld(b)') >= 0,
	'and both counts');
check(/smsPlain\(want\) != smsPlain\(got\.to_string\(\)\)/.test(doer),
	'and refuses a pair that no longer makes what the button said');
check(doer.indexOf('(a == b) ? 2 : 1') >= 0,
	'with the same candy twice needing two pieces');

// THE ASK BEFORE THE ACT. A cast cannot be taken back, so nothing reaches syn_do.ash without the
// box having been answered.
check(js.indexOf('window.smsAsk.show(') >= 0, 'a cast is asked about first');
check(js.indexOf('cast(a, b, button)') >= 0, 'and the cast is what the yes runs');
{
	// The acting word says what it does rather than "OK", and it is the page's own class.
	const ask = js.match(/smsAsk\.show\([\s\S]*?\], '([^']+)', '([^']+)'/);
	check(!!ask && ask[1] === 'Synthesize', 'the button says Synthesize, not OK');
	check(!!ask && ask[2] === 'sms-ask-go', 'in the colour a word that spends something is given');
	check(css.indexOf('.sms-ask-go') >= 0, 'which the stylesheet paints, once, for every page that asks');
}

// A LINK IN A ROW LEAVES THE PICK ALONE. The icon opens KoL's description and the name opens the
// wiki; before this, either one also toggled the row underneath it, so looking a candy up threw
// away the choice you had just made and emptied the other table.
check(js.indexOf("ev.target.closest('a')") >= 0,
	'a click that started on a link does not change which candy is picked');
// AND IT MUST NOT DO THAT BY STOPPING THE EVENT: smsDescribe is wired once on the whole page, so
// a stopPropagation on the icon would fix the pick by breaking the description box. The one in
// the file belongs to the Synthesize button, where nothing is delegated below it.
{
	// Counted as a CALL, so the comment in rowFor explaining why it does not do this is not
	// mistaken for a second one.
	const stops = (js.match(/stopPropagation\(/g) || []).length;
	check(stops === 1, 'exactly one click is stopped in the whole file, found ' + stops);
	const where = js.slice(0, js.indexOf('stopPropagation('));
	check(where.lastIndexOf('function actCell') > where.lastIndexOf('function rowFor'),
		'and it is the act button, not the row -- a stopped click would never reach smsDescribe');
}

// THE TICKS ARE THE BOXES. The server writes them already ticked from the preference, so a second
// copy of "what is on" in the script would be a second answer that has to be kept in step.
check(js.indexOf("root.querySelectorAll('.sms-f')") >= 0, 'the script reads the ticks off the boxes');
check(page.indexOf('smsFilterGroup(') >= 0 && page.indexOf('smsFilterGroupTokens(') >= 0,
	'and the page writes them with the shared filter writers');
check(page.indexOf('smsPickedTicks(get_property(SYN_PREF_TICKS))') >= 0,
	'ticked from the preference on the server, so the page never opens unfiltered and then jumps');

// THE TWO SETTINGS GO THROUGH NAMED FIELDS. sms_prefs.ash never takes a preference NAME from a
// request, because a relay script is reachable from any page open in the browser.
check(prefs.indexOf('f contains "synticks"') >= 0, 'the ticks have a field of their own');
check(prefs.indexOf('f contains "synsort"') >= 0, 'and so does the sort');
check(prefs.indexOf('smsCleanSort(f["synsort"])') >= 0, 'the sort is checked before it is stored');
check(prefs.indexOf('smsCleanTicks(f["synticks"])') >= 0, 'and so are the ticks');
check(prefs.indexOf('set_property(f[') === -1, 'and no preference is named by the request');

// --- what the rows say ----------------------------------------------------------------------

// NOT smsEffectBoxes, which says only what the effect gives -- a candy that is food would then say
// nothing at all about being food, which is half of what spending it costs you.
check(data.indexOf('smsBoxesFor(it)') >= 0, "a row carries everything the candy costs");
check(data.indexOf('smsEffectBoxes(it)') === -1, 'rather than only what its effect gives');
check(data.indexOf('smsQualityClass(it)') >= 0, 'and the quality its name wears');

// THE PRICE SAYS WHICH QUESTION IT IS ANSWERING. Irrat's file estimates what an item is WORTH;
// KoLmafia's recorded figure is what somebody was last seen ASKING for one. A row showing only a
// number lets a reader take the second for the first.
check(data.indexOf('smsItemPrices()') >= 0, "the row reaches for Irrat's prices");
check(/smsItemPrice \[int\] feed = smsItemPrices\(\);/.test(data),
	'reading that file ONCE for the page, not once per candy');
check(data.indexOf('priceFrom') >= 0, 'and the row says which source its price came from');
check(js.indexOf("entry.priceFrom === 'mall'") >= 0, 'which the cell reads');
check(js.indexOf("under.push('last asked')") >= 0,
	"so a recorded asking price is labelled as one rather than passing for a valuation");
// AND NO SALES FIGURE. The column is about what spending a candy costs you, not about selling
// one. The row should not be carrying a number it does not print, either -- this is 89 rows.
check(js.indexOf('/wk') === -1, 'the price cell prints no weekly sales figure');
check(data.indexOf('sold') === -1, 'and the data does not carry one to print');

// The name is linked to the wiki the way every other table here links one.
check(js.indexOf("a.className = 'sms-wiki'") >= 0, 'the name is a wiki link');
check(js.indexOf("a.setAttribute('referrerpolicy', 'no-referrer')") >= 0,
	'which tells the wiki nothing about where it came from');
check(js.indexOf("a.className = 'sms-desc'") >= 0, "and the icon opens KoL's own description");

// THE SHARED RUN STYLE, the same as every other page's. Left to inherit, this run came out
// 16px and the effect an item grants was drawn at exactly the size and colour of the candy
// name above it -- two names, one hierarchy, no way to tell which was which.
check(read('relay/syn.js').indexOf("el('div', 'sms-mods syn-mods')") >= 0,
	"a candy's modifiers ride the shared .sms-mods run");

if (failed === 0) {
	console.log('syn: all checks passed');
} else {
	console.error('syn: ' + failed + ' FAILED');
	process.exit(1);
}
