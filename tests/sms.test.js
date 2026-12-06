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

check(sms.groupOf('ph-beast') === 'ph', 'a phylum tick is in the ph group');
check(sms.groupOf('rt-fax') === 'rt' && sms.groupOf('rt-none') === 'rt',
	'every route tick is in ONE group, which is the bug this started as');
check(sms.groupOf('zg-the-sea') === 'zg', 'only the FIRST dash splits, so a slug keeps its own');

// --- the rule: any within a group, all across groups ----------------------------------------

const beanbat = row('rt-fax ph-beast el-none zg-bathole fl-drops');

check(sms.matches(beanbat, picked()), 'nothing ticked matches everything');
check(sms.matches(beanbat, picked('ph-beast')), 'its own phylum matches');
check(!sms.matches(beanbat, picked('ph-dude')), 'another phylum does not');
check(sms.matches(beanbat, picked('ph-beast', 'ph-dude')),
	'two ticks in one group are OR: either one is enough');
check(sms.matches(beanbat, picked('ph-beast', 'rt-fax')),
	'two ticks in different groups are AND, and this row is both');
check(!sms.matches(beanbat, picked('ph-beast', 'rt-mimic')),
	'AND across groups really excludes: beast, but no extraction');

// The whole reason the route tokens were renamed. Spelt as unrelated words they were a group
// each, so two together asked for a monster that could be faxed AND could not.
const onlyBank = row('rt-mimic ph-dude el-none');
check(sms.matches(beanbat, picked('rt-fax', 'rt-mimic'))
	&& sms.matches(onlyBank, picked('rt-fax', 'rt-mimic')),
	'ticking two routes shows rows with either, not rows with both');

// A wish is the third route and shares that group, so it ORs with the other two rather than
// narrowing them. The row below is one of the two dozen a wish alone reaches.
const wishOnly = row('rt-wish ph-construct el-none');
check(sms.matches(wishOnly, picked('rt-wish')), 'a wish-only row matches the wish tick');
check(!sms.matches(wishOnly, picked('rt-fax')), 'and not the fax tick');
check(sms.matches(wishOnly, picked('rt-fax', 'rt-wish'))
	&& sms.matches(beanbat, picked('rt-fax', 'rt-wish')),
	'fax OR wish shows both kinds, which is the point of one group for three routes');
check(!sms.matches(wishOnly, picked('rt-wish', 'ph-beast')),
	'and a phylum still narrows it, because that is a different group');

// A token must match whole. Without the padding, " ph-beast " would be found inside
// " ph-beast-thing " and a filter would quietly show rows it was never asked for.
check(!sms.matches(row('ph-beastly-thing'), picked('ph-beast')),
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
['ph', 'el', 'zg', 'bc', 'fl'].forEach((p) => written.add(p));
const known = new Set(['rt', 'ph', 'el', 'zg', 'bc', 'fl']);
const strays = Array.from(written).filter((g) => !known.has(g));
check(strays.length === 0, 'every filter prefix the page writes is one of ours'
	+ (strays.length ? ' -- stray: ' + strays.join(', ') : ''));
check(written.has('rt'), 'and the route prefix is among them, so the group really exists');

// Each prefix the script is told about is one the stylesheet or the page actually uses, so a
// prefix cannot be renamed in one file and left behind in the other.
known.forEach(function (p) {
	check(page.indexOf('"' + ' ' + p + '-') > 0 || page.indexOf("'" + p + "-") > 0,
		"the page writes a " + p + "- token");
});

console.log(failed === 0 ? 'all checks passed' : failed + ' check(s) FAILED');
process.exit(failed === 0 ? 0 : 1);
