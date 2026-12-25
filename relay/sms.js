/* sms.js -- filtering, sorting, searching and the detail panel.
 *
 * Every fact is already in the page: each row carries its filter tokens in data-f and everything
 * the find box looks through in data-s, and the whole catalogue's details sit in one JSON block
 * at the end. So nothing here fetches anything except the one Refresh button, and opening a row
 * is a lookup rather than a request.
 *
 * The rule worth stating: with ~1,450 rows, anything that touches every row on every keystroke
 * has to be cheap. Filtering is a substring test over two short strings per row; it is not a
 * re-render, and no row is ever rebuilt.
 */
/* The parts that need no document are out here and exported when something requires this file,
 * so `node tests/sms.test.js` can check them without a browser. Everything below needs a
 * document and only runs in one. */
var smsPure = (function () {
	'use strict';

	/* A tick's group is the word before its first dash. Within a group any one tick is enough;
	 * across groups all must hold. That is the whole filter rule, and it is why every tick in one
	 * visual group has to share a prefix: the four route ticks spelt as four unrelated words --
	 * fx1, mm1, route0 -- were four groups to this, so ticking two of them asked for a monster
	 * that was both and showed an empty table. */
	function groupOf(value) {
		var dash = value.indexOf('-');
		return dash < 0 ? value : value.substring(0, dash);
	}

	/* `facets` is the row's data-f, already padded with a space at each end, so a test for
	 * " ph-beast " cannot match the middle of " ph-beast-thing ". */
	function matches(facets, groups) {
		var keys = Object.keys(groups);
		for (var k = 0; k < keys.length; k += 1) {
			var any = groups[keys[k]];
			var hit = false;
			for (var j = 0; !hit && j < any.length; j += 1) {
				hit = facets.indexOf(' ' + any[j] + ' ') >= 0;
			}
			if (!hit) return false;
		}
		return true;
	}

	/* The mimic column sorts by how useful its answer is, not alphabetically: ready first, then
	 * how far off it is, then the ones the bank does not carry, then the ones this page has not
	 * been told about. Alphabetically that order is "?", "no", "yes", which is no order at all. */
	function mimicOrder(text) {
		if (text === 'yes') return -1;
		if (text === '?') return 1e9;
		if (text === 'no') return 1e8;
		return Number(text.replace(/[^0-9]/g, '')) || 0;
	}

	/* --- what a kill is worth -------------------------------------------------------------- */

	/* A row's drops, as the Meat columns read them out of the data-d attribute:
	 * flag:rate:price:mafiaPrice per drop, pipe between. See smsDropPack for why the column has
	 * its own copy rather than waiting on the big JSON block. */
	function unpack(packed) {
		if (!packed) return [];
		return packed.split('|').map(function (one) {
			var bits = one.split(':');
			var price = Number(bits[2]) || 0;
			return {
				flag: bits[0],
				rate: Number(bits[1]) || 0,
				/* The page's own price, which is Irrat's unless its file had none for the
				 * item. */
				price: price,
				/* KoLmafia's, written only when it differs -- so an empty or absent fourth
				 * field means the two sources agree, not that there is no price. Reading it as
				 * 0 would zero the Meat columns for 36% of drops the moment the tick went on.
				 * It is written empty rather than left off only when a count follows it, which
				 * needs the place held. */
				priceMafia: bits[3] === '' || bits[3] === undefined ? price
					: Number(bits[3]) || 0,
				/* The count is written only when it is not 1, so a missing fifth field is
				 * not a missing answer -- it is the ordinary drop that gives one. */
				each: Number(bits[4]) || 1,
				/* How many sold in the last week, and NULL where nobody counted -- Irrat's
				 * file has no row for the item at all. Not 0, which is a real and common
				 * answer meaning it is listed and nothing moved. liquidShare has to tell
				 * those apart, and `Number('') || 0` would quietly make them the same. */
				sold: bits[5] === '' || bits[5] === undefined ? null : Number(bits[5]) || 0
			};
		});
	}

	/* Which of a drop's two prices a given source means. One function, so the columns, the panel
	 * and the tests cannot come to different views of what "mafia" means. */
	function priceAt(drop, source) {
		return source === 'mafia' ? drop.priceMafia : drop.price;
	}

	/* The chance of one drop landing on one kill at a given +item%, exactly as KoLmafia's own
	 * AreaCombatData works it out for the zone display: rate x (100 + item) / 100, capped at
	 * 100%, and never below 0 however far +item goes negative.
	 *
	 * null means "you do not get this by killing it, or nobody knows how often", and each flag
	 * that returns null is a different reason:
	 *   p   pickpocket only -- it never falls off the corpse. +pickpocket moves it, not +item.
	 *   a   an Accordion Thief steals it mid-fight; it is not a drop at all.
	 *   0   KoLmafia has no rate for it. That is not the same as a rate of nothing, which is why
	 *       it cannot be counted as zero and quietly folded in.
	 * A rate of 0 means the same thing whatever the flag is -- mafia prints "unknown drop rate"
	 * for a conditional one too -- so it is caught here rather than per flag.
	 *
	 * `f` is countable but takes NO modifier: mafia prints "(no modifiers)" beside it, and these
	 * are the 0.33% boss gear drops, where scaling them by +item would overstate the richest
	 * rows on the page by whatever +item is set to. */
	function dropChance(flag, rate, itemPct) {
		if (flag === 'p' || flag === 'a' || flag === '0') return null;
		if (!(rate > 0)) return null;
		if (flag === 'f') return Math.min(rate, 100) / 100;
		return Math.min(rate * Math.max(0, 100 + itemPct) / 100, 100) / 100;
	}

	function skipReason(flag) {
		if (flag === 'p') return 'pickpocket';
		if (flag === 'a') return 'accordion';
		return 'rate';
	}

	/* How many of a drop you most likely walk away with after `kills` fights.
	 *
	 * The mean, kills * chance, is the wrong number to hand somebody planning a batch: 25 kills at
	 * a 0.1% rate is 0.025 of an item, and 0.025 of an item is not an item. What they want is the
	 * middle of the distribution, and for Binomial(n, p) the median is always floor(n*p) or
	 * ceil(n*p) -- so rounding picks the right one of the two. Checked against the exact median
	 * summed from the pmf over 64 rate/kill pairs: round is wrong 8 times and floor 15, and never
	 * by more than a single item. Rounding is also the kinder of the two at one kill, where floor
	 * would call a 60% drop nothing.
	 *
	 * `each` is how many of the item one dropping kill gives -- 3 for Krakrox the Barbarian's time
	 * residue, 10 for a range written 8-12. It multiplies the DROPS, and the two roundings are
	 * each the median of the thing they describe: how many of the kills dropped anything, and then
	 * how many items those kills handed over. Rounding chance * kills * each in one go would be
	 * treating the item total as the random variable, and it is not -- the dropping is. */
	function likelyCount(chance, kills, each) {
		var per = each > 0 ? each : 1;
		return Math.round(Math.round(chance * kills) * per);
	}

	/* What a given number of kills is worth in Meat -- twice, because there are two honest answers
	 * and they are answers to different questions.
	 *
	 * `mean` is kills * chance * price summed: what the drops average out to if you did this over
	 * and over, which is the number that prices a farming route but counts fractions of items you
	 * will never hold. `likely` counts whole drops only, which is what one batch of this size
	 * actually hands you. They diverge exactly where a rich item has a rate too small to show up:
	 * the Tin of Submardines is 1,113,299 against 2,200 at +250% and 25 kills, and all but 2,200
	 * of that is a 0.1% key nobody is going to see.
	 *
	 * `opt` is {item, kills, conditional, source}. `source` picks which of the two prices every
	 * drop carries is multiplied -- 'mafia' for KoLmafia's own stored ones, anything else for the
	 * page's default, Irrat's. Nothing else in here changes with it: the rates, the rounding and
	 * the skip reasons are the same arithmetic either way, so the two sources can disagree about
	 * a price and never about a chance.
	 *
	 * Conditional drops are left out unless asked for: they
	 * are 602 of the 3,861 drops here but 48% of all the Meat, because they are quest items with
	 * mall prices, and they only fall at all while their quest is open. Counting them by default
	 * would put a few hundred thousand Meat against monsters that, today, drop nothing of the
	 * sort. The tick is there because the other half of the time -- the quest IS open -- they are
	 * exactly what you faxed the thing for. */
	function killValue(drops, opt) {
		var mean = 0;
		var likely = 0;
		var skipped = {};
		/* The two columns do not leave out the same things, so they do not share a marker: a drop
		 * that rounds away is missing from `likely` alone. */
		var likelySkipped = {};
		drops.forEach(function (d) {
			if (d.flag === 'c' && !opt.conditional) {
				skipped.conditional = true;
				likelySkipped.conditional = true;
				return;
			}
			var chance = dropChance(d.flag, d.rate, opt.item);
			if (chance === null) {
				skipped[skipReason(d.flag)] = true;
				likelySkipped[skipReason(d.flag)] = true;
				return;
			}
			var each = d.each > 0 ? d.each : 1;
			/* Only a multidrop whose count we do not have gets the marker. KoLmafia tells a
			 * script the rate but never the count, so the count comes out of its own data file
			 * instead (see smsMultidrops) -- and when that is in hand there is nothing left to
			 * warn about. One is the floor, not the answer, and saying so about a row that is
			 * already counting 3 of the item would be a lie in the other direction. */
			if (d.flag === 'm' && each <= 1) {
				skipped.multi = true;
				likelySkipped.multi = true;
			}
			var price = priceAt(d, opt.source);
			mean += chance * opt.kills * each * price;
			var whole = likelyCount(chance, opt.kills, each);
			likely += whole * price;
			/* Only worth marking when there was Meat to lose: a drop nobody can sell rounding to
			 * nothing costs the reader nothing either. */
			if (whole === 0 && price > 0) likelySkipped.unlikely = true;
		});
		return {
			mean: mean,
			likely: likely,
			skipped: Object.keys(skipped).sort(),
			likelySkipped: Object.keys(likelySkipped).sort()
		};
	}

	/* --- whether the Meat is real -------------------------------------------------------- */

	/* A price is what one copy went for. It is not a promise that a second one will, and on this
	 * page that gap is wide: a drop worth 400,000 Meat with nothing sold all week prices a row at
	 * four hundred thousand it cannot be sold for. Irrat's file is the only source here that
	 * carries the sales count, which is why the highlight is on its tab and not KoLmafia's.
	 *
	 * BOTH thresholds are this one number, and they are the same number because they were asked
	 * for as one rule, not because 0.95 happens to suit two unrelated tests. A drop is liquid
	 * when a week's sales cover what you would collect; a row is highlighted when all but a
	 * twentieth of its Meat is in drops that are. */
	var LIQUID = 0.95;

	/* What share of a row's Likely Meat sits in drops that actually move.
	 *
	 * MEAT-WEIGHTED, not counted. Comparing a monster's total sales against its total expected
	 * drops reads as the obvious thing to do and hides exactly what this is for: the alielf has
	 * four countable drops, three of which move, and its totals -- 360 expected against 6,636
	 * sold -- clear the bar while the fourth never sells at all. Weighting by Meat asks the
	 * question the reader is actually asking, which is whether the figure in the Likely column
	 * is a figure they could realise, and it costs the dead drop nothing when the dead drop is
	 * worth nothing.
	 *
	 * The LIKELY count is what each drop is measured against, not the long-run mean, because the
	 * mean counts fractions of items nobody holds and nobody can sell. Both sides of the
	 * comparison are then whole items.
	 *
	 * A drop nobody counted CANNOT BE LIQUID. Irrat's file simply has no row for 179 rows' worth
	 * of drops here, and silence is not a sale -- but it is not a failure to sell either, so the
	 * two are reported apart and the panel says which it is.
	 *
	 * `opt` is killValue's, and every drop is admitted or skipped on exactly the same terms, so
	 * the share can never be a share of Meat the column did not count. */
	function liquidShare(drops, opt) {
		var meat = 0;
		var liquidMeat = 0;
		var dead = 0;
		var uncounted = 0;
		drops.forEach(function (d) {
			if (d.flag === 'c' && !opt.conditional) return;
			var chance = dropChance(d.flag, d.rate, opt.item);
			if (chance === null) return;
			var whole = likelyCount(chance, opt.kills, d.each);
			if (whole <= 0) return;
			/* A drop worth no Meat is no part of the Meat, so it neither helps nor hurts. 299
			 * of the drops here are untradeable items nobody can even autosell, and failing a
			 * row for one of those would be marking it down for a thing it was never credited
			 * with in the first place. */
			var worth = whole * priceAt(d, opt.source);
			if (worth <= 0) return;
			meat += worth;
			if (d.sold === null) { uncounted += 1; return; }
			if (d.sold >= LIQUID * whole) liquidMeat += worth;
			else dead += 1;
		});
		return {
			meat: meat,
			share: meat > 0 ? liquidMeat / meat : 0,
			/* No Meat at all is not liquid. There is nothing to realise, so there is nothing
			 * to be reassured about, and a row of dashes lighting up green would read as a
			 * recommendation. */
			liquid: meat > 0 && liquidMeat >= LIQUID * meat,
			dead: dead,
			uncounted: uncounted
		};
	}

	/* Whether one drop's week of sales covers what this many kills would hand you -- the same
	 * test liquidShare makes, exported so the panel can mark the drops it failed on without
	 * making the test a second time in different words. null where nobody counted. */
	function dropLiquid(sold, whole) {
		if (sold === null || sold === undefined) return null;
		return sold >= LIQUID * whole;
	}

	var SKIP_WORDS = {
		conditional: 'conditional drops are left out',
		pickpocket: 'a pickpocket-only drop is left out',
		accordion: 'an accordion steal is left out',
		rate: 'a drop whose rate KoLmafia does not know is left out',
		multi: 'a multidrop with no count in the data is counted as one, and it gives several',
		unlikely: 'a drop too rare to show up in this many kills is left out, and Long run has it'
	};

	/* Why a row is worth more than its number says, in words, for the marker's own tooltip.
	 * Empty when the number is the whole answer. */
	function skippedWords(skipped) {
		if (!skipped.length) return '';
		return 'Worth more than this: ' + skipped.map(function (k) {
			return SKIP_WORDS[k] || k;
		}).join('; ') + '.';
	}

	/* Meat with thousand separators, grouped by hand rather than by toLocaleString so the page
	 * reads the same whatever locale the browser is set to and the tests can pin it. */
	function meatText(n) {
		var whole = String(Math.round(n));
		var out = '';
		while (whole.length > 3) {
			out = ',' + whole.slice(-3) + out;
			whole = whole.slice(0, -3);
		}
		return whole + out;
	}

	/* How many of a thing a plan expects, written so it cannot contradict the Meat beside it.
	 *
	 * Two decimals is right in the middle of the range and wrong at both ends. A 0.1% drop over
	 * one kill is 0.001 of an item, which to two decimals is "0" -- printed next to 44,444 Meat
	 * of expected value, which is the panel disagreeing with itself about the single richest
	 * drop on the page. Below one, two significant figures instead; above a hundred, no
	 * decimals, because there the fraction is noise. */
	function countText(n) {
		if (n >= 100) return meatText(n);
		if (n === 0) return '0';
		if (n >= 1) return String(Number(n.toFixed(2)));
		return String(Number(n.toPrecision(2)));
	}

	/* A rate as the data has it, with the trailing zeros off: 25.00 reads "25" and 0.33 reads
	 * "0.33". Both halves of the page carry the rate to two decimals, which is exact -- no drop
	 * in KoLmafia's data has a third -- and printing it to one would show 0.3% beside a number
	 * worked out from 0.33%, which is the page disagreeing with itself in public. */
	function rateText(rate) {
		return rate.toFixed(2).replace(/0+$/, '').replace(/\.$/, '');
	}

	function esc(text) {
		return String(text).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
	}

	/* Monster Manuel's own icons, and its own words for them.
	 *
	 * A Manuel entry is the monster's picture, three numbers down the middle with an icon each,
	 * three flavour icons beside them -- phylum, element, initiative -- and its facts as a list
	 * to the right. The panel is built that way now (see manuelGrid), so these maps are what it
	 * is built from. Both columns were read off the real Manuel, questlog.php?which=6, rather
	 * than guessed: that is why the element titles carry their weaknesses word for word, two
	 * spaces after the stop and all, and why the articles are uneven -- "a Beast", "an Orc",
	 * "Undead" with none at all. Every phylum in the game is here; mer-kin is the only one no
	 * page in that sample reached, so its wording follows the pattern its icon file does.
	 *
	 * The files are KoLmafia's own /images/itemimages/, where the monster pictures already come
	 * from, so none of this fetches anything or needs a CDN. */
	var MANUEL_PHYLUM = {
		beast: ['beastflavor', 'This monster is a Beast'],
		bug: ['stinkbug', 'This monster is a Bug'],
		constellation: ['star', 'This monster is a Constellation'],
		construct: ['sprocket', 'This monster is a Construct'],
		demon: ['demonflavor', 'This monster is a Demon'],
		dude: ['happy', 'This monster is a Dude'],
		elemental: ['rrainbow', 'This monster is an Elemental'],
		elf: ['elfflavor', 'This monster is an Elf'],
		fish: ['fish', 'This monster is a Fish'],
		goblin: ['goblinflavor', 'This monster is a Goblin'],
		hippy: ['hippyflavor', 'This monster is a Hippy'],
		hobo: ['hoboflavor', 'This monster is a Hobo'],
		horror: ['skull', 'This monster is a Horror'],
		humanoid: ['statue', 'This monster is a Humanoid'],
		'mer-kin': ['merkinflavor', 'This monster is a Mer-kin'],
		orc: ['frattyflavor', 'This monster is an Orc'],
		penguin: ['bowtie', 'This monster is a Penguin'],
		pirate: ['pirateflavor', 'This monster is a Pirate'],
		plant: ['leafflavor', 'This monster is a Plant'],
		slime: ['sebashield', 'This monster is a Slime'],
		undead: ['spookyflavor', 'This monster is Undead'],
		weird: ['weirdflavor', 'This monster is Weird']
	};
	var MANUEL_ELEMENT = {
		none: ['circle', 'This monster has no particular elemental alignment.'],
		cold: ['snowflake', 'This monster is Cold.  Cold is weak against Hot and Spooky.'],
		hot: ['fire', 'This monster is Hot.  Hot is weak against Sleaze and Stench.'],
		sleaze: ['wink', 'This monster is Sleazy.  Sleaze is weak against Cold and Spooky.'],
		spooky: ['skull', 'This monster is Spooky.  Spooky is weak against Hot and Stench.'],
		stench: ['stench', 'This monster is Stinky.  Stench is weak against Cold and Sleaze.']
	};

	/* {icon, title} for a flavour cell, or null when the game has no icon for the value -- a
	 * phylum KoLmafia knows and the Manuel has never had an entry for leaves the cell empty
	 * rather than inventing a picture for it. */
	function manuelPhylum(phylum) {
		var row = MANUEL_PHYLUM[String(phylum || '').toLowerCase()];
		return row ? { icon: row[0], title: row[1] } : null;
	}
	function manuelElement(element) {
		var key = String(element || '').toLowerCase();
		var row = MANUEL_ELEMENT[key === '' ? 'none' : key];
		return row ? { icon: row[0], title: row[1] } : null;
	}
	/* The Manuel's three initiative states and its own thresholds: 10000 always wins, -10000
	 * never does, and everything between is the percentage, signed the way the game writes it. */
	function manuelInit(init) {
		var n = Number(init);
		if (init === '' || init === null || !isFinite(n)) return null;
		if (n >= 10000) return { icon: 'lightningbolt', title: 'Always wins initiative' };
		if (n <= -10000) return { icon: 'snail', title: 'Never wins initiative' };
		return { icon: 'watch', title: 'Initiative ' + (n >= 0 ? '+' : '') + n + '%' };
	}

	function wikiHref(name) {
		return 'https://wiki.kingdomofloathing.com/index.php?go=Go&search=' + encodeURIComponent(name);
	}

	/* --- the Manuel entry, which both pages draw ------------------------------------------- */

	/* Out here rather than in the page half below, because BOTH pages open a panel on a monster
	 * and a reader moving between them should meet the same entry: the same picture at the same
	 * size, the same facts in the same order, the same badges. Two copies would be two entries
	 * within a month -- which is what the first version of Meowster Thief's panel already
	 * was, down to a 30px picture and a different word for the same fact.
	 *
	 * Pure string building, so it belongs here with the rest of smsPure and is testable under
	 * node: nothing in it touches the document, and what it returns is html the caller puts in.
	 * What each page keeps for itself is what sits BELOW the head -- its own drops table, which
	 * is the one part the two genuinely disagree about. */

	/* One labelled fact: the label in bold, the answer plain beside it, and "none" for a value
	 * the monster has not got -- a line that says none is an answer, where a line that is simply
	 * missing is a reader wondering whether the page forgot. The bold is on the label so the
	 * column of them reads as a column; the answers vary in length and a bold one made each line
	 * look like a heading of its own.
	 * The value is already escaped by the caller, since some of them carry a span of their own. */
	function factLine(out, label, value) {
		out.push('<p class="sms-fline"><b>' + esc(label) + ':</b> ' + (value
			|| '<span class="sms-none">none</span>') + '</p>');
	}

	/* One of the Manuel's icons, with the Manuel's own words on it. alt as well as title, both
	 * the same text, exactly as the game's own entry writes them: the title is the only thing
	 * that says what an icon means, and on a touch screen there is no hover to read it with. */
	function manuelImg(file, words) {
		return '<img src="/images/itemimages/' + esc(file) + '.gif" width="30" height="30"'
			+ ' alt="' + esc(words) + '" title="' + esc(words) + '" loading="lazy">';
	}

	/* The Manuel's stat grid, and only what the Manuel puts in it: three numbers down the left
	 * with an icon each, and a flavour icon beside them -- phylum, element, initiative. The
	 * Meat had a fourth row here with the game's meat icon on it, which made the Meat the
	 * loudest thing in the panel; it is a line in the text now, where the fight page keeps it.
	 * A flavour the game has no icon for leaves its cell empty rather than inventing a picture,
	 * so the numbers stay in a column either way. */
	function manuelGrid(e) {
		var rows = [
			['nicesword', 'Attack Power', e.atk, manuelPhylum(e.ph)],
			['whiteshield', 'Defence', e.def, manuelElement(e.el)],
			['hp', 'Hit Points', e.hp, manuelInit(e.init)]
		];
		var out = ['<div class="sms-manuel-grid">'];
		rows.forEach(function (r) {
			out.push('<div class="sms-stat">' + manuelImg(r[0], r[1])
				+ '<b>' + esc(r[2]) + '</b></div>');
			out.push('<div class="sms-flavor">'
				+ (r[3] ? manuelImg(r[3].icon, r[3].title) : '') + '</div>');
		});
		out.push('</div>');
		return out.join('');
	}

	/* The whole head: the monster's picture, its name and facts, then the badges.
	 *
	 * Laid out like the fight page in the relay browser, which is itself the Manuel's own entry
	 * rearranged: picture, words, numbers -- the words in the middle, where a reader's eye lands
	 * first, rather than behind a column of icons.
	 *
	 * The numbers are what you would face NOW -- a scaling monster's attack computed for the
	 * character reading the page, not the flat figure in the data file -- which is the number
	 * that decides whether a fight is worth starting.
	 *
	 * `extra` is each page's own facts, as [label, html] pairs appended after the shared ones:
	 * the summoning page has none, and Meowster Thief adds how you would meet the monster and
	 * whether it is an ultra-rare, both of which are columns next door and have nowhere else to
	 * go here. Anything in it is already escaped, like every other value passed to factLine. */
	function manuelHead(e, extra) {
		var out = ['<div class="sms-manuel">'];
		out.push('<img class="sms-manuel-pic" src="/images/adventureimages/' + esc(e.img)
			+ '" alt="">');
		/* 99999 is not a number, it is KoLmafia saying it has none. That is the two dozen old
		 * Sorceress' Tower stairs monsters, retired from the game and beaten with the right
		 * item rather than fought, which is why the data has no attack worth printing. Checked
		 * against the wiki, all 24 of them. Printing 100080 for those says the opposite of what
		 * is true, so those get no grid at all and the explanation becomes the first line. */
		var numbered = e.atk < 99999 && e.hp < 99999;
		out.push('<div class="sms-manuel-text">');
		out.push('<h2 id="sms-modal-name"><a class="sms-wiki" target="_blank"'
			+ ' referrerpolicy="no-referrer" href="' + esc(e.wiki || wikiHref(e.n)) + '">'
			+ esc(e.n) + '</a></h2>');
		/* The facts are label-and-value lines, the way the fight page writes them: every one of
		 * them answers a question the reader arrived with, and a question deserves the same
		 * shape of answer whether it is a number, a range or a yes. They were Manuel-style
		 * bullets, and the Meat was not one of them, so the block read as a list with a stray
		 * line under it -- half bulleted is worse than either. */
		if (!numbered) {
			out.push('<p class="sms-none">KoLmafia has no real numbers for this one. It is one'
				+ ' of the old Sorceress\' Tower stairs monsters, retired from the game, which a'
				+ ' wish still reaches \u2014 those were beaten with the right item rather than'
				+ ' in a straight fight.</p>');
		}
		/* The sub-type is KoLmafia's own, not a phylum: a ghost, a skeleton, a snake. 126 rows
		 * carry one and it is the kind of thing a banish or a tracker cares about, so it stays
		 * even though the phylum and the element have gone -- those two are what the icons
		 * beside them say, and saying it twice is what this entry no longer does. */
		if (e.st && e.st.length) factLine(out, 'Sub-type', esc(e.st.join(', ')));
		/* The summoning page has no boss in it -- a boss is not copyable and a wish will not
		 * name one -- and Meowster Thief leaves them out because a heist cannot take their
		 * drops. So this line is here for the day one becomes reachable, not for show. */
		if (e.boss) factLine(out, 'Boss', 'Yes');
		/* Yes and No rather than a line that is there or missing: on the monsters that cannot
		 * be instakilled, the absence of a line is the one thing a reader must not have to
		 * notice. */
		factLine(out, 'Instakill', e.ik ? 'Yes' : 'No');
		factLine(out, 'BofA', e.fact
			? esc(e.fact) + (e.fk ? ' <span class="sms-chips">(' + esc(e.fk) + ')</span>' : '')
			: null);
		/* The Meat in words here rather than as a fourth badge: it is a range more often than
		 * not, and a 30px icon made the one number nobody came here for the loudest thing in
		 * the panel. The fight page writes it as a line too. */
		factLine(out, 'Meat', e.mh > 0 ? esc(e.ml === e.mh ? e.ml : e.ml + '\u2013' + e.mh) : null);
		(extra || []).forEach(function (pair) { factLine(out, pair[0], pair[1]); });
		out.push('</div>');
		if (numbered) out.push(manuelGrid(e));
		out.push('</div>');
		return out.join('');
	}

	/* Where it lives, under its own heading. `nowhere` is the page's own sentence for a monster
	 * with no zone at all, because the two pages mean different things by it: next door a summon
	 * is the only way to meet one, and on a page about robbing whatever you walked into, a
	 * monster no route reaches either cannot be met at all. */
	function whereItLives(e, nowhere) {
		var out = ['<h3>Where It Lives</h3>'];
		if (e.z && e.z.length) {
			out.push('<p class="sms-chips">' + esc(e.z.join(' \u00b7 ')) + '</p>');
			if (e.g && e.g.length) {
				out.push('<p class="sms-chips">in ' + esc(e.g.join(', ')) + '</p>');
			}
		} else {
			out.push('<p class="sms-none">' + nowhere + '</p>');
		}
		/* Said here rather than left to the zone names: a reader who does not recognise
		 * "Christmas 2017" as gone from the game cannot tell this row from a live one. */
		if (e.ret) {
			out.push('<p class="sms-none">Retired from the game \u2014 whatever it says'
				+ ' above is where it used to live.</p>');
		}
		return out.join('');
	}

	return {
		groupOf: groupOf,
		matches: matches,
		mimicOrder: mimicOrder,
		unpack: unpack,
		priceAt: priceAt,
		dropChance: dropChance,
		likelyCount: likelyCount,
		killValue: killValue,
		liquidShare: liquidShare,
		dropLiquid: dropLiquid,
		skippedWords: skippedWords,
		meatText: meatText,
		countText: countText,
		rateText: rateText,
		manuelPhylum: manuelPhylum,
		manuelElement: manuelElement,
		manuelInit: manuelInit,
		esc: esc,
		wikiHref: wikiHref,
		manuelHead: manuelHead,
		whereItLives: whereItLives
	};
}());

if (typeof module !== 'undefined' && module.exports) module.exports = smsPure;

/* --- the wiki, in one window ------------------------------------------------------------------
 *
 * wikiHref() above says what a link POINTS AT -- MediaWiki's "go" behaviour, where an exact title
 * opens the article and anything else falls back to the search results. This is where it OPENS.
 *
 * ONE WINDOW, REUSED, AND THE NAME IS WHAT REUSES IT. target="_blank" stacks up a tab per thing
 * looked at, which on a page listing 585 monsters is a tab for every one you were curious about
 * and a cleanup job afterwards. A named window navigates in place instead.
 *
 * NOT rel="noopener" -- and not rel="noreferrer", which implies it. noopener is defined to force a
 * fresh browsing context, so setting it is exactly the reuse being asked for, cancelled. Clearing
 * `opener` on the window we just opened does that half of the job, since the wiki then cannot reach
 * back through it, and leaves the name working. The Referer stays off by referrerpolicy, an
 * attribute on the link that governs the header and nothing else.
 *
 * A MODIFIED CLICK IS THE READER'S, not ours. This is delegated over every .sms-wiki on every page,
 * so it is in the way of cmd-click, ctrl-click, shift-click and the middle button -- and somebody
 * who asks for a new tab wants a new tab. Those fall through to the href untouched, which is also
 * why the href is always a real one rather than a "#" with a handler behind it.
 */
(function () {
	'use strict';
	if (typeof document === 'undefined') return;

	window.SMS_WIKI_WINDOW = 'kolwiki';

	/* false when the popup was blocked, so a caller with an href of its own can let the browser
	 * follow it instead of swallowing the click and showing nothing. */
	window.smsOpenWiki = function (url) {
		var opened = window.open(url, window.SMS_WIKI_WINDOW);
		if (!opened) return false;
		try { opened.opener = null; } catch (ignore) {}
		try { opened.focus(); } catch (ignore) {}
		return true;
	};

	document.addEventListener('click', function (event) {
		if (event.defaultPrevented) return;
		if (event.button !== 0) return;
		if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
		var a = event.target && event.target.closest ? event.target.closest('a.sms-wiki') : null;
		if (!a || !a.href) return;
		if (window.smsOpenWiki(a.href)) event.preventDefault();
	});
}());

/* --- an item's description, for both pages' panels ---------------------------------------------
 *
 * Outside either page's own half, on window, because both panels draw tables of item pictures
 * and the box behind them is the same box. The ids and classes stay sms- for the same reason
 * everything else shared is: the prefix means "this project", not "that page".
 *
 * A page gets this by calling smsDescribe.wire(container) once -- the container being whatever
 * it rewrites when a panel opens -- and by giving its pictures a .sms-desc link carrying
 * data-desc. Nothing else is needed; the box, its placement and everything that puts it away
 * are here. */
(function () {
	'use strict';
	if (typeof document === 'undefined') return;

	/* THE ITEM'S DESCRIPTION, IN A BOX THE PAGE DRAWS.
	 *
	 * The game opens these in a bare browser window, 400x200, with its own chrome and its own
	 * place on the screen. That is a worse answer than it looks: it is a second window to find
	 * and close for every item you glance at, it comes up behind the one you are reading on
	 * some setups, and a popup blocker eats it with no sign that anything was asked for. The
	 * reader wanted to know what the thing IS while deciding whether to steal it, which is a
	 * question a box beside the icon answers and a new window interrupts.
	 *
	 * The contents are the game's own, not a retelling: desc_item.php as KoL serves it, with
	 * its enchantments, its picture and its autosell exactly as written -- so nothing here can
	 * fall behind what an item actually does. Only two things come off it. The <script> KoL
	 * puts there resizes the window it expected to be in, and there is no such window. And the
	 * page comes wrapped in a whole document, of which #description is the part that is the
	 * description.
	 *
	 * Answers are kept once fetched. A reader comparing five drops on one monster will open
	 * the same two or three repeatedly, and a description does not change under them. A failed
	 * fetch is NOT kept, so a request that broke once gets another go rather than a permanent
	 * blank. */
	var described = {};
	var descBox = null;
	var descFor = null;

	function descElement() {
		if (descBox) return descBox;
		descBox = document.createElement('div');
		descBox.className = 'sms-desc-box';
		descBox.hidden = true;
		/* On the body rather than inside the panel: the panel scrolls and clips, and a box
		 * anchored to an icon near its bottom edge would be cut in half by the thing it is
		 * explaining. */
		document.body.appendChild(descBox);
		return descBox;
	}

	/* Beside the icon, and inside the window.
	 *
	 * Right of it where there is room, left of it where there is not, and nudged up off the
	 * bottom edge rather than hung over it -- so the box is always whole and always next to
	 * the thing it is about.
	 *
	 * position:fixed, so all of this is in viewport coordinates and no scroll offset comes
	 * into it. For the same reason the box closes on a scroll rather than trying to chase one. */
	function placeDesc(box, icon) {
		var at = icon.getBoundingClientRect();
		var w = box.offsetWidth;
		var h = box.offsetHeight;
		var gap = 8;
		var left = at.right + gap;
		if (left + w > window.innerWidth - gap) left = at.left - gap - w;
		if (left < gap) left = gap;
		var top = at.top;
		if (top + h > window.innerHeight - gap) top = window.innerHeight - gap - h;
		if (top < gap) top = gap;
		box.style.left = Math.round(left) + 'px';
		box.style.top = Math.round(top) + 'px';
	}

	function hideDesc() {
		if (!descBox || descBox.hidden) return;
		descBox.hidden = true;
		descBox.innerHTML = '';
		descFor = null;
	}

	function fillDesc(icon, url, html) {
		/* The reader may have moved on while this was in the air -- clicked another icon, or
		 * closed the box. Answering the question they are no longer asking would replace what
		 * they are reading with something they asked for two clicks ago. */
		if (descFor !== url) return;
		var box = descElement();
		box.innerHTML = html
			|| '<p class="sms-none">KoL would not say what this one is.</p>';
		box.hidden = false;
		placeDesc(box, icon);
	}

	/* WHICH OF KoL'S TWO DESCRIPTION PAGES THIS IS.
	 *
	 * An item and an effect are described by different pages taking differently named
	 * parameters, and nothing about a descid says which kind it belongs to -- so the icon
	 * says, with data-desc-kind, and an icon that says nothing is an item. That keeps every
	 * item icon already on the two older pages exactly as it was.
	 *
	 * Both pages come wrapped the same way, with #description holding the part that is the
	 * description, so everything below this is shared. */
	function descUrl(kind, descid) {
		if (kind === 'effect') {
			return '/desc_effect.php?whicheffect=' + encodeURIComponent(descid);
		}
		return '/desc_item.php?whichitem=' + encodeURIComponent(descid);
	}

	function showDesc(icon, descid) {
		var url = descUrl(icon.getAttribute('data-desc-kind'), descid);
		/* KEYED BY THE URL, NOT THE DESCID. Items and effects are two namespaces, and two
		 * things of different kinds sharing a descid would otherwise read as the same thing:
		 * the second would be answered out of the first one's cache, and clicking one after
		 * the other would look like the box refusing to open. */
		/* The same icon twice is a reader putting the box away. */
		if (descFor === url && descBox && !descBox.hidden) { hideDesc(); return; }
		descFor = url;
		if (described[url] !== undefined) { fillDesc(icon, url, described[url]); return; }

		var request = new XMLHttpRequest();
		request.open('GET', url, true);
		request.onreadystatechange = function () {
			if (request.readyState !== 4) return;
			var html = '';
			if (request.status === 200) {
				var page = document.createElement('div');
				page.innerHTML = request.responseText;
				var found = page.querySelector('#description');
				if (found) {
					var scripts = found.querySelectorAll('script');
					for (var i = 0; i < scripts.length; i++) {
						scripts[i].parentNode.removeChild(scripts[i]);
					}
					html = found.innerHTML;
				}
			}
			if (html) described[url] = html;
			fillDesc(icon, url, html);
		};
		request.send(null);
	}

	/* What a page has to do: hand over the element its panel rewrites. Delegated from there,
	 * because the contents are rebuilt on every open -- a listener bound to a picture is bound
	 * to a picture that will not exist a moment later. */
	window.smsDescribe = {
		wire: function (container) {
			container.addEventListener('click', function (e) {
				var a = e.target.closest ? e.target.closest('.sms-desc') : null;
				if (!a) return;
				e.preventDefault();
				/* The tap that opens a description is also a click on the page, and a click on
				 * the page is what puts one away. Without this the box would shut in the same
				 * gesture that asked for it. */
				e.stopPropagation();
				showDesc(a, a.getAttribute('data-desc'));
			});
		},
		hide: hideDesc,
		showing: function () { return !!(descBox && !descBox.hidden); }
	};

	/* A description goes away on anything that is not it: a click elsewhere, or a scroll, since
	 * it is placed in viewport coordinates and does not chase one. Escape and the panel closing
	 * are the page's, which knows what else is open behind this. */
	document.addEventListener('click', function (e) {
		if (!descBox || descBox.hidden) return;
		if (descBox.contains(e.target)) return;
		hideDesc();
	}, false);
	window.addEventListener('scroll', hideDesc, true);
}());


/* Guarded on this page's own table, not merely on there being a document. Meowster Thief loads
 * this file for smsPure -- the two pages price a drop, read a rate and write a number of Meat
 * through exactly the same arithmetic, which is the whole point of having it out here -- and
 * everything below assumes Summon my Summoner's markup from its first line. On any other page
 * sms-body is null and the next statement throws, taking that page's own script with it. */
if (typeof document !== 'undefined' && document.getElementById('sms-body')) (function () {
	'use strict';

	var body = document.getElementById('sms-body');
	var rows = Array.prototype.slice.call(body.querySelectorAll('.sms-row'));
	var find = document.getElementById('sms-find');
	/* The page's three section boxes, by the field each one is remembered in. "Box", never
	 * "panel", which on this page is the thing a row opens. */
	var BOXES = { head: 'sms-header', open: 'sms-filters', monsters: 'sms-monsters' };
	var said = document.getElementById('sms-said');
	var found = document.querySelector('.sms-found');
	var empty = document.getElementById('sms-empty');
	var modal = document.getElementById('sms-modal');
	var modalBody = document.getElementById('sms-modal-body');

	/* Every row's facts, in row order, parsed the first time a row is opened and not before: it
	 * is half a megabyte of JSON and most readers never open a row at all. One parse for the
	 * whole catalogue rather than one per row, which is why it is a script block and not 1,400
	 * data- attributes. */
	var facts = null;
	function factsFor(tr) {
		if (facts === null) {
			var tag = document.getElementById('sms-rows');
			try {
				facts = JSON.parse(tag.textContent);
			} catch (err) {
				facts = [];
			}
		}
		return facts[Number(tr.getAttribute('data-i'))] || null;
	}

	/* Which cell is which, by name. Declared up here rather than beside the sorting, because the
	 * Meat columns are written into their cells as well as sorted on. */
	var COLUMN = {
		name: 1, zone: 2, likely: 3, longrun: 4, fax: 5, wish: 6, mimic: 7, sword: 8
	};

	/* The facet tokens a row carries, read once and padded at both ends: see smsPure.matches.
	 * data-d is the drops the two Meat columns work from, unpacked once for the same reason.
	 *
	 * Both totals are seeded to 0 here and NOT left undefined, because the 127 rows that drop
	 * nothing never reach the loop that fills them in. An undefined total compares false against
	 * every number in both directions, so those rows would tie with everything, and a comparator
	 * that reports a tie between two rows it has already ordered differently makes the whole sort
	 * arbitrary -- not merely those 127 rows misplaced. It is a quiet failure: the column still
	 * looks sorted, with the real maximum buried hundreds of rows down. */
	rows.forEach(function (tr) {
		tr._f = ' ' + (tr.getAttribute('data-f') || '') + ' ';
		tr._s = tr.getAttribute('data-s') || '';
		tr._d = smsPure.unpack(tr.getAttribute('data-d') || '');
		tr._l = 0;
		tr._v = 0;
		/* The liquidity verdict, for the same reason the two totals are seeded: the rows that
		 * drop nothing never reach the loop that fills it in. */
		tr._q = null;
	});

	/* --- filtering ------------------------------------------------------------------------- */

	function wanted() {
		var groups = {};
		var n = 0;
		Array.prototype.forEach.call(document.querySelectorAll('.sms-f'), function (box) {
			if (!box.checked) return;
			var g = smsPure.groupOf(box.value);
			if (!groups[g]) groups[g] = [];
			groups[g].push(box.value);
			n += 1;
		});
		return { groups: groups, n: n };
	}

	function apply() {
		var want = wanted();
		var needle = find.value.trim().toLowerCase();
		var shown = 0;

		for (var i = 0; i < rows.length; i += 1) {
			var tr = rows[i];
			var ok = want.n === 0 || smsPure.matches(tr._f, want.groups);
			if (ok && needle !== '') ok = tr._s.indexOf(needle) >= 0;
			/* The hidden property, not a style attribute or a class: one assignment the browser
			 * can skip entirely when the value has not changed, which is most rows on most
			 * keystrokes. */
			tr.hidden = !ok;
			if (ok) shown += 1;
		}

		if (want.n > 0 || needle !== '') {
			found.textContent = shown + ' shown.';
			found.hidden = false;
		} else {
			found.hidden = true;
		}
		empty.hidden = shown > 0;
		/* An empty table has one cause worth naming. Asking for high sales volume on KoLmafia's
		 * prices is a question its feed cannot answer -- it has no sales column -- so every row
		 * fails and the reader is left with "Nothing matches that" after ticking something that
		 * clearly matched 252 rows a moment ago. The tick's own count says the same thing with
		 * an em dash, which is easy to miss beside an empty table. */
		if (shown === 0) {
			empty.textContent = (svBox && svBox.checked && mafiaIn.checked)
				? 'Nothing matches that. KoLmafia\u2019s prices carry no sales figures, so no '
					+ 'row can answer the sales filter \u2014 untick one of the two.'
				: 'Nothing matches that.';
		}
		stripe();
	}

	/* nth-child cannot see hidden rows, so the stripes would come out in pairs and gaps as soon
	 * as anything is filtered. Painted by hand over the rows actually showing. */
	function stripe() {
		var n = 0;
		for (var i = 0; i < rows.length; i += 1) {
			if (rows[i].hidden) continue;
			rows[i].classList.toggle('sms-odd', n % 2 === 1);
			n += 1;
		}
	}

	document.addEventListener('change', function (e) {
		if (!e.target || !e.target.classList.contains('sms-f')) return;
		apply();
		saveSoon();
	});

	var typing = null;
	find.addEventListener('input', function () {
		/* Coalesced: a fast typist outruns 1,450 substring tests and the field goes sticky. */
		if (typing) clearTimeout(typing);
		typing = setTimeout(apply, 60);
	});

	/* Each box opens and shuts by itself -- they are <details> and their bars are summaries --
	 * so there is nothing here to make them work. This only remembers which way each was left. */
	Object.keys(BOXES).forEach(function (field) {
		var box = document.getElementById(BOXES[field]);
		if (box) box.addEventListener('toggle', saveSoon);
	});

	document.getElementById('sms-clear').addEventListener('click', function () {
		Array.prototype.forEach.call(document.querySelectorAll('.sms-f'), function (box) {
			box.checked = false;
		});
		find.value = '';
		apply();
		saveSoon();
	});

	/* --- the Meat columns ----------------------------------------------------------------- */

	/* Two numbers the reader sets -- how much +item they will be wearing, and how many kills they
	 * mean to get out of the monster -- and the column says what that is worth in Meat. Worked
	 * out here on every change rather than server-side, so changing either number is instant and
	 * costs no request; the prices and rates behind it came with the page. */
	var itemIn = document.getElementById('sms-item');
	var killsIn = document.getElementById('sms-kills');
	/* The sales tick and its live count: the count is the only one on the page the server cannot
	 * write, since it depends on the toolbar. See value(). */
	var svBox = document.querySelector('.sms-f[value="sv-high"]');
	var svCount = document.getElementById('sms-count-sv-high');
	var condIn = document.getElementById('sms-cond');
	var mafiaIn = document.getElementById('sms-mafia-prices');

	var STORE = 'sms-worth';

	/* Remembered in KoLmafia's own preferences, which is where this moved to from the browser's
	 * localStorage. A preference follows the CHARACTER rather than the browser, so the page
	 * opens the way it was left in a second window, in another browser and in KoLmafia's own --
	 * where three localStorages were three different memories of one page -- and a person can
	 * read and change it in KoLmafia itself.
	 *
	 * NOTHING IS READ HERE. Every remembered value is already in the HTML: the ticks ticked, the
	 * numbers in their fields, each box open or shut. The page wrote them in from the same
	 * preferences while it drew (see smsBoxStart and smsFilters), which is what keeps the reader
	 * from watching the page change its mind a moment after it appears.
	 *
	 * Coalesced, because a save is a request and a reader ticking five places in a row is five
	 * changes with one answer -- and the toolbar's own `input` events would otherwise fire one
	 * per keystroke. */
	var saving = null;
	function saveSoon() {
		if (saving) clearTimeout(saving);
		saving = setTimeout(saveNow, 400);
	}

	function tickedNow() {
		var on = [];
		Array.prototype.forEach.call(document.querySelectorAll('.sms-f'), function (box) {
			if (box.checked) on.push(box.value);
		});
		return on.join(' ');
	}

	function saveNow() {
		var opt = options();
		var url = '/sms_prefs.ash?pwd=' + encodeURIComponent(smsPwd)
			+ '&ticks=' + encodeURIComponent(tickedNow())
			+ '&item=' + encodeURIComponent(String(opt.item))
			+ '&kills=' + encodeURIComponent(String(opt.kills))
			+ '&cond=' + (opt.conditional ? '1' : '0')
			+ '&source=' + encodeURIComponent(opt.source);
		Object.keys(BOXES).forEach(function (field) {
			var box = document.getElementById(BOXES[field]);
			if (box) url += '&' + field + '=' + (box.open ? '1' : '0');
		});
		/* A save that does not happen costs the memory and nothing else. There is nothing worth
		 * telling a reader about a settings file, and nothing to retry that their next change
		 * will not retry anyway. */
		try {
			fetch(url, { credentials: 'same-origin' }).catch(function () {});
		} catch (err) {
			/* No fetch, no memory. */
		}
	}

	/* The one time the old browser memory is read: a reader who had already set these numbers
	 * before they moved into preferences should not come back to an empty page and have to
	 * remember what they had typed. Runs only when nothing has ever been saved the new way, and
	 * takes its own key away afterwards, so it happens once per browser and never again. */
	function bridgeOldSettings() {
		if (typeof smsRemembered !== 'undefined' && smsRemembered) return;
		var was = null;
		try {
			was = JSON.parse(window.localStorage.getItem(STORE));
		} catch (err) {
			return;
		}
		if (!was) return;
		if (typeof was.item === 'number') itemIn.value = String(was.item);
		if (typeof was.kills === 'number') killsIn.value = String(was.kills);
		condIn.checked = !!was.conditional;
		/* Never un-tick a DISABLED tick. The page ticks and disables it when Irrat's prices are
		 * not installed, and a remembered 'irrat' from a machine that had them would otherwise
		 * set the page to a source it has not got. */
		if (!mafiaIn.disabled) mafiaIn.checked = was.source === 'mafia';
		try {
			window.localStorage.removeItem(STORE);
		} catch (err) {
			/* Left behind, and read once more next time: no worse than this call not happening. */
		}
		value();
		saveNow();
	}

	function options() {
		var item = Number(itemIn.value);
		var kills = Number(killsIn.value);
		return {
			item: isFinite(item) ? item : 0,
			kills: isFinite(kills) && kills > 0 ? Math.floor(kills) : 0,
			conditional: condIn.checked,
			source: mafiaIn.checked ? 'mafia' : 'irrat'
		};
	}

	/* A number and, where it understates, the marker that says so. The marker is the honest half
	 * of both columns: a row whose only drop has no known rate would otherwise read a flat 0,
	 * which says "worthless" when the truth is "nobody has measured it". The two columns get
	 * their own marker text because they leave out different things. */
	function worthCell(meat, skipped) {
		var words = smsPure.skippedWords(skipped);
		return smsPure.meatText(meat) + (words
			? ' <span class="sms-plus" title="' + smsPure.esc(words) + '">+</span>'
			: '');
	}

	/* The sales tick is the one filter whose answer is not in the page.
	 *
	 * Every other tick tests a token the server wrote into data-f, because every other tick asks
	 * something that is true of the monster however the toolbar is set. This one asks whether
	 * the Meat THIS reader would collect, at THIS +item over THIS many kills, is in drops that
	 * move -- so it changes under a keystroke, and 1,205 rows change with it.
	 *
	 * Rather than special-case it in apply(), value() writes the token into the row's own facets
	 * as the answer changes. The filter rule then stays exactly one rule, matches() needs to know
	 * nothing about any of this, and a row cannot be shown by a token that stopped being true
	 * three keystrokes ago. SV_TOKEN is spelt once here and once in the ASH that draws the tick;
	 * tests/sms.test.js pins that the two agree, the same way it pins the flag tokens. */
	var SV_TOKEN = 'sv-high';

	function markLiquid(tr, liquid) {
		var had = tr._f.indexOf(' ' + SV_TOKEN + ' ') >= 0;
		if (had === liquid) return;
		tr._f = liquid ? tr._f + SV_TOKEN + ' '
			: tr._f.replace(' ' + SV_TOKEN + ' ', ' ');
		tr.classList.toggle('sms-liquid', liquid);
	}

	function value() {
		var opt = options();
		/* Irrat's file is the only source carrying a sales count, so on KoLmafia's tab there is
		 * no answer to give. Every row is unmarked rather than wrongly marked, and the tick says
		 * why -- see the label the ASH writes. */
		var canTell = opt.source !== 'mafia';
		var liquidRows = 0;
		for (var i = 0; i < rows.length; i += 1) {
			var tr = rows[i];
			if (!tr._d.length) continue;
			var got = smsPure.killValue(tr._d, opt);
			tr._l = got.likely;
			tr._v = got.mean;
			tr.cells[COLUMN.likely].innerHTML = worthCell(got.likely, got.likelySkipped);
			tr.cells[COLUMN.longrun].innerHTML = worthCell(got.mean, got.skipped);
			var q = canTell ? smsPure.liquidShare(tr._d, opt) : null;
			tr._q = q;
			markLiquid(tr, !!(q && q.liquid));
			if (q && q.liquid) liquidRows += 1;
		}
		if (svCount) svCount.textContent = canTell ? String(liquidRows) : '\u2014';
		/* Only when the tick is on. value() runs on every keystroke of +item and kills, and a
		 * second pass over 1,468 rows to re-test filters nobody asked for is the kind of work
		 * this page is careful not to do. With the tick off, no row's visibility can have
		 * changed. */
		if (svBox && svBox.checked) apply();
	}

	/* Re-priced at once, remembered a moment later: value() runs on every keystroke and the
	 * save is coalesced behind it, so typing "250" is one request rather than three. */
	function valueAndSave() {
		value();
		saveSoon();
	}

	[itemIn, killsIn, condIn, mafiaIn].forEach(function (el) {
		el.addEventListener('input', valueAndSave);
		el.addEventListener('change', valueAndSave);
	});

	/* --- sorting --------------------------------------------------------------------------- */

	/* Sorted by moving the existing rows, never by rebuilding them: a row holds its parsed JSON
	 * and its open/closed state, and a rebuild would throw both away. */
	var sortKey = '';
	var sortDown = false;

	function cellText(tr, n) {
		var td = tr.cells[n];
		return td ? td.textContent.trim().toLowerCase() : '';
	}

	function valueOf(tr, key) {
		/* Off the row, not off the cell: the cell says "1,000,000 +" and the number behind it is
		 * already to hand. */
		if (key === 'likely') return tr._l;
		if (key === 'longrun') return tr._v;
		/* The samples count is in the row's JSON, but the cell already says it, so the cell
		 * is read and nothing is parsed. */
		if (key === 'mimic') return smsPure.mimicOrder(cellText(tr, COLUMN.mimic));
		if (key === 'fax') return cellText(tr, COLUMN.fax) === 'yes' ? 0 : 1;
		if (key === 'wish') return cellText(tr, COLUMN.wish) === 'yes' ? 0 : 1;
		if (key === 'sword') return cellText(tr, COLUMN.sword) === 'yes' ? 0 : 1;
		return cellText(tr, COLUMN[key] || 1);
	}

	function sortBy(key) {
		if (sortKey === key) {
			sortDown = !sortDown;
		} else {
			sortKey = key;
			/* Both Meat columns open richest-first. Ascending would answer "which of these is
			 * worth nothing", which is nobody's first question about a column of Meat. */
			sortDown = key === 'likely' || key === 'longrun';
		}
		var sorted = rows.slice().sort(function (a, b) {
			var x = valueOf(a, key);
			var y = valueOf(b, key);
			if (x < y) return sortDown ? 1 : -1;
			if (x > y) return sortDown ? -1 : 1;
			/* The name breaks every tie, so two runs of the same sort give the same order. */
			return cellText(a, COLUMN.name) < cellText(b, COLUMN.name) ? -1 : 1;
		});
		var frag = document.createDocumentFragment();
		sorted.forEach(function (tr) { frag.appendChild(tr); });
		body.appendChild(frag);
		rows = sorted;
		Array.prototype.forEach.call(document.querySelectorAll('.sms-th'), function (th) {
			var arrow = th.querySelector('.sms-arrow');
			var mine = th.getAttribute('data-sort') === key;
			if (arrow) arrow.textContent = mine ? (sortDown ? '▼' : '▲') : '';
			th.setAttribute('aria-sort', mine ? (sortDown ? 'descending' : 'ascending') : 'none');
		});
		stripe();
	}

	Array.prototype.forEach.call(document.querySelectorAll('.sms-th'), function (th) {
		th.addEventListener('click', function () { sortBy(th.getAttribute('data-sort')); });
		th.addEventListener('keydown', function (e) {
			if (e.key === 'Enter' || e.key === ' ') {
				e.preventDefault();
				sortBy(th.getAttribute('data-sort'));
			}
		});
	});

	/* --- the detail panel ------------------------------------------------------------------ */

	var esc = smsPure.esc;
	var wikiHref = smsPure.wikiHref;

	/* The same drops as the row's Meat cells, itemised: what each one is worth at the settings
	 * showing in the toolbar, and what the total is made of. The row's number is a sum nobody
	 * can check from the outside, so the panel shows the working -- and it goes through the same
	 * smsPure.dropChance, so the two cannot disagree. */
	function dropTable(drops, opt) {
		if (!drops.length) return '<p class="sms-none">It drops nothing.</p>';
		/* Irrat's file is the only one of the two that knows how many copies moved, so those
		 * columns appear on its tab and nowhere else. An empty pair of columns on KoLmafia's
		 * tab would be a question rather than an answer. */
		var volume = opt.source !== 'mafia';
		var out = ['<table class="sms-drops">'];
		out.push('<thead><tr><th></th><th>Item</th><th class="sms-num">Rate</th><th></th>' +
			'<th class="sms-num">Per ' + (opt.kills === 1 ? 'kill' : opt.kills + ' kills') +
			'</th><th class="sms-num">Meat each</th>' +
			(volume ? '<th class="sms-num">Sold/wk</th><th class="sms-num">Last sold</th>' : '') +
			'<th class="sms-num">Likely</th>' +
			'<th class="sms-num">Long run</th></tr></thead><tbody>');
		var total = 0;
		var likelyTotal = 0;
		var skipped = {};
		var likelySkipped = {};
		drops.forEach(function (d) {
			var left = '';
			var chance = null;
			/* How many of the item one dropping kill gives. The page writes it only for a
			 * multidrop, so everything else is the ordinary 1. */
			var each = d.ea > 0 ? d.ea : 1;
			if (d.fg === 'c' && !opt.conditional) {
				left = 'conditional';
			} else {
				chance = smsPure.dropChance(d.fg, d.r, opt.item);
				if (chance === null) left = d.fg === 'p' ? 'pickpocket'
					: (d.fg === 'a' ? 'accordion' : 'rate');
				else if (d.fg === 'm' && each <= 1) left = 'multi';
			}
			if (left) { skipped[left] = true; likelySkipped[left] = true; }
			var got = chance === null ? 0 : chance * opt.kills * each;
			/* The price this tab is about. "pm" is written only when the two sources disagree,
			 * so a missing one means KoLmafia's price IS the one above -- the same shorthand
			 * the row attribute uses, and the same trap if it were read as zero. */
			var price = opt.source === 'mafia' && typeof d.pm === 'number' ? d.pm : d.p;
			var from = opt.source === 'mafia' ? (d.pmf || d.pf) : d.pf;
			var meat = got * price;
			total += meat;
			/* Through the same function the row's Likely column uses, so the working and the
			 * total it explains cannot drift apart. */
			var whole = chance === null ? 0 : smsPure.likelyCount(chance, opt.kills, each);
			likelyTotal += whole * price;
			if (chance !== null && whole === 0 && price > 0) likelySkipped.unlikely = true;

			/* The picture opens KoL's own description, the same as it does everywhere else in
			 * the game and on the sibling page. The name beside it is deliberately NOT a link
			 * -- see the comment below for why one blue name per panel is the point. */
			out.push('<tr><td>'
				+ (d.di
					? '<a href="#" class="sms-desc" data-desc="' + esc(d.di)
						+ '" title="What KoL says about it">'
					: '')
				+ '<img src="/images/itemimages/' + esc(d.img) + '" alt="">'
				+ (d.di ? '</a>' : '')
				+ '</td>');
			/* The count as the data writes it rather than as its mean: a row that gives 8-12
			 * says 8-12, beside a Per-N-kills figure worked out from 10. Showing the 10 as
			 * though the data said 10 would be claiming a precision nobody has. */
			/* The item's name is text, not a wiki link. The monster's name at the top of the
			 * panel is the link, and a table of five or six blue names under it turns the one
			 * link worth following into one of seven -- while the row itself is clickable, so
			 * a name that looks like a link is a name that looks like it does something else. */
			out.push('<td>' + esc(d.n) +
				(d.es ? ' <span class="sms-per">&times;' + esc(d.es) + '</span>' : '') +
				(d.q ? ' <span class="sms-quest">quest item</span>' : '') + '</td>');
			/* A rate of 0 is not a rate of nothing: it is KoLmafia saying it does not know one,
			 * which the words beside it then say in full. */
			out.push('<td class="sms-drop-rate">' +
				(d.r > 0 ? smsPure.rateText(d.r) + '%' : '') + '</td>');
			/* "multiple" is what the m flag means, and the count beside the name has just said
			 * it in figures. Showing both puts "time residue x3 ... multiple" on one line,
			 * where the word adds nothing the number did not. A multidrop with no count still
			 * gets the word, because then it is the only thing saying so. */
			out.push('<td class="sms-drop-words">' +
				esc(d.fg === 'm' && each > 1 ? '' : d.w) + '</td>');
			out.push('<td class="sms-num">' + (chance === null
				? '<span class="sms-none">&mdash;</span>' : smsPure.countText(got)) + '</td>');
			/* The price each, stated rather than only multiplied in. Without it the last
			 * column reads as a price -- an expected 25 Meat beside a 25-Meat autosell is
			 * exactly the coincidence that invites it -- and the total then looks like a sum of
			 * prices rather than of what those kills should actually drop.
			 *
			 * No price is not a missing answer: an untradeable item nobody can autosell is
			 * genuinely worth no Meat, and 299 of the drops here are that. */
			out.push('<td class="sms-num sms-aside"' + (price > 0
				? ' title="' + esc(from + ' price') + '"' : '') + '>' +
				(price > 0 ? smsPure.meatText(price)
					: '<span class="sms-none">&mdash;</span>') + '</td>');
			/* Zero sold is the point of this column, not a gap in it, so it reads as a plain 0
			 * -- 46% of priced items sold nothing last week, and those are exactly the prices
			 * worth distrusting. A dash means something else entirely: Irrat's file has no row
			 * for the item, so nobody counted rather than nobody bought. */
			if (volume) {
				var counted = typeof d.sv === 'number';
				/* Marked against what THIS many kills would hand you, which is the only thing
				 * that makes a sales figure mean anything: 3 sold in a week is plenty for a
				 * drop you will see twice and nothing at all for one you will see ninety
				 * times. The row's highlight is this same test, weighted by Meat, so a reader
				 * who wonders why a rich-looking row is not marked can read the answer off
				 * this column instead of guessing at it. */
				var moves = counted ? smsPure.dropLiquid(d.sv, whole) : null;
				var mark = whole <= 0 ? '' : (moves === null ? ' sms-sv-untold'
					: (moves ? ' sms-sv-yes' : ' sms-sv-no'));
				var why = whole <= 0 ? ''
					: (moves === null
						? ' title="Irrat\u2019s file has no row for this item, so nobody counted."'
						: ' title="' + smsPure.countText(d.sv) + ' sold last week against '
							+ smsPure.countText(whole) + ' you would collect."');
				out.push('<td class="sms-num sms-aside' + mark + '"' + why + '>' + (counted
					? smsPure.countText(d.sv)
					: '<span class="sms-none">&mdash;</span>') + '</td>');
				out.push('<td class="sms-num sms-aside">' + (counted && d.sl > 0
					? smsPure.meatText(d.sl)
					: '<span class="sms-none">&mdash;</span>') + '</td>');
			}
			/* A zero here is the point of the column rather than a gap in it, so it is written
			 * as a zero and the title says how many items that nothing stands for. */
			out.push('<td class="sms-num"' +
				(chance === null || price === 0 ? '' : ' title="' +
					esc(smsPure.countText(whole) + (whole === 1 ? ' item' : ' items')) + '"') +
				'>' + (chance === null || price === 0
					? '<span class="sms-none">&mdash;</span>' : smsPure.meatText(whole * price)) +
				'</td>');
			out.push('<td class="sms-num sms-aside">' +
				(chance === null || price === 0
					? '<span class="sms-none">&mdash;</span>' : smsPure.meatText(meat)) +
				'</td></tr>');
		});
		out.push('</tbody><tfoot><tr><td colspan="' + (volume ? 8 : 6) + '">Worth, at +' +
			esc(opt.item) + '% item drop</td><td class="sms-num">' +
			smsPure.meatText(likelyTotal) +
			'</td><td class="sms-num sms-aside">' + smsPure.meatText(total) + '</td></tr>');
		out.push('</tfoot></table>');
		/* The panel leads with Likely, so it is Likely's omissions the words underneath explain. */
		var words = smsPure.skippedWords(Object.keys(likelySkipped).sort());
		if (words) out.push('<p class="sms-none">' + esc(words) + '</p>');
		return out.join('');
	}

	/* The same drops at both prices, one tab each.
	 *
	 * A tab is a LOOK, not a setting: clicking one re-draws this table and nothing else. The tick
	 * in the toolbar is the only thing that re-prices the 1,461 rows behind the modal, and a
	 * reader comparing two sources inside a popup has not asked for the page to move under it.
	 * The tab that opens is the one the tick selects, so the popup and the row's own Meat cells
	 * never disagree at first sight.
	 *
	 * No strip at all when Irrat's prices are not installed: both tabs would be the same numbers
	 * with no sales column, which is a choice that does not exist. The disabled tick is the same
	 * judgement in the toolbar.
	 *
	 * BOTH tables are written at once, stacked in one grid cell, and a tab click only changes
	 * which of them is visible. Rendering the chosen one on demand was the obvious way round and
	 * it moved the popup: the box is shrink-to-fit, Irrat's table carries two columns more, so
	 * swapping tables resized the box (by 45 to 110px over the rows measured) and, since the box
	 * is centred, slid it sideways under the reader's pointer. Stacked, the cell is as wide as
	 * the wider table needs and as tall as the taller one, whichever is showing, so the figures
	 * change underneath and nothing else does. */
	function dropTabs(drops, source) {
		if (mafiaIn.disabled) return dropTable(drops, tabOptions('mafia'));
		var tab = function (key, label) {
			var on = source === key;
			return '<button type="button" class="sms-tab" role="tab" data-src="' + key +
				'" aria-selected="' + (on ? 'true' : 'false') +
				'" tabindex="' + (on ? '0' : '-1') + '">' + label + '</button>';
		};
		/* aria-hidden beside the class, rather than trusting visibility: the hidden panel is
		 * laid out on purpose, and a reader on a screen reader should still meet one table. */
		var panel = function (key) {
			var on = source === key;
			return '<div class="sms-drop-panel' + (on ? '' : ' sms-off') + '" role="tabpanel"' +
				' data-src="' + key + '"' + (on ? '' : ' aria-hidden="true"') + '>' +
				dropTable(drops, tabOptions(key)) + '</div>';
		};
		return '<div class="sms-tabs" role="tablist">' +
			tab('irrat', 'Irrat') + tab('mafia', 'KoLmafia') + '</div>' +
			'<div id="sms-drops" class="sms-drop-stack">' +
			panel('irrat') + panel('mafia') + '</div>';
	}

	/* The toolbar's settings with one source swapped in. Not a mutation of options(): the tick
	 * stays where the reader left it. */
	function tabOptions(source) {
		var opt = options();
		opt.source = source;
		return opt;
	}

	function show(tr) {
		var e = factsFor(tr);
		if (!e) return;
		var out = [];
		/* The head is smsPure's, and so is Where It Lives: both pages draw the same entry, and
		 * the one thing they genuinely disagree about is the drops table between them. */
		out.push(smsPure.manuelHead(e));

		out.push('<h3>Drops</h3>' + dropTabs(e.d, options().source));

		/* For a monster with no zone at all, this page's own sentence: here a summon really
		 * is the only route there is. */
		out.push(smsPure.whereItLives(e, 'Nowhere you can walk to — a summon is the only'
			+ ' way to meet it.'));

		/* A description raised from the last monster's panel has nothing to do with this one. */
		smsDescribe.hide();
		modalBody.innerHTML = out.join('');
		modal.hidden = false;
		document.getElementById('sms-close').focus();
	}

	function hide() {
		smsDescribe.hide();
		modal.hidden = true;
	}

	body.addEventListener('click', function (e) {
		/* The wiki link is the one thing in a row that is not "open this row". */
		if (e.target.closest('a')) return;
		var tr = e.target.closest('.sms-row');
		if (tr) show(tr);
	});
	body.addEventListener('keydown', function (e) {
		if (e.key !== 'Enter') return;
		var tr = e.target.closest ? e.target.closest('.sms-row') : null;
		if (tr) {
			e.preventDefault();
			show(tr);
		}
	});
	/* The box behind an item picture is the sibling page's too, so it is written once at the
	 * end of this file. This hands over the element the panel rewrites; dropTable marks the
	 * pictures .sms-desc. */
	smsDescribe.wire(modalBody);

	/* Delegated, because the strip is rewritten with the rest of the modal on every open. Both
	 * tables are already there (see dropTabs), so this shows one and hides the other and draws
	 * nothing: no re-render, and so nothing that could resize the box. */
	modalBody.addEventListener('click', function (e) {
		var tab = e.target.closest ? e.target.closest('.sms-tab') : null;
		if (!tab) return;
		var want = tab.getAttribute('data-src');
		var tabs = tab.parentNode.querySelectorAll('.sms-tab');
		for (var i = 0; i < tabs.length; i += 1) {
			var on = tabs[i] === tab;
			tabs[i].setAttribute('aria-selected', on ? 'true' : 'false');
			tabs[i].tabIndex = on ? 0 : -1;
		}
		var panels = document.getElementById('sms-drops').children;
		for (i = 0; i < panels.length; i += 1) {
			var shown = panels[i].getAttribute('data-src') === want;
			if (shown) {
				panels[i].classList.remove('sms-off');
				panels[i].removeAttribute('aria-hidden');
			} else {
				panels[i].classList.add('sms-off');
				panels[i].setAttribute('aria-hidden', 'true');
			}
		}
	});
	document.getElementById('sms-close').addEventListener('click', hide);
	document.getElementById('sms-modal-back').addEventListener('click', hide);
	document.addEventListener('keydown', function (e) {
		if (e.key !== 'Escape') return;
		/* One layer at a time. With a description up, Escape is a reader putting that away,
		 * not the panel they opened it from -- closing both would make them click the row
		 * again to get back where they were. */
		if (smsDescribe.showing()) { smsDescribe.hide(); return; }
		if (!modal.hidden) hide();
	});

	/* --- reading the bank ------------------------------------------------------------------ */

	function say(text, kind) {
		said.textContent = text;
		said.className = 'sms-said' + (kind ? ' sms-' + kind + '-said' : '');
	}

	var refresh = document.getElementById('sms-refresh');
	/* Said before it happens, not after: this one button equips a familiar, and a reader who did
	 * not expect that should see it coming.
	 *
	 * THIS WAS A window.confirm AND WAS THEREFORE DEAD ON AN IPAD. A WKWebView whose host app
	 * implements no runJavaScriptConfirmPanel delegate does not show a dialog and does not
	 * block: the call returns false at once, so the guard read as Cancel and this button did
	 * nothing at all -- silently, on the device these pages are actually read on. The busking
	 * page had already worked that out and built a box for it; this goes through the same one
	 * now that the box is shared. */
	function readTheBank() {
		refresh.disabled = true;
		say('Reading the bank…');
		var url = '/sms_bank.ash?pwd=' + encodeURIComponent(smsPwd) + '&t=' + Date.now();
		fetch(url, { credentials: 'same-origin' }).then(function (r) {
			return r.text();
		}).then(function (text) {
			var answer;
			try {
				answer = JSON.parse(text);
			} catch (err) {
				throw new Error('KoLmafia answered with something that is not an answer.');
			}
			if (!answer.ok) throw new Error(answer.said || 'The bank could not be read.');
			say(answer.said + ' Reloading…', 'ok');
			window.location.reload();
		}).catch(function (err) {
			refresh.disabled = false;
			say(err.message, 'bad');
		});
	}

	refresh.addEventListener('click', function () {
		window.smsAsk.show(refresh, [
			'This equips the Chest Mimic for a moment, reads the DNA Bank\'s own page, and puts'
				+ ' your familiar back.',
			'It spends no turn and extracts nothing.'
		], 'Read it', '', readTheBank);
	});

	value();
	/* apply(), not stripe(): the page can arrive with filters already ticked, and until this
	 * runs those ticks are a claim the table has not been held to. It stripes at the end. */
	apply();
	bridgeOldSettings();
}());

/* --- Asking before something that cannot be taken back ---------------------------------------
 *
 * THE QUESTION IS A BOX, NOT A BROWSER DIALOG. A WKWebView whose host app implements no
 * runJavaScriptConfirmPanel delegate does not show a dialog and does not block: the call
 * returns false, at once, and the page carries on as though you had pressed Cancel. A control
 * guarded by one therefore does nothing at all there, silently, which is the worst shape a bug
 * can take -- the page looks alive and one button is dead. These pages are read on an iPad.
 *
 * So the box is ours. It is placed the way the description box above is placed, which is the
 * one piece of this that is not new: beside the thing it is about, flipped to the other side
 * where there is no room, and nudged off the window's edge rather than hung over it.
 *
 * HERE RATHER THAN ON A PAGE because a second page now needs one, and because a page that had
 * not been told was still guarding a real button with the dialog that does not work. A copy of
 * a hundred lines of popup placement is how two boxes start drifting apart -- the same reason
 * the section box shape was folded into one place. What a page keeps for itself is the only
 * part that is really its own: the words, and what the word that acts is called. */
(function () {
	'use strict';
	if (typeof document === 'undefined') return;

	var box = null;
	var anchor = null;

	function element() {
		if (box) return box;
		box = document.createElement('div');
		box.className = 'sms-ask';
		box.hidden = true;
		/* On the body rather than inside the row: a row is a <details> that scrolls and clips,
		 * and a box anchored to a button near its bottom edge would be cut in half by the thing
		 * it is asking about. */
		document.body.appendChild(box);
		return box;
	}

	function place(el, at) {
		var r = at.getBoundingClientRect();
		var w = el.offsetWidth;
		var h = el.offsetHeight;
		var gap = 8;
		var left = r.right + gap;
		if (left + w > window.innerWidth - gap) left = r.left - gap - w;
		if (left < gap) left = gap;
		var top = r.top;
		if (top + h > window.innerHeight - gap) top = window.innerHeight - gap - h;
		if (top < gap) top = gap;
		el.style.left = Math.round(left) + 'px';
		el.style.top = Math.round(top) + 'px';
	}

	/* CANCEL IS EVERY OTHER WAY OUT: Escape, a click outside, a second press on the button
	 * itself. All of them close the box and do nothing, because the one gesture that spends
	 * something should be the one that says the word. */
	function close() {
		if (!box || box.hidden) return;
		box.hidden = true;
		box.innerHTML = '';
		anchor = null;
	}

	/* said: the lines of the question, as plain strings. yesWord: what the button that acts is
	 * called -- the word for the act, never "OK". yesClass: an extra class for it, where a page
	 * paints that button as the loss it is. */
	function show(at, said, yesWord, yesClass, onYes) {
		/* The same button twice is a reader putting the question away. */
		if (anchor === at && box && !box.hidden) { close(); return; }

		var el = element();
		el.innerHTML = '';
		said.forEach(function (line) {
			var p = document.createElement('p');
			p.appendChild(document.createTextNode(line));
			el.appendChild(p);
		});

		var row = document.createElement('div');
		row.className = 'sms-ask-row';

		var no = document.createElement('button');
		no.type = 'button';
		no.className = 'sms-btn';
		no.appendChild(document.createTextNode('Cancel'));
		no.addEventListener('click', function (e) { e.stopPropagation(); close(); });

		var yes = document.createElement('button');
		yes.type = 'button';
		yes.className = 'sms-btn' + (yesClass ? ' ' + yesClass : '');
		yes.appendChild(document.createTextNode(yesWord));
		yes.addEventListener('click', function (e) {
			e.stopPropagation();
			close();
			onYes();
		});

		row.appendChild(no);
		row.appendChild(yes);
		el.appendChild(row);

		anchor = at;
		el.hidden = false;
		place(el, at);
		/* The word that acts takes the focus, so Escape and Return are both answers. */
		yes.focus();
	}

	/* The question goes away on anything that is not it, the same way a description does. */
	document.addEventListener('click', function (event) {
		if (!box || box.hidden) return;
		if (box.contains(event.target)) return;
		if (anchor && anchor.contains(event.target)) return;
		close();
	});
	document.addEventListener('scroll', close, true);
	document.addEventListener('keydown', function (event) {
		if (event.key === 'Escape') close();
	});

	window.smsAsk = { show: show, close: close };
}());
