// tests/sms.test.js -- the filter rule, the mimic ordering, and the agreement between the two
// files that have to spell a filter token the same way.
//
// Run: node tests/sms.test.js   (.github/check.py runs it too)
//
// The parts that need a browser are not here. What is here is the part that was wrong once and
// would have stayed wrong in front of anyone: the rule that decides which rows a set of ticks
// shows, and whether the tokens the page writes are the tokens the script groups.

const assert = require('assert');
const fs = require('fs');
const path = require('path');

const sms = require('../relay/sms.js');
const here = path.join(__dirname, '..');
const read = (f) => fs.readFileSync(path.join(here, f), 'utf8');

let failed = 0;
function check(ok, what) {
	console.log((ok ? 'ok   ' : 'FAIL ') + what);
	if (!ok) failed++;
}

// A row's data-f as the page sets it up: padded at both ends.
const row = (facets) => ' ' + facets + ' ';
// What wanted() builds from the ticks.
function picked() {
	const groups = {};
	Array.prototype.slice.call(arguments).forEach(function (value) {
		const g = sms.groupOf(value);
		if (!groups[g]) groups[g] = [];
		groups[g].push(value);
	});
	return groups;
}

// --- which group a tick belongs to ---------------------------------------------------------

check(sms.groupOf('zg-the-bat-hole') === 'zg', 'a place tick is in the zg group');
check(sms.groupOf('rt-fax') === 'rt' && sms.groupOf('rt-none') === 'rt',
	'every route tick is in ONE group, which is the bug this started as');
check(sms.groupOf('fl-nozone') === 'fl', 'a flag tick is in the fl group');
check(sms.groupOf('zg-the-sea') === 'zg', 'only the FIRST dash splits, so a slug keeps its own');

// --- the rule: any within a group, all across groups ----------------------------------------

const beanbat = row('rt-fax zg-the-bat-hole fl-drops');

check(sms.matches(beanbat, picked()), 'nothing ticked matches everything');
check(sms.matches(beanbat, picked('zg-the-bat-hole')), 'its own place matches');
check(!sms.matches(beanbat, picked('zg-the-sea')), 'another place does not');
check(sms.matches(beanbat, picked('zg-the-bat-hole', 'zg-the-sea')),
	'two ticks in one group are OR: either one is enough');
check(sms.matches(beanbat, picked('zg-the-bat-hole', 'rt-fax')),
	'two ticks in different groups are AND, and this row is both');
check(!sms.matches(beanbat, picked('zg-the-bat-hole', 'rt-mimic')),
	'AND across groups really excludes: in the Bat Hole, but no extraction');

// The whole reason the route tokens were renamed. Spelt as unrelated words they were a group
// each, so two together asked for a monster that could be faxed AND could not.
const onlyBank = row('rt-mimic zg-seaside-town');
check(sms.matches(beanbat, picked('rt-fax', 'rt-mimic'))
	&& sms.matches(onlyBank, picked('rt-fax', 'rt-mimic')),
	'ticking two routes shows rows with either, not rows with both');

// A wish is the third route and shares that group, so it ORs with the other two rather than
// narrowing them. The row below is one of the two dozen a wish alone reaches.
const wishOnly = row('rt-wish fl-retired');
check(sms.matches(wishOnly, picked('rt-wish')), 'a wish-only row matches the wish tick');
check(!sms.matches(wishOnly, picked('rt-fax')), 'and not the fax tick');
check(sms.matches(wishOnly, picked('rt-fax', 'rt-wish'))
	&& sms.matches(beanbat, picked('rt-fax', 'rt-wish')),
	'fax OR wish shows both kinds, which is the point of one group for three routes');
check(!sms.matches(wishOnly, picked('rt-wish', 'zg-the-bat-hole')),
	'and a place still narrows it, because that is a different group');

// The can't-fax/can't-wish/can't-mimic ticks are a group of their own for exactly that reason.
// Asked inside the rt- group, "wishable" and "no bot faxes it" would OR and answer with every
// row that is either; as two groups they AND and answer with the wishable rows no bot faxes,
// which is the question somebody ticking both is asking.
const wishNoFax = row('rt-wish nt-fax nt-mimic fl-retired');
check(sms.matches(wishNoFax, picked('rt-wish', 'nt-fax')),
	'wishable AND not faxable narrows to the rows that are both');
check(!sms.matches(beanbat, picked('rt-wish', 'nt-fax')),
	'and leaves out a row a bot can fax');
check(sms.matches(wishNoFax, picked('nt-fax', 'nt-mimic'))
	&& !sms.matches(wishNoFax, picked('nt-wish')),
	'the three negatives OR among themselves, like the three routes they answer');

// A token must match whole. Without the padding, " zg-the-sea " would be found inside
// " zg-the-sealed-tomb " and a filter would quietly show rows it was never asked for.
check(!sms.matches(row('zg-the-sealed-tomb'), picked('zg-the-sea')),
	'a token matches whole, not as the start of a longer one');

// --- the mimic column's order ---------------------------------------------------------------

const order = ['yes', '1 short', '87 short', 'no', '?'];
const sorted = order.slice().reverse().sort((a, b) => sms.mimicOrder(a) - sms.mimicOrder(b));
check(JSON.stringify(sorted) === JSON.stringify(order),
	'ready, then how far off, then not carried, then not known -- got ' + sorted.join(' < '));

// --- escaping ---------------------------------------------------------------------------------

check(sms.esc('a & b < c > d') === 'a &amp; b &lt; c &gt; d', 'the three that matter are escaped');
check(sms.esc('"Handyman" Jay Android').indexOf('<') < 0, 'a quoted name carries no markup');
check(sms.wikiHref('Camel’s Toe').indexOf('index.php?go=Go&search=') > 0,
	'the wiki link is a search, so a name we have slightly wrong still lands');
check(sms.wikiHref('a & b').indexOf('a%20%26%20b') > 0 || sms.wikiHref('a & b').indexOf('a+%26+b') > 0,
	'an ampersand in a name is encoded, not left to end the query');

// --- what a kill is worth ---------------------------------------------------------------------

check(sms.unpack('').length === 0, 'a row with no drops unpacks to nothing');
const one = sms.unpack(':25.00:100');
check(one.length === 1 && one[0].flag === '' && one[0].rate === 25 && one[0].price === 100,
	'an ordinary drop unpacks to flag, rate and price');
const two = sms.unpack('f:0.33:7180727|c:100.00:1001');
check(two.length === 2 && two[0].flag === 'f' && two[0].rate === 0.33 && two[1].flag === 'c',
	'two drops unpack in order, with their flags');

// Two prices per drop, and the shorthand between them. KoLmafia's is written only where the two
// sources disagree -- 36% of prices are identical, and every one of them is on a machine with no
// Irrat file -- so an absent or empty fourth field means "the same", never "nothing". Read as 0
// instead, ticking the box would zero a third of the page, which is the bug this pins.
check(one[0].priceMafia === 100, 'a drop with no fourth field prices the same from both sources');
check(sms.unpack(':25.00:100:')[0].priceMafia === 100, 'and so does an empty fourth field');
const gap = sms.unpack('f:0.33:110000000:999999999949');
check(gap[0].price === 110000000 && gap[0].priceMafia === 999999999949,
	"the parked-price case: Irrat's figure and KoLmafia's, both whole");
check(sms.priceAt(gap[0], 'irrat') === 110000000 && sms.priceAt(gap[0], 'mafia') === 999999999949,
	'and priceAt picks the one its source names');
check(sms.priceAt(gap[0], undefined) === 110000000,
	"no source named is the page's default, which is Irrat's");

// The formula is KoLmafia's own: rate x (100 + item) / 100, capped at 100%.
check(sms.dropChance('', 25, 0) === 0.25, 'at +0% a 25% drop is a quarter');
check(sms.dropChance('', 25, 100) === 0.5, 'at +100% it is a half');
check(sms.dropChance('', 60, 100) === 1, '+100% on a 60% drop caps at certain, not 120%');
check(sms.dropChance('', 25, -200) === 0, 'a modifier past -100% floors at nothing, not below');
// `f` is the 0.33% boss gear: mafia prints "(no modifiers)" and means it. These are the richest
// drops on the page, so scaling them would overstate exactly the rows people came to look at.
check(sms.dropChance('f', 0.33, 500) === 0.0033, 'a fixed drop ignores +item entirely');
check(sms.dropChance('p', 50, 0) === null, 'a pickpocket-only drop is not had by killing');
check(sms.dropChance('a', 50, 0) === null, 'an accordion steal is not a drop');
check(sms.dropChance('0', 0, 0) === null, 'no rate means no answer, not an answer of nothing');
check(sms.dropChance('c', 0, 0) === null, 'a rate of 0 is unknown whatever the flag says');
check(sms.dropChance('n', 20, 50) === 0.3, 'a no-pickpocket drop scales like any other');

const plain = { flag: '', rate: 25, price: 100 };
const cond = { flag: 'c', rate: 100, price: 1000 };
const fixed = { flag: 'f', rate: 0.33, price: 1000000 };
const vague = { flag: '0', rate: 0, price: 500 };
const multi = { flag: 'm', rate: 100, price: 70 };

const base = sms.killValue([plain], { item: 0, kills: 1, conditional: false });
check(base.mean === 25 && base.skipped.length === 0, 'one 25% drop of a 100 Meat item is 25');
check(sms.killValue([plain], { item: 0, kills: 40, conditional: false }).mean === 1000,
	'forty kills are forty times one');
check(sms.killValue([plain], { item: 100, kills: 1, conditional: false }).mean === 50,
	'+100% item doubles it');
check(sms.killValue([plain], { item: 0, kills: 0, conditional: false }).mean === 0,
	'no kills are worth nothing');

// Conditional drops are 48% of all the Meat on this page and only fall while their quest is
// open, which is why they are off by default rather than quietly folded in.
const off = sms.killValue([plain, cond], { item: 0, kills: 1, conditional: false });
check(off.mean === 25, 'a conditional drop is left out by default');
check(off.skipped.indexOf('conditional') >= 0, 'and the row says it was left out');
const on = sms.killValue([plain, cond], { item: 0, kills: 1, conditional: true });
check(on.mean === 1025, 'ticking it counts the conditional drop');
check(on.skipped.length === 0, 'and then nothing is left out');

check(sms.killValue([fixed], { item: 300, kills: 1, conditional: false }).mean === 3300,
	'a fixed drop is counted at its own rate however high +item goes');
const un = sms.killValue([vague], { item: 0, kills: 1, conditional: false });
check(un.mean === 0 && un.skipped.indexOf('rate') >= 0,
	'a drop with no known rate adds nothing AND is marked, so 0 cannot read as worthless');
const mu = sms.killValue([multi], { item: 0, kills: 1, conditional: false });
check(mu.mean === 70 && mu.skipped.indexOf('multi') >= 0,
	'a multidrop counts as one and says it gives more');

// --- whole drops, which is a different question from the average ---------------------------------

// The reason there are two columns. 25 kills at a 0.1% rate is 0.025 of an item, and the Meat on
// 0.025 of a 44-million-Meat key is 1,111 Meat nobody is going to see.
const lottery = { flag: 'f', rate: 0.1, price: 44444444 };
const batch = sms.killValue([plain, lottery], { item: 0, kills: 25, conditional: false });
check(Math.round(batch.mean) === 1111736, 'the average counts the key, got ' + Math.round(batch.mean));
check(batch.likely === 600, 'the likely number counts six tins and no key, got ' + batch.likely);
check(batch.likelySkipped.indexOf('unlikely') >= 0,
	'and says a drop was too rare to show up, so 600 cannot read as the whole story');
check(batch.skipped.indexOf('unlikely') < 0,
	'the long-run column leaves nothing out on that account, so it carries no such mark');

check(sms.likelyCount(0.25, 25) === 6, 'six of a quarter-rate drop in 25 kills');
check(sms.likelyCount(0.001, 25) === 0, 'none of a 0.1% drop in 25 kills');
// Rounding, not flooring: the median of Binomial(1, 0.6) is 1, and flooring would call a drop you
// get more often than not nothing at all.
check(sms.likelyCount(0.6, 1) === 1, 'a drop you get more often than not counts as one');
check(sms.likelyCount(0.4, 1) === 0, 'and one you usually miss counts as none');
check(sms.likelyCount(0.875, 25) === 22, 'rounds up when the fraction says so');

// --- a multidrop gives several, and the data says how many --------------------------------------

// Krakrox the Barbarian's row in KoLmafia's own monster data reads "3 time residue (m100)", and no
// ASH function will tell a script that 3 -- so the page reads it out of that data file instead.
// Before it did, this row was worth a third of the truth.
const residue = { flag: 'm', rate: 100, price: 3300, each: 3 };
const krakrox = sms.killValue([residue], { item: 0, kills: 25, conditional: false });
check(krakrox.mean === 247500, 'twenty-five kills at three a kill, got ' + krakrox.mean);
check(krakrox.likely === 247500, 'a certain drop reads the same either way, got ' + krakrox.likely);
check(krakrox.skipped.indexOf('multi') < 0,
	'a multidrop whose count we have raises no marker -- there is nothing left to warn about');

// One the cache has never heard of, added to the game since the last fetch, is the old behaviour:
// counted as one, and marked so the number cannot read as the whole answer.
const nameless = sms.killValue([{ flag: 'm', rate: 100, price: 3300 }],
	{ item: 0, kills: 25, conditional: false });
check(nameless.mean === 82500, 'with no count it is one a kill, got ' + nameless.mean);
check(nameless.skipped.indexOf('multi') >= 0, 'and that is what the marker is for');

// The count multiplies the DROPS, so each rounding is the median of the thing it describes: how
// many of the kills dropped anything, and then how many items those kills handed over.
check(sms.likelyCount(0.5, 5, 3) === 9, 'three dropping kills of three items each, not round(7.5)');
check(sms.likelyCount(1, 25, 1.5) === 38, 'a range averaging 1.5 over 25 certain kills');
check(sms.likelyCount(0.25, 25, 10) === 60, 'six dropping kills of ten');
check(sms.likelyCount(0.25, 25, 0) === 6, 'a count of nothing is read as one, not as nothing');
check(sms.likelyCount(0.25, 25) === sms.likelyCount(0.25, 25, 1),
	'no count at all and a count of one are the same answer');

// The pack carries a count only where it is not 1, which is 79 drops of 3,861. It is the FIFTH
// field, behind KoLmafia's price, because the optional field has to be the last one -- and when
// a count follows an agreed price the empty fourth field is still written, to hold the place.
const several = sms.unpack('m:100.00:3300::3.0');
check(several[0].each === 3, 'a fifth field is the count');
check(several[0].priceMafia === 3300, 'and the empty fourth field is not read as the count');
check(sms.unpack(':25.00:100')[0].each === 1, 'and a missing one is the ordinary single drop');
const mixed = sms.unpack(':25.00:100|m:100.00:3300::1.5');
check(mixed[0].each === 1 && mixed[1].each === 1.5, 'one drop can carry it and the next not');
const bothAndCount = sms.unpack('m:100.00:3300:2900:3.0');
check(bothAndCount[0].price === 3300 && bothAndCount[0].priceMafia === 2900
	&& bothAndCount[0].each === 3, 'two prices and a count all read in their own places');

// The tick re-prices every row from what the page already sent, so killValue has to read the
// source and nothing else about it may move: same rates, same rounding, same markers. 40 kills of
// a 25% drop is 10 of the item either way, so the two totals differ by exactly the price ratio.
const twoPriced = { flag: '', rate: 25, price: 100, priceMafia: 90 };
const atIrrat = sms.killValue([twoPriced], { item: 0, kills: 40, conditional: false,
	source: 'irrat' });
const atMafia = sms.killValue([twoPriced], { item: 0, kills: 40, conditional: false,
	source: 'mafia' });
check(atIrrat.mean === 1000 && atMafia.mean === 900,
	'the two sources price the same ten items at 1000 and 900');
check(atIrrat.likely === 1000 && atMafia.likely === 900, 'and Likely follows the same way');
check(atIrrat.skipped.join() === atMafia.skipped.join(),
	'and neither source leaves anything out the other keeps');
// The marker for a drop that rounds away is about Meat lost, so it has to follow the source too:
// a drop worth nothing from one source and something from the other is only worth marking once.
const oneSided = { flag: '', rate: 0.1, price: 7180727, priceMafia: 0 };
check(sms.killValue([oneSided], { item: 0, kills: 1, conditional: false, source: 'irrat' })
	.likelySkipped.indexOf('unlikely') >= 0, 'a rich drop rounding away is marked');
check(sms.killValue([oneSided], { item: 0, kills: 1, conditional: false, source: 'mafia' })
	.likelySkipped.indexOf('unlikely') < 0,
	'and the same drop with no price from the other source is not');

// A drop with no Meat on it rounding away is not something the reader lost, so it raises no mark.
const worthless = { flag: '', rate: 0.1, price: 0 };
const w = sms.killValue([worthless], { item: 0, kills: 1, conditional: false });
check(w.likely === 0 && w.likelySkipped.indexOf('unlikely') < 0,
	'a priceless drop rounding away is not worth marking');

// Everything the mean leaves out, the likely number leaves out too -- it can only ever lose more.
const both = sms.killValue([plain, cond, vague, multi], { item: 0, kills: 1, conditional: false });
both.skipped.forEach(function (k) {
	check(both.likelySkipped.indexOf(k) >= 0, 'likely also leaves out: ' + k);
});

check(sms.skippedWords([]) === '', 'nothing left out says nothing');
check(sms.skippedWords(['conditional']).indexOf('conditional drops are left out') > 0,
	'one reason is spelt out');
check(sms.skippedWords(['conditional', 'rate']).indexOf(';') > 0, 'two reasons are both given');

check(sms.meatText(0) === '0', 'nought is nought');
check(sms.meatText(999) === '999', 'under a thousand is ungrouped');
check(sms.meatText(1000) === '1,000', 'a thousand is grouped');
check(sms.meatText(44444444) === '44,444,444', 'millions group every three');
check(sms.meatText(24.6) === '25', 'Meat is rounded, not printed to the fraction');

// The panel prints an expected count beside the Meat it is worth, and the two have to agree.
check(sms.countText(0) === '0', 'none is none');
check(sms.countText(0.25) === '0.25', 'a quarter of an item reads as a quarter');
check(sms.countText(0.001) === '0.001',
	'a 0.1% drop over one kill is not "0" -- that read as nothing beside 44,444 Meat');
check(sms.countText(1.5) === '1.5', 'over one, two decimals');
check(sms.countText(12.345) === '12.35', 'and rounded to them');
check(sms.countText(4500) === '4,500', 'a big count is grouped and loses its fraction');

check(sms.rateText(25) === '25', 'a whole rate loses its decimals');
check(sms.rateText(0.33) === '0.33', 'a third of a percent keeps both');
check(sms.rateText(0.3) === '0.3', 'one decimal keeps one');
check(sms.rateText(30) === '30', 'a trailing zero before the dot is not eaten');
check(sms.rateText(100) === '100', 'and neither are two');

// --- the two files have to agree ---------------------------------------------------------------

// The page writes the tokens; the script groups them. A token the page writes whose prefix the
// script does not expect is a tick that filters nothing, and nothing anywhere says so.
const page = read('relay/relay_Summon_my_Summoner.ash');
const written = new Set();
// Both the row's tokens (f.append(" rt-fax")) and the ticks' values (value='rt-fax').
(page.match(/f\.append\("\s+([a-z0-9-]+)"\)/g) || []).forEach(function (m) {
	written.add(sms.groupOf(m.replace(/.*"\s+/, '').replace(/"\)$/, '')));
});
(page.match(/value='([a-z]+-[a-z0-9-]*)'/g) || []).forEach(function (m) {
	written.add(sms.groupOf(m.slice(7, -1)));
});
// The prefixes the page builds with a slug after them, which the regexes above cannot see whole.
['zg', 'fl'].forEach((p) => written.add(p));
// 'sv' is the sales tick's, and it is its own prefix rather than another 'fl' deliberately:
// within a group one tick is enough, so in Also it would OR with "has drops" instead of
// narrowing it. See the group's own comment in the ASH.
const known = new Set(['rt', 'nt', 'zg', 'fl', 'sv']);
const strays = Array.from(written).filter((g) => !known.has(g));
check(strays.length === 0, 'every filter prefix the page writes is one of ours'
	+ (strays.length ? ' -- stray: ' + strays.join(', ') : ''));
check(written.has('rt'), 'and the route prefix is among them, so the group really exists');

// What is ticked is remembered as one space-separated line in a KoLmafia preference, so a token
// with a space in it would come back as two tokens nobody has heard of and the filter it stands
// for would quietly stop being remembered.
const tokens = (page.match(/value='([a-z]+-[a-z0-9-]*)'/g) || []).map((m) => m.slice(7, -1));
const spaced = tokens.filter((t) => !/^[a-z0-9-]+$/.test(t));
check(tokens.length > 0 && spaced.length === 0,
	'every filter token is one word, which is what lets the saved list be space-separated'
	+ (spaced.length ? ' -- not: ' + spaced.join(', ') : ''));
check(/on\.join\(' '\)/.test(read('relay/sms.js')),
	'and the script saves them joined by that same single space');

// Every section is KoL's own box: a <details> whose <summary> is the blue bar. The bar carries
// the NAME AND NOTHING ELSE, which is how the game writes one -- a count of what is ticked, or
// a second line, is this page's invention in the one place it is meant to look like the game it
// is part of. One writer builds every box on every page, so the shape is pinned once, here.
//
// THAT WRITER IS sms_data.ash's now. It was this page's, until a second page wanted the same
// four tags and a copy each became two things to keep in step with sms.css. What is pinned did
// not change with it: these two checks are the same assertions against the same source, read
// out of the file that now holds it.
const boxSrc = read('relay/sms_data.ash');
check(/out\.append\("<details id='" \+ id \+ "' class='sms-box'"/.test(boxSrc),
	'a box is a details, so its bar folds it with no script at all');
const barSrc = boxSrc.match(/<summary class='sms-box-bar'>"\s*\+ \(heading \? "<h1>" \+ title \+ "<\/h1>" : title\)/);
check(barSrc !== null,
	'and its bar holds the title, alone or as the page heading, and nothing besides');

// THAT HEADING TAKES THE BAR'S TYPE, and the rule that makes it saying so ON THE BOX rather than
// on a list of page ids. It was `#sms h1, #mt h1, #bsk h1` -- a list a fourth page had to know to
// join, and the one that did not came out at 26px inside a 13px bar, with the browser's own h1
// margins making that bar half again as tall as every other one on the page.
//
// Nothing reported it. The rule beside it claimed one height and one weight and read as though
// it delivered them, so the stylesheet looked right and only the page looked wrong.
// Without comments: the one above that rule quotes the old selector, and a sweep for it that
// matched prose would fire on the note explaining why the prose is there.
const cssText = read('relay/sms.css').replace(/\/\*[\s\S]*?\*\//g, '');
check(/\.sms-box > summary > h1 \{[^}]*font: inherit;[^}]*\}/.test(cssText),
	'the bar\u2019s h1 takes the bar\u2019s own type, not a heading\u2019s');
check(/\.sms-box > summary > h1 \{[^}]*margin: 0;[^}]*\}/.test(cssText),
	'and none of a heading\u2019s margins, which would make that one bar taller');
check(!/#\w+ h1(,|\s*\{)/.test(cssText),
	'and no page id carries that rule, so a new page cannot be left out of it');

// The three sections themselves, by name. Title case, as the headers on these pages are.
const boxes = (page.match(/smsBoxStart\(out, "([a-z-]+)", "([^"]+)"/g) || [])
	.map((m) => m.replace(/smsBoxStart\(out, "/, '').replace(/"$/, '').split('", "'));
check(boxes.length === 3, 'the page draws three boxes, got ' + boxes.length);
// Sorted, because this reads the source and the filters are WRITTEN above main() -- their order
// in the file is not their order on the page and this should not care either way.
const named = boxes.map((b) => b.join('=')).sort();
check(JSON.stringify(named) === JSON.stringify([
	'sms-filters=Filters',
	'sms-header=Summon My Summoner',
	'sms-monsters=Monsters (Click For Details)'
]), 'named and titled as they are, got ' + JSON.stringify(named));

// Each box is remembered in a field of its own, and the script sends exactly those three: a box
// whose field the endpoint does not know is a box that forgets every time, silently.
const boxFields = (read('relay/sms.js').match(/var BOXES = \{([^}]*)\}/) || [, ''])[1]
	.split(',').map((bit) => bit.split(':')[0].trim()).filter(Boolean);
const endpoint = read('relay/sms_prefs.ash');
const missing = boxFields.filter((f) => !endpoint.includes('f contains "' + f + '"'));
check(boxFields.length === 3 && missing.length === 0,
	'and the endpoint reads every field the script sends'
	+ (missing.length ? ' -- not: ' + missing.join(', ') : ''));
check(written.has('nt'), 'and so is the one for the same routes answered the other way');

// The negatives are the three routes exactly, no more and no fewer: a fourth negative with no
// positive beside it, or a route whose negative was forgotten, is a filter box that answers one
// half of a question and not the other.
const routeWords = (t) => new Set((page.match(new RegExp("'" + t + "-([a-z]+)'", 'g')) || [])
	.map((m) => m.slice(t.length + 2, -1)));
const negatives = Array.from(routeWords('nt')).sort();
check(negatives.join(',') === 'fax,mimic,wish',
	'the negatives are fax, wish and mimic, got ' + negatives.join(','));
check(negatives.every((w) => routeWords('rt').has(w)),
	'and every one of them answers a route the page also offers the other way');

// A prefix being right is not the same as a token being right, and this is where that cost
// something: the flags group offered fl-can-be-instakilled, fl-drops-something,
// fl-has-a-book-of-facts-fact and fl-lives-nowhere, because its ticks derived their token from
// the prose label, while every row carried fl-instakill, fl-drops, fl-fact and fl-nozone. All
// four prefixes were 'fl' and the check above passed. Every tick in the group matched nothing,
// and an empty table looks exactly like a filter that worked.
const rowFlags = new Set((page.match(/f\.append\("\s+fl-([a-z0-9-]+)"\)/g) || [])
	.map((m) => m.replace(/.*fl-/, '').replace(/"\)$/, '')));
const countedFlags = new Set((page.match(/flags\["([a-z0-9-]+)"\]/g) || [])
	.map((m) => m.replace(/.*\["/, '').replace(/"\]$/, '')));
const labelledFlags = new Set((page.match(/flagText\["([a-z0-9-]+)"\]/g) || [])
	.map((m) => m.replace(/.*\["/, '').replace(/"\]$/, '')));
check(rowFlags.size > 0 && countedFlags.size > 0 && labelledFlags.size > 0,
	'the flag tokens were found in all three places, got ' + rowFlags.size + ', '
	+ countedFlags.size + ' and ' + labelledFlags.size);
const flagGap = [...rowFlags].filter((f) => !countedFlags.has(f))
	.concat([...countedFlags].filter((f) => !rowFlags.has(f)));
check(flagGap.length === 0, 'every flag a row carries is a flag the panel counts, and back'
	+ (flagGap.length ? ' -- out of step: ' + flagGap.join(', ') : ''));
const unlabelled = [...countedFlags].filter((f) => !labelledFlags.has(f));
check(unlabelled.length === 0, 'and every counted flag has prose to put beside its tick'
	+ (unlabelled.length ? ' -- unlabelled: ' + unlabelled.join(', ') : ''));
check(rowFlags.has('retired'), 'the retired flag is one of them');

// The script sorts and writes cells BY INDEX, so the order of the table's headings in the page
// and the COLUMN map in the script have to be the same list. Get them out of step -- which
// inserting a column in one file and not the other does -- and sorting silently sorts a
// different column, with no error anywhere.
const script = read('relay/sms.js');

// Every field the page writes into a row's JSON has to be a field the panel reads. One that is
// not costs the reader bytes on every one of 1,461 rows and tells nobody, which is how "id",
// "sw", "bots" and "cats" went on being written for a while after the last thing that read them
// was deleted. Checked in that direction only: a reader with no writer is a bug the panel shows
// you the moment a row is opened, and `e` is the event object in half this script, so the set of
// things counted as read is deliberately generous.
const jsonBody = (page.match(/string smsRowJson\(smsMon row\) \{([\s\S]*?)\n\}/) || [])[1] || '';
// The split point is the "d" key itself, which is a ROW key holding the array, so it goes with
// the keys before it and the drop's own keys are everything after it.
const dropMark = '\\"d\\":[';
const dropsAt = jsonBody.indexOf(dropMark);
const keysIn = (text) => new Set((text.match(/\\"([a-z]+)\\":/g) || [])
	.map((m) => m.replace(/\\"/g, '').replace(':', '')));
const splitAt = dropsAt < 0 ? jsonBody.length : dropsAt + dropMark.length;
const rowKeys = keysIn(jsonBody.slice(0, splitAt));
const dropKeys = keysIn(jsonBody.slice(splitAt));
check(rowKeys.size > 0 && dropKeys.size > 0,
	'smsRowJson was found and split into its row keys and its drop keys, got '
	+ rowKeys.size + ' and ' + dropKeys.size);
const readsRow = new Set((script.match(/\be\.([a-z]+)\b/g) || []).map((m) => m.slice(2)));
const readsDrop = new Set((script.match(/\bd\.([a-z]+)\b/g) || []).map((m) => m.slice(2)));
const deadRow = [...rowKeys].filter((k) => !readsRow.has(k));
check(deadRow.length === 0, "every field a row's JSON carries is one the panel reads"
	+ (deadRow.length ? ' -- written and never read: ' + deadRow.join(', ') : ''));
const deadDrop = [...dropKeys].filter((k) => !readsDrop.has(k));
check(deadDrop.length === 0, 'and the same for every field of a drop'
	+ (deadDrop.length ? ' -- written and never read: ' + deadDrop.join(', ') : ''));
const heads = (page.match(/smsTh\("[^"]*",\s*"([a-z]+)"/g) || [])
	.map((m) => m.replace(/.*"([a-z]+)"$/, '$1'));
const literal = (script.match(/var COLUMN = \{([^}]*)\}/) || [])[1] || '';
const map = {};
(literal.match(/([a-z]+):\s*(\d+)/g) || []).forEach(function (pair) {
	const bits = pair.split(':');
	map[bits[0].trim()] = Number(bits[1]);
});
check(heads.length > 0 && heads.length === Object.keys(map).length,
	'the page writes as many sortable headings as the script has columns, got '
	+ heads.length + ' and ' + Object.keys(map).length);
// The first cell is the monster's picture, which has no heading of its own, so heading n is cell
// n + 1.
const outOfStep = heads.filter((key, i) => map[key] !== i + 1);
check(outOfStep.length === 0, 'every heading is at the index the script reads it from'
	+ (outOfStep.length ? ' -- out of step: ' + outOfStep.join(', ') : ''));
check(map.likely === 3 && map.longrun === 4,
	'and the two Meat columns are the third and fourth cells, right after Where');

// Every row cache the sort comparator reads has to be SEEDED on every row, including the 127 that
// drop nothing and so never reach the loop that fills the totals in. An undefined cache compares
// false against a number both ways, so those rows tie with everything, and one intransitive pair
// is enough to make Array.prototype.sort return an order of its own choosing -- the column still
// looks sorted and the real maximum sits hundreds of rows down. This shipped for exactly as long
// as it took to look at the sorted output.
const seedBlock = (script.match(/rows\.forEach\(function \(tr\) \{([\s\S]*?)\n\t\}\);/) || [])[1] || '';
const seeded = new Set((seedBlock.match(/tr\._[a-z]/g) || []));
const sortBody = (script.match(/function valueOf\(tr, key\) \{([\s\S]*?)\n\t\}/) || [])[1] || '';
const read_ = new Set((sortBody.match(/tr\._[a-z]/g) || []));
check(seeded.size > 0 && read_.size > 0,
	'the seeding block and valueOf were both found, got ' + seeded.size + ' and ' + read_.size);
const unseeded = [...read_].filter((k) => !seeded.has(k));
check(unseeded.length === 0, 'every row cache the sort reads is seeded for every row'
	+ (unseeded.length ? ' -- never seeded: ' + unseeded.join(', ') : ''));

// Monster Manuel's icons. The panel is laid out as a Manuel entry and these are the maps it is
// built from -- the Manuel's own filenames and the Manuel's own sentences, read off
// questlog.php?which=6 -- so what is pinned here is that every phylum the game has is in the
// map and that the three initiative states keep the game's thresholds. A phylum missing from
// the map is a blank cell in the panel and nothing anywhere saying why, which is exactly the
// quiet kind of wrong this file exists for.
//
// The list is KoLmafia's own Phylum enum (MonsterDatabase.Phylum), minus its NONE: a monster
// with no phylum gets no icon rather than borrowing the element column's circle.
const PHYLA = ['beast', 'bug', 'constellation', 'construct', 'demon', 'dude', 'elemental',
	'elf', 'fish', 'goblin', 'hippy', 'hobo', 'horror', 'humanoid', 'mer-kin', 'orc', 'penguin',
	'pirate', 'plant', 'slime', 'undead', 'weird'];
const missingPhyla = PHYLA.filter((ph) => !sms.manuelPhylum(ph));
check(missingPhyla.length === 0, 'every phylum the game has has a Manuel icon'
	+ (missingPhyla.length ? ' -- missing: ' + missingPhyla.join(', ') : ''));
const badPhyla = PHYLA.filter((ph) => {
	const got = sms.manuelPhylum(ph);
	return !got || !/\.?[a-z]/.test(got.icon) || got.icon.indexOf('.gif') >= 0
		|| got.title.indexOf('This monster is') !== 0;
});
check(badPhyla.length === 0, 'each one names a bare icon file and a Manuel sentence'
	+ (badPhyla.length ? ' -- wrong: ' + badPhyla.join(', ') : ''));
// KoLmafia writes it with the hyphen, and the map is keyed on what KoLmafia writes.
check(sms.manuelPhylum('mer-kin').icon === 'merkinflavor', 'mer-kin is keyed as KoLmafia spells it');
check(sms.manuelPhylum('Beast').icon === 'beastflavor', 'a phylum is matched whatever its case');
check(sms.manuelPhylum('clown') === null, 'a phylum the Manuel has no icon for returns nothing');

check(sms.manuelElement('').icon === 'circle' && sms.manuelElement('none').icon === 'circle',
	'no element and the word "none" are the same circle, since the page writes both');
check(sms.manuelElement('spooky').title
	=== 'This monster is Spooky.  Spooky is weak against Hot and Stench.',
	"an element carries the Manuel's own sentence, two spaces and weaknesses included");
['cold', 'hot', 'sleaze', 'spooky', 'stench'].forEach(function (el) {
	const got = sms.manuelElement(el);
	check(!!got && got.title.indexOf('weak against') > 0, el + ' is an icon and a weakness');
});

// The game's own thresholds: at 10000 a monster always wins initiative and at -10000 it never
// does, and those are sentinels rather than big numbers -- printing "Initiative +10000%" for one
// is the panel saying something that is not true of any monster in the game.
check(sms.manuelInit(10000).icon === 'lightningbolt'
	&& sms.manuelInit(10000).title === 'Always wins initiative', '10000 always wins');
check(sms.manuelInit(-10000).icon === 'snail'
	&& sms.manuelInit(-10000).title === 'Never wins initiative', '-10000 never wins');
check(sms.manuelInit(0).title === 'Initiative +0%', 'zero initiative is stated, not hidden');
check(sms.manuelInit(184).title === 'Initiative +184%', 'and a plain figure carries its sign');
check(sms.manuelInit(-25).title === 'Initiative -25%', 'including a negative one');
check(sms.manuelInit('') === null && sms.manuelInit(null) === null,
	'a monster with no initiative figure gets no icon');

// --- whether the Meat is real ---------------------------------------------------------------

// The pack as sms_data.ash writes it, for the fields these cases turn on. The sixth field is the
// week's sales and an EMPTY one means nobody counted, which is the distinction every case below
// is really about.
const drop = (o) => [o.fg || '', (o.r || 0).toFixed(2), o.p || 0, '',
	o.ea ? o.ea.toFixed(1) : '', o.sv === undefined ? '' : o.sv].join(':');
const OPT = { item: 0, kills: 10, conditional: false, source: 'irrat' };
const share = (packed, over) => sms.liquidShare(sms.unpack(packed), Object.assign({}, OPT, over));

// The sixth field has to survive the fifth being absent, which is the ordinary case: a drop that
// gives one of the item writes an empty count and the sales figure after it.
check(sms.unpack('::10.00:100::3')[0].sold === 3, 'a sales figure reads past an empty count');
check(sms.unpack('::10.00:100')[0].sold === null, 'no sixth field is nobody counted');
check(sms.unpack('::10.00:100::')[0].sold === null, 'an empty sixth field is too');
// THE DISTINCTION THE WHOLE FEATURE TURNS ON. Number('') is 0, so a reader that did not say this
// out loud would call 46% of priced items "listed, and nothing moved" when the truth for some of
// them is that Irrat's file has never heard of the item.
check(sms.unpack('::10.00:100::0')[0].sold === 0, 'a zero is a zero and not an absence');

// One drop, 10 kills at a 100% rate: 10 collected. 10 sold clears 95% of 10, 9 does not.
check(share(drop({ r: 100, p: 500, sv: 10 })).liquid === true, 'sales that cover the haul are liquid');
check(share(drop({ r: 100, p: 500, sv: 9 })).liquid === false, 'a week short of the haul is not');
// 9.5 is exactly the bar, and the bar is "at least".
check(share(drop({ r: 100, p: 500, sv: 9.5 })).liquid === true, 'exactly 95% passes');

// MEAT-WEIGHTED, which is the decision this feature was built on. Both rows have one dead drop
// out of two; they differ only in which drop the Meat is in, and that is the whole question.
const rich = drop({ r: 100, p: 1000, sv: 50 }) + '|' + drop({ r: 100, p: 1, sv: 0 });
const poor = drop({ r: 100, p: 1, sv: 50 }) + '|' + drop({ r: 100, p: 1000, sv: 0 });
check(share(rich).liquid === true, 'a dead drop worth nothing costs the row nothing');
check(share(poor).liquid === false, 'a dead drop holding the Meat fails the row');
check(share(rich).dead === 1 && share(poor).dead === 1, 'both rows still report the dead drop');

// Counting instead of weighting is what the alielf showed: three of four drops moving, the
// fourth dead, and the totals clearing the bar on the strength of the three. Pinned so that a
// later simplification back to summed volumes cannot pass quietly.
const alielf = drop({ r: 100, p: 1, sv: 3000 }) + '|' + drop({ r: 100, p: 1, sv: 3000 })
	+ '|' + drop({ r: 100, p: 1, sv: 3000 }) + '|' + drop({ r: 100, p: 1000, sv: 0 });
check(share(alielf).liquid === false, 'sales piled up on cheap drops do not carry a dead rich one');

// A drop nobody counted cannot be liquid, and is reported apart from one that failed to sell:
// the panel says which, and they are not the same news.
const untold = drop({ r: 100, p: 1000 });
check(share(untold).liquid === false, 'an uncounted drop is not liquid');
check(share(untold).uncounted === 1 && share(untold).dead === 0, 'and is not called a dead one');

// Worth no Meat is no part of the Meat. 299 drops here are untradeable items nobody can even
// autosell, and a row must not be marked down for one it was never credited with.
check(share(drop({ r: 100, p: 1000, sv: 50 }) + '|' + drop({ r: 100, p: 0 })).liquid === true,
	'a worthless drop neither helps nor hurts');

// Nothing to realise is not something to be reassured about.
check(share(drop({ r: 100, p: 0, sv: 0 })).liquid === false, 'a row worth no Meat is not liquid');
check(share('').liquid === false, 'nor is a row with no drops at all');

// Admitted on exactly killValue's terms, so the share can never be a share of Meat the Likely
// column did not count.
const condDrops = drop({ fg: 'c', r: 100, p: 1000, sv: 0 }) + '|' + drop({ r: 100, p: 10, sv: 50 });
check(share(condDrops).liquid === true, 'a conditional drop is left out while the column leaves it out');
check(share(condDrops, { conditional: true }).liquid === false, 'and counted once the tick counts it');
// A rate too small to land anything in this many kills hands you nothing to sell.
check(share(drop({ r: 0.1, p: 100000, sv: 0 }) + '|' + drop({ r: 100, p: 10, sv: 50 })).liquid === true,
	'a drop you will not see does not fail the row');
// +item moves how many you collect, so it moves the bar the same sales figure is held to.
const edge = drop({ r: 50, p: 100, sv: 5 });
check(share(edge).liquid === true, '5 sold covers the 5 you collect at +0');
check(share(edge, { item: 100 }).liquid === false, 'and does not cover the 10 you collect at +100');

// The per-drop test the panel marks with is the one the row is judged by, not a second one.
check(sms.dropLiquid(10, 10) === true && sms.dropLiquid(9, 10) === false,
	'the panel and the row apply the same bar');
check(sms.dropLiquid(null, 10) === null, 'and the panel can tell that nobody counted');

// The tick's token is spelt in two files, the same trap the flag tokens fell into.
check(read('relay/relay_Summon_my_Summoner.ash').indexOf("value='sv-high'") > 0,
	'the page writes the sales tick');
check(read('relay/sms.js').indexOf("SV_TOKEN = 'sv-high'") > 0,
	'and the script looks for the same token');

// Each prefix the script is told about is one the stylesheet or the page actually uses, so a
// prefix cannot be renamed in one file and left behind in the other.
known.forEach(function (p) {
	check(page.indexOf('"' + ' ' + p + '-') > 0 || page.indexOf("'" + p + "-") > 0,
		"the page writes a " + p + "- token");
});

// --- the Manuel entry both pages draw ---------------------------------------------------------

// smsPure.manuelHead and smsPure.whereItLives are shared so that a reader moving between the two
// pages meets the same entry. What can go wrong is not the html -- it is a page whose JSON does
// not carry a field the head reads, which shows up as one line quietly missing from one of them.

const BEEP = {
	n: 'borg a-beeping', img: 'beep.gif', wiki: 'https://example.invalid/beep',
	ph: 'construct', el: 'none', atk: 70, def: 63, hp: 65, init: 50,
	ml: 0, mh: 0, boss: 0, ik: 1, fact: '20% MP restore', fk: 'mp', ret: 1,
	st: ['robot'], z: ['Sinister Dodecahedron'], g: ['Christmas 2007']
};

const head = sms.manuelHead(BEEP);
check(head.indexOf('class="sms-manuel-pic"') > 0, 'the head draws the monster at picture size');
check(head.indexOf('/images/adventureimages/beep.gif') > 0, 'from the adventure images');
check((head.match(/class="sms-stat"/g) || []).length === 3,
	'three stat badges, which is what the Manuel puts in its grid');
check(head.indexOf('Instakill:</b> Yes') > 0, 'Instakill is a yes-or-no line, never a missing one');
check(sms.manuelHead(Object.assign({}, BEEP, { ik: 0 })).indexOf('Instakill:</b> No') > 0,
	'and says No where it is No');
check(head.indexOf('Sub-type:</b> robot') > 0, 'the sub-type is a line of its own');
check(head.indexOf('Meat:</b> <span class="sms-none">none</span>') > 0,
	'a monster with no Meat says none rather than dropping the line');
check(sms.manuelHead(Object.assign({}, BEEP, { ml: 10, mh: 20 })).indexOf('10\u201320') > 0,
	'and a range is written as one');
check(head.indexOf('example.invalid/beep') > 0, 'a page that knows the wiki link uses it');
check(sms.manuelHead(Object.assign({}, BEEP, { wiki: undefined }))
	.indexOf('wiki.kingdomofloathing.com') > 0, 'and one that does not gets a search built');

// Each page's own facts go through the same factLine, so they land in the same column of labels.
const withExtra = sms.manuelHead(BEEP, [['Summon with', 'fax, wish']]);
check(withExtra.indexOf('Summon with:</b> fax, wish') > 0, 'an extra fact is appended');
check(withExtra.indexOf('Summon with') > withExtra.indexOf('Meat:'),
	'after the shared ones, not among them');

// 99999 is KoLmafia saying it has no numbers, not a number. The badges would read 99999.
const noNumbers = sms.manuelHead(Object.assign({}, BEEP, { atk: 99999, hp: 99999 }));
check(noNumbers.indexOf('sms-manuel-grid') < 0, 'a monster with no real numbers gets no badges');
check(noNumbers.indexOf('no real numbers') > 0, 'and says why instead');

check(sms.whereItLives(BEEP, 'nowhere at all').indexOf('Sinister Dodecahedron') > 0,
	'where it lives lists the zone');
check(sms.whereItLives(BEEP, 'nowhere at all').indexOf('in Christmas 2007') > 0,
	'and the place it belongs to under it');
check(sms.whereItLives(BEEP, 'nowhere at all').indexOf('Retired from the game') > 0,
	'and says when a zone is one that no longer exists');
check(sms.whereItLives(Object.assign({}, BEEP, { z: [] }), 'nowhere at all')
	.indexOf('nowhere at all') > 0,
	'the no-zone sentence is the page\u2019s own, since the two pages mean different things by it');

// The contract, pinned against both writers: every key the shared head reads is a key both
// pages' ASH actually writes. A field one of them forgets is one line missing from one page,
// which is exactly the kind of difference nobody notices by looking.
// --- the item description both panels raise ---------------------------------------------------

const shared = read('relay/sms.js');
// The game opens its descriptions in a bare 400x200 browser window. A popup blocker eats one
// with no sign that anything was asked for, and on some setups it comes up behind the window
// you are reading -- so the page draws the box itself rather than popping one out.
//
// THIS USED TO BAN window.open OUTRIGHT, which was the right guard for as long as the file had
// nothing it should legitimately open. The wiki is that thing: an article on somebody else's
// site belongs in a window, exactly as much as a description does not. So the rule is now the
// one it always meant -- the file opens THE wiki window and nothing else -- which still fails
// the moment a description, a picture or a panel is handed to a window of its own, since none
// of those would be asking for a window called kolwiki.
const opens = shared.match(/window\.open\([^)]*\)/g) || [];
check(opens.length === 1, 'sms.js opens exactly one kind of window, got ' + opens.length);
check((opens[0] || '').indexOf('SMS_WIKI_WINDOW') > 0,
	'and it is the named wiki window, not a description popped out');
check(read('relay/mt.js').indexOf('window.open(') < 0, 'and neither does mt.js');
// KoL's own page, as KoL serves it: nothing here retells what an item does, so nothing here can
// fall behind what it actually does.
check(shared.indexOf("'/desc_item.php?whichitem=' + encodeURIComponent(") > 0,
	'the contents come from KoL\u2019s own description page');
check(shared.indexOf("querySelector('#description')") > 0,
	'and from the part of that page which is the description');
// That page carries a script which resizes the window it expected to be in. There is no window.
check(shared.indexOf("querySelectorAll('script')") > 0, 'its own resize script is taken out');
// Defined before the page half, which calls wire() the moment it is reached. The other order
// parses, loads, and throws a ReferenceError at the one line that would have wired it up.
check(shared.indexOf('window.smsDescribe =')
	< shared.indexOf("document.getElementById('sms-body')"),
	'and it is defined before the page half that wires it');

// Both pages feed it: a descid per drop, and a picture marked for the shared handler.
['relay/relay_Summon_my_Summoner.ash', 'relay/relay_Meowster_Thief.ash'].forEach(function (f) {
	check(read(f).indexOf('\\"di\\":') > 0, f + ' writes a descid for each drop');
});
check(shared.indexOf('class="sms-desc" data-desc=') > 0,
	'the sibling panel marks its item pictures');
check(shared.indexOf('smsDescribe.wire(modalBody)') > 0, 'and hands over the element it rewrites');

// --- asking before a button does something -------------------------------------------------

// THE DIALOG THAT DOES NOT WORK. A WKWebView whose host app implements no
// runJavaScriptConfirmPanel delegate does not show a dialog and does not block: window.confirm
// returns false at once, so a button guarded by one does nothing at all, silently, on the device
// these pages are read on. The busking page worked that out and built a box; the "read the DNA
// Bank" button here was still guarded by the dialog, and so was dead on an iPad. It now goes
// through the same box.
//
// Comments are stripped before looking, because both files carry a note naming the thing they
// warn about -- a check that merely searched the text found the warning and called it the crime.
const askSrc = read('relay/sms.js');
const noComments = (src) => src.replace(/\/\*[\s\S]*?\*\//g, '').replace(/^\s*\/\/.*$/gm, '');
check(noComments(askSrc).indexOf('window.confirm') < 0,
	'no button on these pages asks through a browser dialog');
check(/window\.smsAsk = \{/.test(askSrc), 'the shared question box is there to ask with instead');
check(askSrc.indexOf("], 'Read it', '', readTheBank);") > 0,
	'and the button that equips your familiar asks through it');

// The box's own two rules, since a box that draws as nothing asks nothing.
const askCss = read('relay/sms.css');
check(askCss.indexOf('.sms-ask {') > 0, 'the stylesheet draws the box');
check(askCss.indexOf('.sms-ask-row {') > 0, 'and the row its buttons sit in');

// --- a wiki URL is a URL, not markup ----------------------------------------------------------

// The wiki link is built with a plain &. An &amp; baked into the string looks right in a row,
// which drops it straight into an href, and is wrong everywhere the value passes through the
// script, which escapes what it is given: the browser then reads the parameter as "amp;search",
// and the wiki gets go=Go and no search term. That is a link that looks like it works right up
// until somebody follows one, and it shipped.
//
// ONE PLACE BUILDS IT NOW, which is why this checks sms_data.ash rather than each page. There
// were three copies of the URL -- one per page -- and three copies are three chances to put the
// entity back; the fourth page wanting one was the reason to fold them together. The pages are
// still checked for the entity, because the thing that shipped was a page writing its own.
const wikiSrc = read('relay/sms_data.ash');
check(wikiSrc.indexOf('go=Go&search=') > 0, 'sms_data.ash builds the wiki link with a plain &');
check(wikiSrc.indexOf('go=Go&amp;search=') < 0, 'and does not bake the entity into it');
check(/string smsWikiSearch\(/.test(wikiSrc), 'and it is one function, not one per page');

['relay/relay_Summon_my_Summoner.ash', 'relay/relay_Meowster_Thief.ash',
	'relay/bsk_relay.ash'].forEach(function (f) {
	const src = read(f);
	check(src.indexOf('go=Go&amp;search=') < 0, f + ' does not bake the entity into a link');
	check(src.indexOf('index.php?go=Go') < 0, f + ' builds no wiki URL of its own');
});

const MANUEL_KEYS = ['n', 'img', 'ph', 'el', 'atk', 'def', 'hp', 'init', 'ml', 'mh',
	'boss', 'ik', 'fact', 'fk', 'ret', 'st', 'z', 'g'];
[['relay/relay_Summon_my_Summoner.ash', 'Summon my Summoner'],
	['relay/relay_Meowster_Thief.ash', 'Meowster Thief']].forEach(function (pair) {
	const text = read(pair[0]);
	MANUEL_KEYS.forEach(function (key) {
		check(text.indexOf('\\"' + key + '\\":') > 0,
			pair[1] + ' writes the ' + key + ' the shared head reads');
	});
});

// --- the fold-out row family is drawn and used under one name ---------------------------------

// A list you unfold -- the busking page's busks, the Moods page's moods -- is one shape, and it
// carries the project's prefix rather than the page it was worked out on. The failure this
// guards is a rename that half-lands: a class renamed in the stylesheet and not in the page (or
// the other way round) still parses, still passes every other check here, and shows up only as a
// row that has quietly lost its layout when somebody opens the page.
//
// Both directions, because both are real. A class emitted and not drawn is a row with no shape;
// a class drawn and never emitted is a rule nobody will think to delete.
(function () {
	const css = read('relay/sms.css');
	const drawn = new Set((css.match(/\.sms-fold[a-z-]*/g) || []).map((s) => s.slice(1)));

	const emitted = new Set();
	['relay/relay_Beret_Busking.ash', 'relay/bsk_relay.ash', 'relay/bsk_do.ash', 'relay/bsk.js',
		'relay/relay_Moods.ash', 'relay/mds.js'].forEach(function (f) {
		let src;
		try { src = read(f); } catch (e) { return; }   /* a page not written yet is not a failure */
		(src.match(/['"][^'"]*sms-fold[^'"]*['"]/g) || []).forEach(function (lit) {
			lit.slice(1, -1).split(/\s+/).forEach(function (c) {
				if (c.indexOf('sms-fold') === 0) emitted.add(c);
			});
		});
	});

	check(drawn.size > 0, 'the stylesheet draws a fold-out row family');
	check(emitted.size > 0, 'and at least one page emits it');
	[...emitted].forEach(function (c) {
		check(drawn.has(c), 'a page emits ' + c + ', and the stylesheet draws it');
	});
	[...drawn].forEach(function (c) {
		check(emitted.has(c), 'the stylesheet draws ' + c + ', and a page emits it');
	});
}());

// --- the picker, where the browser will let us draw it -----------------------------------------

// A <select>'s dropdown is the platform's, not ours, which is why no width in sms.css ever
// reached it. appearance: base-select opts out of that. These pin the three things that make the
// opt-in safe rather than clever.
(function () {
	const css = read('relay/sms.css').replace(/\/\*[\s\S]*?\*\//g, '');

	// The block, found by matching its braces rather than by a regex over the whole file: the
	// rules inside it have braces of their own and a lazy match stops at the first one.
	const at = css.indexOf('@supports (appearance: base-select)');
	check(at >= 0, 'the stylesheet opts in to the customizable select');
	let depth = 0, end = at;
	for (let i = css.indexOf('{', at); i < css.length; i++) {
		if (css[i] === '{') depth++;
		else if (css[i] === '}' && --depth === 0) { end = i; break; }
	}
	const block = css.slice(at, end + 1);

	// EVERY ::picker RULE IS INSIDE IT. One left outside would be read by a browser that cannot
	// do any of this, which is the one way this change could take something away from someone.
	const outside = css.slice(0, at) + css.slice(end + 1);
	check(
		!/::picker|::checkmark|base-select/.test(outside),
		'and no rule for it sits outside that block, where an older browser would read it'
	);

	// inline-flex, NOT flex. Busking writes "Gear <select>" inside one <label>, and a
	// block-level box there drops the control to its own line and strands the word above it.
	// This was caught by measuring, not by reading, so it is pinned by name.
	check(
		/\.sms-pick \{[^}]*display: inline-flex;/.test(block),
		'the control is inline-flex, so a select inside a <label> stays on the label\u2019s line'
	);

	// The width that was the whole point: the picker is at least as wide as the control.
	check(
		/min-width: anchor-size\(width\);/.test(block),
		'and the picker is at least as wide as the control it hangs from'
	);
})();

// Every <select> the project writes carries the class, or it silently keeps the native picker.
(function () {
	const files = fs.readdirSync(path.join(here, 'relay'))
		.filter((f) => f.endsWith('.ash'))
		.filter((f) => read('relay/' + f).indexOf('<select') >= 0);
	check(files.length > 0, 'some page writes a <select>');
	files.forEach((f) => {
		const src = read('relay/' + f).replace(/\/\/.*$/gm, '');
		(src.match(/<select[^>]*>/g) || []).forEach((tag) => {
			check(tag.indexOf('sms-pick') >= 0, f + ' writes a <select> carrying sms-pick: ' + tag.slice(0, 60));
		});
	});
})();

// --- a combo row that cannot be taken ----------------------------------------------------------

// sms_combo.js draws a disabled option rather than leaving it out, because a box that answers a
// real name with an empty list reads as a broken box. Drawn means it has to be refused everywhere
// a row can be taken, and stepped over by the keys -- three places, so three checks.
(function () {
	const combo = read('relay/sms_combo.js');

	check(/off: !!o\.disabled/.test(combo), 'the combo carries each option\u2019s disabled state');
	check(
		/if \(n < 0 \|\| n >= shown\.length \|\| shown\[n\]\.off\) return;/.test(combo),
		'and choose() refuses a row that carries it, however the row was reached'
	);
	check(
		/function stepTo\(from, dir\)/.test(combo) && /if \(!shown\[n\] \|\| !shown\[n\]\.off\) return n;/.test(combo),
		'and the arrow keys step over one rather than stopping on it'
	);
	// Enter acts on `active`, so a list whose every match is disabled must arm it with nothing.
	check(
		/active = -1;[\s\S]{0,200}?if \(!shown\[k\]\.off\) \{ active = k; break; \}/.test(combo),
		'and the first row Enter would take is the first one it can take'
	);

	const css = read('relay/sms.css').replace(/\/\*[\s\S]*?\*\//g, '');
	check(
		/\.smscombo-item\.smscombo-off,\s*\.smscombo-item\.smscombo-off:hover \{[^}]*background: transparent;/.test(css),
		'and it takes no highlight under the pointer, since a highlight is an offer'
	);

	// THE LIST IS AS WIDE AS ITS WIDEST ROW, not a flat 22em. At 22em four of the Beret
	// Busking page's 113 hats were cut off mid-name, and the Maximizer's list sat 286px under
	// a 454px box. All three parts are needed: min-width lines the short end up with the box,
	// max-content takes what the longest row wants, max-width stops it leaving the screen.
	const list = (css.match(/\.smscombo-list \{([^}]*)\}/) || [, ''])[1];
	check(/min-width: 100%;/.test(list), 'the list is never narrower than the box it hangs from');
	check(/width: max-content;/.test(list), 'and never narrower than its widest row');
	check(/max-width: min\(/.test(list), 'and never wide enough to leave the screen');
})();

// --- the wiki opens in one window, reused -----------------------------------------------------

// A page listing hundreds of monsters is a page where target="_blank" leaves a tab per monster
// you were curious about. The links go through a NAMED window instead, so the second one
// navigates the first. Three things have to hold together for that, and the second is the one
// that is easy to undo by accident in markup somewhere else entirely.
(function () {
	const js = read('relay/sms.js');

	// 1. There is a name, and it is a name rather than one of the keywords, since _blank is
	//    defined to make a fresh context every time and would quietly restore the old behaviour.
	const name = (js.match(/window\.SMS_WIKI_WINDOW = '([^']*)'/) || [])[1];
	check(!!name && name.charAt(0) !== '_', 'the wiki window has a name of its own, got ' + name);

	// 2. The opener clears `opener` on the window it opened, which is what stops the wiki reaching
	//    back. rel="noopener" would do it too and is what you would reach for first -- but noopener
	//    forces a fresh browsing context, so it cancels the reuse this whole section is for. That
	//    is why no .sms-wiki link may carry it, or noreferrer, which implies it.
	check(/opened\.opener = null/.test(js), 'and the window we opened cannot reach back through opener');
	check(/if \(!opened\) return false/.test(js),
		'and a blocked popup says so, so the caller can let the href be followed');

	// 3. Every link that is meant to land in it. A site that keeps rel="noreferrer" still looks
	//    right and still protects the Referer, and silently opens its own tab forever.
	const sites = [];
	['relay/bsk_relay.ash', 'relay/relay_Summon_my_Summoner.ash', 'relay/relay_Moods.ash',
		'relay/sms.js', 'relay/mt.js'].forEach(function (file) {
		const text = read(file);
		const re = /<a class=['"]sms-wiki['"]/g;
		let m;
		while ((m = re.exec(text)) !== null) sites.push({ file: file, tag: text.substr(m.index, 320) });
	});
	check(sites.length >= 6, 'every wiki link site is accounted for, got ' + sites.length);
	sites.forEach(function (site) {
		check(site.tag.indexOf('referrerpolicy') > 0,
			site.file + ': its wiki link keeps the Referer off by the attribute');
		check(!/rel=['"](noreferrer|noopener)/.test(site.tag),
			site.file + ': and not by a rel that would cancel the reuse');
	});

	// A MODIFIED CLICK IS THE READER'S. The handler is delegated over every page, so it sits in
	// front of cmd-click, ctrl-click, shift-click and the middle button; somebody who asks for a
	// new tab wants one, and swallowing that would take away the thing this is imitating.
	const handler = (js.match(/document\.addEventListener\('click', function \(event\) \{[\s\S]{0,700}?\n\t\}\);/g) || [])
		.filter(function (h) { return h.indexOf('sms-wiki') > 0; })[0] || '';
	check(handler !== '', 'the delegated wiki handler is found');
	['metaKey', 'ctrlKey', 'shiftKey', 'altKey', 'button'].forEach(function (key) {
		check(handler.indexOf(key) > 0, 'and it lets a click through when ' + key + ' says so');
	});
	check(handler.indexOf('defaultPrevented') > 0,
		'and leaves alone a click a page has already handled');
})();

console.log(failed === 0 ? 'all checks passed' : failed + ' check(s) FAILED');
process.exit(failed === 0 ? 0 : 1);
