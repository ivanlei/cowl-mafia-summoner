/* clp.js -- Summon Clip Art in the browser.
 *
 * relay_Summon_Clip_Art.ash writes the whole page, every one of the sixty rows included: there is
 * no choice for a row to depend on, so there is nothing to build here. This file does the three
 * things that happen after it arrives -- sorting a column, narrowing to what a reader is looking
 * for, and asking before it summons.
 *
 * NOTHING IS FETCHED TO DRAW THE PAGE. The only requests this file makes are a summon and
 * remembering a tick.
 *
 * WHY THE ROWS ARE MOVED AND NEVER REBUILT. Sorting reorders the existing <tr> elements and
 * narrowing hides them, so a row keeps whatever the server put in it -- its enchantment boxes, its
 * pictures, the description anchor smsDescribe is wired to. A rebuild would throw all of that away
 * and would have to be able to draw a row, which is the one job this file deliberately does not
 * have.
 */

/* The decisions, with no page around them.
 *
 * WHY THIS IS SPLIT OUT, the way sms.js splits smsPure and syn.js splits synPure: none of it
 * touches the document, so tests/clp.test.js can exercise it directly instead of asserting on the
 * shape of the source. */
var clpPure = (function () {
	'use strict';

	/* Which way a column opens on its first click. Biggest-first for the two numbers, because
	 * "what do I already have" and "what is the valuable one" are both questions about the top of
	 * the list; A-Z for the two words, because a name sorted Z-A is nobody's question. A reader
	 * who wants the other end clicks twice, which is one click and visible. */
	function opensDescending(key) {
		return key === 'held' || key === 'worth';
	}

	/* The remembered sort, as one token. Two halves in one string so there is one preference
	 * rather than two that can disagree about which column the arrow is on.
	 *
	 * THE SHAPE IS NOT OURS TO CHOOSE. sms_prefs.ash checks what arrives against
	 * ^(cat-)?[a-z]+:(asc|desc)$ before storing it, and a token it refuses is stored as the empty
	 * string -- so a page writing "name asc" would forget its sort every time, with nothing
	 * anywhere to say why. tests/clp.test.js reads that regex out of the ASH and pins these two
	 * against it, so the pair cannot drift apart later either. */
	function sortToken(key, down) {
		if (!key) return '';
		return key + (down ? ':desc' : ':asc');
	}

	function readSortToken(raw) {
		var parts = String(raw || '').split(':');
		var key = parts[0] || '';
		if (!key) return {key: '', down: false};
		return {key: key, down: parts[1] === 'desc'};
	}

	/* EVERY WORD HAS TO MATCH, not just the whole string: "clock food" is a reasonable way to ask
	 * for the clock summons that are food, and a plain indexOf of the joined query matches nothing
	 * because the row's searchable text has them in a fixed order the reader cannot know. */
	function findMatches(haystack, query) {
		var words = String(query || '').toLowerCase().split(/\s+/);
		var hay = String(haystack || '').toLowerCase();
		for (var i = 0; i < words.length; i += 1) {
			if (words[i] === '') continue;
			if (hay.indexOf(words[i]) < 0) return false;
		}
		return true;
	}

	/* What the tally says. Silent when nothing is narrowing, because "60 of 60" is a line that
	 * tells a reader only that the page can count. */
	function tallyText(shown, total) {
		if (shown === total) return '';
		if (shown === 0) return 'Nothing matches. ' + total + ' combinations are filtered out.';
		return 'Showing ' + shown + ' of ' + total + ' combinations';
	}

	return {
		opensDescending: opensDescending,
		sortToken: sortToken,
		readSortToken: readSortToken,
		findMatches: findMatches,
		tallyText: tallyText
	};
}());

if (typeof module !== 'undefined' && module.exports) module.exports = clpPure;

if (typeof document !== 'undefined' && document.getElementById('clp')) (function () {
	'use strict';

	var root = document.getElementById('clp');
	var body = document.getElementById('clp-body');
	var tally = document.getElementById('clp-tally');
	var said = document.getElementById('clp-said');
	var findIn = document.getElementById('clp-find');
	var leftLine = document.getElementById('clp-left');
	var pwd = typeof clpPwd === 'string' ? clpPwd : '';

	var rows = Array.prototype.slice.call(body ? body.querySelectorAll('tr.clp-row') : []);

	/* Read once per row and kept on it. The numbers are seeded as numbers rather than read off the
	 * cell each time: the cell says "1,000" and an em dash, and comparing either as text puts 9
	 * above 10 and the dash wherever the locale feels like. */
	rows.forEach(function (tr) {
		tr._f = ' ' + (tr.getAttribute('data-f') || '') + ' ';
		tr._s = tr.getAttribute('data-s') || '';
		tr._name = tr.getAttribute('data-name') || '';
		tr._kind = tr.getAttribute('data-kind') || '';
		tr._held = Number(tr.getAttribute('data-held')) || 0;
		tr._worth = Number(tr.getAttribute('data-worth')) || 0;
		tr._item = tr.getAttribute('data-item') || '';
		tr._plain = tr.getAttribute('data-plain') || '';
	});

	function say(words, kind) {
		if (!said) return;
		said.textContent = words || '';
		said.className = 'clp-said' + (kind ? ' ' + kind : '');
	}

	/* --- narrowing ------------------------------------------------------------------------- */

	/* The ticks as smsPure.matches wants them: grouped by the prefix before the first dash, so the
	 * ticks inside one group are OR and the groups themselves are AND. Read off the boxes rather
	 * than kept beside them -- the server wrote them already ticked from the preference, so a
	 * second copy here would be a second answer to "what is on". */
	function narrowingGroups() {
		var groups = {};
		Array.prototype.forEach.call(root.querySelectorAll('.sms-f'), function (box) {
			if (!box.checked) return;
			var g = smsPure.groupOf(box.value);
			if (!groups[g]) groups[g] = [];
			groups[g].push(box.value);
		});
		return groups;
	}

	function tickedValues() {
		var on = [];
		Array.prototype.forEach.call(root.querySelectorAll('.sms-f'), function (box) {
			if (box.checked) on.push(box.value);
		});
		return on;
	}

	function narrow() {
		var groups = narrowingGroups();
		var query = findIn ? findIn.value : '';
		var shown = 0;
		rows.forEach(function (tr) {
			var ok = smsPure.matches(tr._f, groups) && clpPure.findMatches(tr._s, query);
			tr.hidden = !ok;
			if (ok) shown += 1;
		});
		if (tally) tally.textContent = clpPure.tallyText(shown, rows.length);
		stripe();
	}

	function stripe() {
		var n = 0;
		for (var i = 0; i < rows.length; i += 1) {
			if (rows[i].hidden) continue;
			rows[i].classList.toggle('sms-odd', n % 2 === 1);
			n += 1;
		}
	}

	/* --- sorting ---------------------------------------------------------------------------- */

	var sortKey = '';
	var sortDown = false;

	function valueOf(tr, key) {
		if (key === 'held') return tr._held;
		if (key === 'worth') return tr._worth;
		if (key === 'kind') return tr._kind;
		return tr._name;
	}

	function sortRows() {
		if (sortKey === '') return;
		var key = sortKey;
		var sorted = rows.slice().sort(function (a, b) {
			var x = valueOf(a, key);
			var y = valueOf(b, key);
			if (x < y) return sortDown ? 1 : -1;
			if (x > y) return sortDown ? -1 : 1;
			/* The item's name breaks every tie, so two runs of one sort give one order -- and the
			 * forty-odd rows worth nothing, which all tie on Worth, come out alphabetically rather
			 * than arbitrarily. */
			return a._name < b._name ? -1 : 1;
		});
		var frag = document.createDocumentFragment();
		sorted.forEach(function (tr) { frag.appendChild(tr); });
		body.appendChild(frag);
		rows = sorted;
		Array.prototype.forEach.call(root.querySelectorAll('.sms-th'), function (th) {
			var arrow = th.querySelector('.sms-arrow');
			var mine = th.getAttribute('data-sort') === key;
			if (arrow) arrow.textContent = mine ? (sortDown ? '\u25bc' : '\u25b2') : '';
			th.setAttribute('aria-sort', mine ? (sortDown ? 'descending' : 'ascending') : 'none');
		});
		stripe();
	}

	function sortBy(key) {
		if (!key) return;
		if (sortKey === key) {
			sortDown = !sortDown;
		} else {
			sortKey = key;
			sortDown = clpPure.opensDescending(key);
		}
		sortRows();
		remember();
	}

	/* --- remembering -------------------------------------------------------------------------- */

	/* Both settings in one request, each in its own named field: sms_prefs.ash never takes a
	 * preference NAME from the request, so there is a field per thing it will write.
	 *
	 * NOTHING IS READ HERE. The ticks arrived ticked and the sort arrived applied, written in by
	 * the page as it drew, which is what keeps a reader from watching the page change its mind a
	 * moment after it appears. */
	function remember() {
		var url = '/sms_prefs.ash?pwd=' + encodeURIComponent(pwd)
			+ '&clpticks=' + encodeURIComponent(tickedValues().join(' '))
			+ '&clpsort=' + encodeURIComponent(clpPure.sortToken(sortKey, sortDown));
		/* A save that does not happen costs the memory and nothing else, so nothing here waits on
		 * it or reports it. */
		fetch(url, {credentials: 'same-origin'}).catch(function () {});
	}

	/* --- summoning ------------------------------------------------------------------------- */

	/* The number in the head line, after a summon has changed it. Rewritten rather than reloaded,
	 * because a reload would lose the sort, the ticks and the reader's place in sixty rows. */
	function setLeft(left) {
		if (!leftLine) return;
		var bold = leftLine.querySelector('b');
		if (!bold) return;
		bold.textContent = left > 0
			? left + (left === 1 ? ' summon left today' : ' summons left today')
			: 'No summons left today';
		if (left < 1) {
			Array.prototype.forEach.call(root.querySelectorAll('.clp-go'), function (b) {
				b.disabled = true;
				b.title = 'No Tome summons left today.';
			});
		}
	}

	/* Found by its class rather than by counting cells. A column added to the table is a thing
	 * somebody will do, and an index would then quietly rewrite the Worth cell with a count. */
	function heldCell(tr) {
		return tr.querySelector('td.clp-held');
	}

	function summon(tr, button) {
		button.disabled = true;
		say('Summoning\u2026', '');
		/* The name goes with the id so the endpoint can refuse a request where the two have come
		 * apart -- a Tome summon is a poor way to find out that a row drifted. */
		var url = '/clp_do.ash?pwd=' + encodeURIComponent(pwd)
			+ '&item=' + encodeURIComponent(tr._item)
			+ '&want=' + encodeURIComponent(tr._plain);
		fetch(url, {credentials: 'same-origin'}).then(function (r) {
			return r.json();
		}).then(function (answer) {
			if (!answer || !answer.ok) {
				button.disabled = false;
				say((answer && answer.error) || 'The summon did not answer.', 'clp-bad');
				return;
			}
			tr._held = answer.held;
			tr.setAttribute('data-held', String(answer.held));
			var cell = heldCell(tr);
			if (cell) cell.textContent = answer.held > 0 ? String(answer.held) : '\u2014';
			/* The row's own facet moves with it, so "none on hand" stops matching a row that now
			 * has one. Narrowing again is what makes that visible. */
			tr._f = tr._f.replace(' h-none ', ' h-have ');
			tr.setAttribute('data-f', tr._f.trim());
			setLeft(answer.left);
			button.disabled = answer.left < 1;
			say('Summoned ' + answer.item + '. You now have ' + answer.held + '.', 'clp-good');
			narrow();
		}).catch(function () {
			button.disabled = false;
			say('The summon could not be sent.', 'clp-bad');
		});
	}

	/* --- wiring ------------------------------------------------------------------------------ */

	Array.prototype.forEach.call(root.querySelectorAll('.sms-th'), function (th) {
		if (!th.getAttribute('data-sort')) return;
		th.addEventListener('click', function () { sortBy(th.getAttribute('data-sort')); });
		th.addEventListener('keydown', function (ev) {
			if (ev.key === 'Enter' || ev.key === ' ') {
				ev.preventDefault();
				sortBy(th.getAttribute('data-sort'));
			}
		});
	});

	Array.prototype.forEach.call(root.querySelectorAll('.sms-f'), function (box) {
		box.addEventListener('change', function () {
			narrow();
			remember();
		});
	});

	if (findIn) findIn.addEventListener('input', narrow);

	/* The ask, per press. A summon spends 1 of the day's 3 and cannot be taken back, so the
	 * question names the item rather than asking whether to go ahead. */
	body.addEventListener('click', function (ev) {
		var button = ev.target && ev.target.closest ? ev.target.closest('.clp-go') : null;
		if (!button || button.disabled) return;
		var tr = button.closest('tr');
		if (!tr) return;
		var name = tr._plain || 'this';
		window.smsAsk.show(button, [
			'Summon ' + name + '?',
			'That spends one of the day\u2019s three Tome summons, and cannot be taken back.'
		], 'Summon', 'sms-ask-go', function () { summon(tr, button); });
	});

	/* The sort the page was left on, applied through the same function a click goes through, so
	 * the arrow and the aria-sort cannot disagree with the order. Nothing else is read: the ticks
	 * arrived ticked and the Find box arrived empty. */
	var remembered = clpPure.readSortToken(typeof clpSort === 'string' ? clpSort : '');
	if (remembered.key) {
		sortKey = remembered.key;
		sortDown = remembered.down;
		sortRows();
	}

	smsDescribe.wire(root);
	narrow();
}());
