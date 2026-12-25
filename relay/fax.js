/* fax.js: the Fax page.
 *
 * One row per monster, merged across bots -- most of them are on both lists, and which bot you ask
 * is a detail of asking rather than a thing to browse twice. Search filters as you type; the
 * category filter is the bots' own grouping, which is the only classification they give.
 *
 * NOTHING HERE ACTS WITHOUT BEING ASKED TWICE. A request spends the clan machine's one fax for the
 * day, sending puts your photocopy in and takes it out of your inventory, and receiving takes
 * whatever is in the machine. So each one goes through smsAsk, the same question the busking page
 * asks before spending one of its five.
 *
 * That question used to be window.confirm(), and the reason it is not is worth keeping: this page
 * runs in an iframe inside the Scripts pane, inside the frameset, inside a home-screen web app, and
 * whether a modal dialog is allowed from there is the browser's to decide. A refused one returns
 * false without a word, and false is indistinguishable from "no" -- so the button does nothing,
 * every time, with nothing said anywhere, which is exactly what a dead button looks like. Every
 * other step on the path was measured working before that changed: the click lands on the button,
 * the handler runs, the request is built, the monster resolves through KoLmafia and can_faxbot()
 * says yes. The dialog was the only step left that could silently decline.
 */
(function () {
	'use strict';

	var data;
	try {
		data = JSON.parse(document.getElementById('fax-data').textContent);
	} catch (e) {
		document.getElementById('fax-root').textContent = 'Could not read the fax lists.';
		return;
	}

	var root = document.getElementById('fax-root');
	/* The machine has a section of its own, so the status line is drawn into that one rather than
	 * at the top of this one. See relay_Fax.ash. */
	var machineRoot = document.getElementById('fax-machine');

	/* Merged: name -> { name, cats, bots: { bot: command } }
	 *
	 * By the name a reader sees, which is also the name both bots agree on -- the command is not
	 * it, since one bot brackets an id onto the front and the other hides one in a comment. A bot
	 * listing the same name twice keeps the last command of the two; they address the same monster
	 * when that happens, which is why it is a merge and not a conflict. */
	var monsters = {};
	data.bots.forEach(function (bot) {
		bot.monsters.forEach(function (m) {
			var key = m.name.toLowerCase();
			if (!monsters[key]) monsters[key] = { name: m.name, cats: {}, bots: {} };
			monsters[key].bots[bot.name] = m.command;
			/* The literal category "None", which easyfax files its whole list under, is already
			 * dropped by smsBotRows -- an empty string here is a bot with nothing to say about
			 * where a monster belongs, not a category called nothing. */
			if (m.category) monsters[key].cats[m.category] = true;
		});
	});
	var all = Object.keys(monsters).sort().map(function (k) { return monsters[k]; });

	var categories = {};
	all.forEach(function (m) { Object.keys(m.cats).forEach(function (c) { categories[c] = true; }); });

	function el(tag, cls, text) {
		var n = document.createElement(tag);
		if (cls) n.className = cls;
		if (text !== undefined) n.textContent = text;
		return n;
	}

	/* A monster's name, as a link to the wiki.
	 *
	 * The address and the one reused window are both sms.js's, and the click is handled there too,
	 * delegated over .sms-wiki -- so this sets four attributes and no listener. The "go" fallback
	 * in wikiHref matters more here than anywhere else it is used: the names on this page are the
	 * fax bots' own rather than KoLmafia's, so some of them are not wiki titles at all, and a built
	 * path would 404 where a search still lands somewhere.
	 *
	 * The href is a real one rather than a "#", because a reader who cmd-clicks is asking the
	 * browser rather than us, and sms.js lets that through untouched. */
	function wikiLink(name) {
		var a = el('a', 'sms-wiki fax-name', name);
		a.href = smsPure.wikiHref(name);
		a.target = window.SMS_WIKI_WINDOW;
		a.setAttribute('referrerpolicy', 'no-referrer');
		return a;
	}

	/* --- the machine ------------------------------------------------------------------------- */

	var status = el('div', 'fax-status');

	function drawStatus() {
		status.textContent = '';
		var s = data.state;
		var bits = [];
		bits.push(s.usedToday ? "Today's fax is spent." : "Today's fax is unused.");
		if (s.haveCopy) bits.push('You are carrying a photocopied ' + (s.holding || 'monster') + '.');
		status.appendChild(el('span', 'fax-state', bits.join(' ')));

		/* Their own span, so an answer has somewhere to go that is not the state line beside it. */
		var acts = el('span', 'fax-acts');
		[['receive', 'Take what is in the machine', 'Take'],
		 ['send', 'Put your photocopy in', 'Put it in']].forEach(function (triple) {
			var b = el('button', 'sms-btn fax-act', triple[1]);
			b.type = 'button';
			if (triple[0] === 'send' && !s.haveCopy) b.disabled = true;
			b.addEventListener('click', function () {
				/* Said in terms of what it costs rather than what the button is called: taking
				 * empties the machine for everyone in the clan, and putting your copy in is the
				 * copy leaving your inventory. */
				window.smsAsk.show(b, [triple[1] + '?',
					triple[0] === 'send'
						? 'Your photocopy goes into the machine and out of your inventory.'
						: 'Whatever is in the machine becomes yours, and the machine is empty.'],
					triple[2], 'sms-ask-go', function () { act({ act: triple[0] }, acts); });
			});
			acts.appendChild(b);
		});
		status.appendChild(acts);
	}

	/* --- asking ------------------------------------------------------------------------------ */

	/* The answer goes beside the button that was pressed, which is where you are already looking.
	 * A line under the status box is no good for a row near the end of four hundred: the answer
	 * arrives where you are not, which reads as nothing having happened. */
	function say(host, text, cls) {
		var old = host.querySelector('.fax-msg');
		if (old) old.parentNode.removeChild(old);
		host.appendChild(el('span', 'fax-msg ' + (cls || ''), text));
	}

	function act(params, host) {
		say(host, 'Asking\u2026', '');

		var query = Object.keys(params).map(function (k) {
			return k + '=' + encodeURIComponent(params[k]);
		}).join('&');

		var request = new XMLHttpRequest();
		request.open('GET', '/fax_request.ash?' + query, true);
		request.onreadystatechange = function () {
			if (request.readyState !== 4) return;
			var answer;
			try { answer = JSON.parse(request.responseText); }
			catch (e) { answer = { ok: false, message: 'No answer from KoLmafia.' }; }
			say(host, answer.message, answer.ok ? 'fax-good' : 'fax-bad');
		};
		request.send('');
	}

	/* --- the list ----------------------------------------------------------------------------- */

	var search = el('input', 'fax-search');
	search.type = 'text';
	search.placeholder = 'Search ' + all.length + ' monsters';

	var pick = el('select', 'fax-cats');
	/* What the box says before anything is typed. Without it the shared one is "type to find an
	 * item", and these are categories. */
	pick.setAttribute('data-sms-ask', 'every category');
	pick.appendChild(new Option('every category', ''));
	Object.keys(categories).sort().forEach(function (c) { pick.appendChild(new Option(c, c)); });

	var list = el('div', 'fax-list');

	function draw() {
		var term = search.value.toLowerCase();
		var cat = pick.value;
		list.textContent = '';

		var shown = all.filter(function (m) {
			if (cat && !m.cats[cat]) return false;
			return !term || m.name.toLowerCase().indexOf(term) >= 0;
		});

		shown.slice(0, 400).forEach(function (m) {
			var row = el('div', 'fax-row');
			row.appendChild(wikiLink(m.name));
			row.appendChild(el('span', 'fax-cat', Object.keys(m.cats).join(', ')));

			var asks = el('span', 'fax-asks');
			Object.keys(m.bots).sort().forEach(function (bot) {
				var b = el('button', 'sms-btn fax-ask', bot);
				b.type = 'button';
				b.addEventListener('click', function () {
					/* Short, because the row already names the monster. What it has to say is the
					 * part that is not on the row: that this is the day's only fax. */
					window.smsAsk.show(b, ["Spend today's fax on " + m.name + '?',
						'The clan machine sends one a day, and this is it.'],
						'Ask ' + bot, 'sms-ask-go', function () {
							act({ act: 'request', bot: bot, command: m.bots[bot], name: m.name }, asks);
						});
				});
				asks.appendChild(b);
			});
			row.appendChild(asks);
			list.appendChild(row);
		});

		if (shown.length === 0) list.appendChild(el('div', 'fax-none', 'Nothing matches.'));
		else if (shown.length > 400)
			list.appendChild(el('div', 'fax-none', shown.length + ' match; showing the first 400.'));
	}

	search.addEventListener('input', draw);
	pick.addEventListener('change', draw);

	var controls = el('div', 'fax-controls');
	controls.appendChild(search);
	controls.appendChild(pick);

	machineRoot.appendChild(status);
	root.appendChild(controls);
	root.appendChild(list);

	/* THE SAME BOX EVERY OTHER PAGE OF OURS PICKS FROM, over the select rather than instead of it:
	 * the select stays the answer, so the change handler above still fires.
	 *
	 * AFTER THE SELECT IS IN THE DOCUMENT, which is not a tidiness point. combo() does
	 * select.parentNode.insertBefore(), so on a detached select that is a TypeError -- and this is
	 * the top level of the IIFE, so the throw took drawStatus() and draw() with it and the page came
	 * up as two empty boxes with nothing in the console. Called here rather than left to
	 * sms_combo.js's observer because the observer's callback is a microtask: the native dropdown
	 * would be painted first and then replaced, which reads as a flinch. */
	if (window.smsCombo) window.smsCombo(pick);

	drawStatus();
	draw();
}());
