// sms_combo.js -- an oversized dropdown, as a box you can type in.
//
// A <select> of a thousand options is a list you have to already know the
// answer to use, and on a phone it is a scroll. This replaces one with a text
// box over a list that narrows as you type, by the rules in sms_match.js.
//
// TWO KINDS OF BOX.
//
// A PICKER is the original shape: the select is the answer, the box is a way of
// reaching one of its options, and anything you type that is not an option
// means nothing. That is right for a thousand items, where the answer is
// certainly in the list. The select stays, hidden, and remains what the form
// submits -- so a form of KoL's own submits KoL's own field, and nothing here
// has an opinion about what happens then.
//
// A FREE box (data-sms-free='on') is the other shape: what you type IS the
// answer and the list is only a shortcut to something you typed before. An
// expression like "+adv, +item, -tie" is in no list and never will be.
//
// Three things change in a free box, and they all follow from the text being
// the answer:
//
//   the BOX carries the field's name, so a form submits what was typed; in a
//   picker the box deliberately has none and the hidden select is submitted.
//
//   FOCUS SHOWS THE WHOLE LIST rather than what matches what is already in the
//   box. A free box opens holding your last answer, so narrowing by it would
//   offer one entry of ten.
//
//   ENTER IS THE PAGE'S unless you have arrowed into the list. A picker stops
//   Enter outright, because Enter in KoL's forms moves items; a free box sits
//   on a page where Enter means "go", and a box that swallows it is a box you
//   have to reach for the mouse to escape.
//
// IT IS NOT A <datalist>, which is what the free box started as and which was
// the wrong tool twice over. A datalist filters its options against whatever is
// already in the box -- and a free box opens holding your most recent answer,
// so ten entries showed as the two that happened to contain it. And Safari
// draws its popup in the wrong place entirely when the page is inside a frame,
// which in the relay browser it always is. The free box has neither problem:
// focus shows the whole list, and the list is this file's own markup rather
// than the browser's.
//
// ONLY THE FREE MODE HAS A CALLER HERE TODAY, on the Maximizer page's
// expression. The picker is kept whole rather than trimmed to what one page
// uses: it is the same control, the two modes share every line below bar the
// three above, and a picker trimmed out is a picker somebody reimplements.
// The sweep and the observer at the foot find nothing to convert on a page
// whose other controls are radio buttons and checkboxes.
(function () {
	'use strict';

	var HIDDEN = 'smscombo-source';
	var ASKS = {contact: 'type to find a player'};
	// HOW MANY ROWS AT A TIME, which is not how many matches there are.
	//
	// This used to be a cap: narrow() stopped looking once it had 60 and the
	// list said nothing about the rest, so opening a box over a list of 1,134
	// items showed the first 60 alphabetically and the other 1,074 did not
	// exist. The right answer is the clan stash table's -- draw a
	// chunk, say how much of the list that is, and draw the next chunk when
	// you scroll to the end of it -- so that is what this is now. The cost it
	// was avoiding was never the matching, which is a substring test per word
	// over a few thousand strings; it was a thousand rows of DOM per
	// keystroke, and chunking avoids that without hiding anything.
	//
	// 60 is three screens of a list capped at 16em, so scrolling reaches the
	// end of a chunk about as often as you would want it to.
	var CHUNK = 60;

	// WHAT IS MATCHED AGAINST, which is not the name as written: punctuation
	// off both sides, an accent off the letter rather than out of the word, and
	// every word of the query wanted in any order.
	//
	// Those rules, and the names that forced each of them, are sms_match.js's
	// rather than this file's, so that anything else narrowing the same item
	// names answers them identically -- a second implementation would get a
	// different ten names wrong. Every page that loads this one loads that one
	// first; see its header for `"meat" stick` and `Dolphin King's map`.
	function flatten(text) {
		return window.smsFlatten(text);
	}

	function optionsOf(select) {
		// Read once. A couple of thousand options re-read on every keystroke
		// is the difference between a box that answers as you type and one that
		// does not, and the list cannot change under us: KoL writes it with the
		// page and only a reload brings a new one.
		var out = [];
		for (var i = 0; i < select.options.length; i++) {
			var o = select.options[i];
			// KoL's "--- select an item ---" is a placeholder rather than an
			// item, and it is the value a select already has.
			if (o.value === '0' || o.value === '') continue;
			// A DISABLED OPTION IS CARRIED, NOT DROPPED. It is not a choice --
			// choose() refuses it and the keys step over it -- but a list that
			// leaves it out answers "musk" with nothing at all, and a box that
			// finds nothing reads as a box that is broken. Shown and greyed, it
			// answers the question the typing was really asking: it is there,
			// and you already have it. The Moods page's "already here" is the
			// first list to carry any.
			out.push({value: o.value, text: o.text, find: flatten(o.text),
				off: !!o.disabled});
		}
		return out;
	}

	function combo(select) {
		// A SELECT THE PAGE SAYS NO TO. On KoL's pages nothing says no and
		// every select is one of the oversized ones this exists for. A page of
		// ours can have both kinds in one form -- Beret Busking asks for gear
		// scope out of three options and a modifier out of several dozen --
		// and three options is a dropdown, not a list you have to type at.
		if (select.getAttribute('data-sms-combo') === 'off') return null;
		// The box, so that a page calling this itself gets the control back
		// rather than having to go looking for it; see window.smsCombo below.
		if (select.smsCombo) return select.smsComboBox || null;
		select.smsCombo = true;

		// What you type is the answer, rather than a way of reaching an
		// option; see the top of this file.
		var free = select.getAttribute('data-sms-free') === 'on';
		var name = select.getAttribute('name') || '';

		var all = optionsOf(select);
		// AN EMPTY PICKER IS NOTHING TO PICK FROM, so it is left as the select
		// it was. An empty FREE box is a page you have not answered yet -- the
		// Maximizer on a profile that has never maximized -- and taking the
		// box away there would leave nowhere to type at all.
		if (!all.length && !free) return null;

		var wrap = document.createElement('span');
		wrap.className = 'smscombo';

		var box = document.createElement('input');
		box.type = 'text';
		box.className = 'smscombo-box';
		box.setAttribute('autocomplete', 'off');
		box.setAttribute('spellcheck', 'false');
		// WHAT THE EMPTY BOX SAYS, which is not one sentence: a list of
		// people wants different wording from a list of items. Keyed on KoL's
		// own field name and falling back to the item wording, so a field KoL
		// renames loses the better sentence rather than the box.
		// A PAGE OF OURS SAYS ITS OWN, since this is no longer only over KoL's
		// markup: the Beret Busking page's list is modifiers. Its own wording
		// first, then the field name KoL uses, then the item wording -- so a
		// field KoL renames loses the better sentence rather than the box.
		box.placeholder = select.getAttribute('data-sms-ask')
			|| ASKS[name] || 'type to find an item';
		// In a picker, deliberately no name: this must never be submitted as
		// form data, because the select is the answer. In a free box it is the
		// other way round -- the text is the answer -- so the box takes the
		// field's name and the select gives it up, since two controls under
		// one name would submit twice.
		if (free && name) {
			box.name = name;
			select.removeAttribute('name');
		} else {
			box.removeAttribute('name');
		}

		var list = document.createElement('div');
		list.className = 'smscombo-list';

		select.parentNode.insertBefore(wrap, select);
		wrap.appendChild(box);
		wrap.appendChild(list);
		wrap.appendChild(select);
		select.className += (select.className ? ' ' : '') + HIDDEN;

		var shown = [];   // every option that matches, uncapped
		var drawn = 0;    // how many of them are rows in the list
		var active = -1;
		// Whether you have arrowed into the list since you last typed, which
		// is the only thing that makes Enter a pick in a free box.
		var moved = false;

		// THE NEXT ROW THAT CAN BE TAKEN. A disabled row is drawn (see optionsOf)
		// and has to be stepped over, or the keys stop on something Enter will
		// not act on. Bounded by `drawn` for the reason the caller gives: wrapping
		// against every match would pull in every chunk to reach the last row.
		// Every row disabled leaves `active` where it was, which may be -1.
		function stepTo(from, dir) {
			var n = from;
			for (var i = 0; i < drawn; i++) {
				n = dir > 0
					? (n + 1 < drawn ? n + 1 : 0)
					: (n > 0 ? n - 1 : drawn - 1);
				if (!shown[n] || !shown[n].off) return n;
			}
			return from;
		}

		function rowOf(n) {
			var row = document.createElement('div');
			row.className = 'smscombo-item'
				+ (shown[n].off ? ' smscombo-off' : '')
				+ (n === active ? ' smscombo-on' : '');
			row.textContent = shown[n].text;
			row.addEventListener('mousedown', function (event) {
				// mousedown rather than click: the box's own blur would
				// close the list before a click ever landed.
				event.preventDefault();
				choose(n);
			});
			return row;
		}

		// Where you are in the list, when there is more of it than is drawn.
		// Said rather than left to be discovered: a list that stops at sixty
		// with nothing at the bottom is a list that has silently lost the
		// other thousand.
		function footer() {
			var old = list.querySelector('.smscombo-more');
			if (old) list.removeChild(old);
			if (drawn >= shown.length) return;
			var note = document.createElement('div');
			note.className = 'smscombo-more';
			note.textContent = drawn + ' of ' + shown.length + ', scroll for more';
			list.appendChild(note);
		}

		// The next chunk, APPENDED rather than redrawn -- rebuilding the list
		// would put scrollTop back to 0, which is the one thing that must not
		// happen to somebody who got here by scrolling.
		function grow() {
			if (drawn >= shown.length) return false;
			var old = list.querySelector('.smscombo-more');
			if (old) list.removeChild(old);
			var to = Math.min(drawn + CHUNK, shown.length);
			for (var n = drawn; n < to; n++) list.appendChild(rowOf(n));
			drawn = to;
			footer();
			return true;
		}

		// Which row is the one Enter would take, without rebuilding any of them.
		function paint() {
			var rows = list.querySelectorAll('.smscombo-item');
			for (var i = 0; i < rows.length; i++) {
				rows[i].className = 'smscombo-item' + (i === active ? ' smscombo-on' : '');
			}
		}

		function draw() {
			list.innerHTML = '';
			drawn = 0;
			list.scrollTop = 0;
			grow();
			list.style.display = shown.length ? 'block' : 'none';
		}

		// `everything` is focus in a free box: the list is a shortcut to what
		// you typed before, and narrowing it by what is already in the box
		// would hide nine of your ten recent answers behind the tenth.
		function narrow(everything) {
			var words = everything ? [] : window.smsWords(box.value);
			shown = [];
			for (var i = 0; i < all.length; i++) {
				if (window.smsMatches(all[i].find, words)) shown.push(all[i]);
			}
			// The first row Enter would take, which is the first one it CAN
			// take: starting on a disabled row would arm Enter with nothing.
			active = -1;
			for (var k = 0; k < shown.length; k++) {
				if (!shown[k].off) { active = k; break; }
			}
			draw();
		}

		list.addEventListener('scroll', function () {
			if (list.scrollTop + list.clientHeight >= list.scrollHeight - 40) grow();
		});

		// The option a select goes back to when the box is emptied: KoL's own
		// "--- select an item ---", or a page of ours with a "none" at the
		// head of its list. Found rather than assumed to be index 0, and when
		// there isn't one an emptied box simply leaves the select alone.
		var blank = -1;
		for (var b = 0; b < select.options.length; b++) {
			if (select.options[b].value === '' || select.options[b].value === '0') {
				blank = b;
				break;
			}
		}

		function choose(n) {
			if (n < 0 || n >= shown.length || shown[n].off) return;
			moved = false;
			select.value = shown[n].value;
			// So that anything of KoL's own listening to the select hears it.
			select.dispatchEvent(new Event('change', {bubbles: true}));
			box.value = shown[n].text;
			list.style.display = 'none';
		}

		// The text of whatever the select holds now, for comparing against the
		// box. optionsOf() copies o.text verbatim and choose() assigns that
		// same string back, so after a pick the two are equal to the byte and
		// this test needs no normalising.
		function heldText() {
			var opt = select.options[select.selectedIndex];
			return opt ? opt.text : '';
		}

		// THE BOX AND THE SELECT SAY THE SAME THING, OR THE SELECT SAYS
		// NOTHING. An empty box is one case of that, and used to be the only
		// one handled -- which left the worse case open: pick an item, then
		// type over its name, and the select still held the first item while
		// the box showed the second. The form then moved the one you had
		// stopped naming -- which over KoL's own forms means the wrong item
		// zapped, given away, withdrawn or cased, none of which a second
		// click takes back.
		//
		// The header states the rule this now keeps: a box showing nothing
		// over a select still holding an item is the control lying about what
		// the form will send. A box showing a DIFFERENT item is the same lie
		// with more to go wrong, since there is no empty box to notice.
		//
		// Clearing the box is also still the only way back to a list's "none"
		// -- optionsOf() leaves the placeholder out, so it is not a row you
		// can pick.
		box.addEventListener('input', function () {
			moved = false;
			if (!free && blank >= 0 && select.selectedIndex !== blank
					&& box.value !== heldText()) {
				select.selectedIndex = blank;
				select.dispatchEvent(new Event('change', {bubbles: true}));
			}
			narrow();
		});
		box.addEventListener('focus', function () {
			moved = false;
			narrow(free);
		});
		box.addEventListener('blur', function () {
			// After the mousedown above has had its turn.
			setTimeout(function () { list.style.display = 'none'; }, 0);
		});

		box.addEventListener('keydown', function (event) {
			if (event.key === 'ArrowDown' || event.key === 'ArrowUp') {
				moved = true;
				if (shown.length) {
					// WITHIN WHAT IS DRAWN, reaching for the next chunk on the
					// way down. Wrapping against the whole match list instead
					// would make one press of ArrowUp draw all 1,134 rows to
					// land on the last of them, which is the cost chunking is
					// here to avoid.
					if (event.key === 'ArrowDown') {
						if (active + 1 >= drawn) grow();
						active = stepTo(active, 1);
					} else {
						active = stepTo(active, -1);
					}
					paint();
					var on = list.querySelector('.smscombo-on');
					if (on && on.scrollIntoView) on.scrollIntoView({block: 'nearest'});
				}
				event.preventDefault();
				return;
			}
			if (event.key === 'Escape') {
				list.style.display = 'none';
				event.preventDefault();
				return;
			}
			if (event.key === 'Enter') {
				// IN A PICKER, ALWAYS stopped, picked or not.
				//
				// That box sits inside KoL's own form, and Enter in a text
				// field submits the form it is in -- which on those pages
				// means moving items. Choosing an item and moving it are not
				// the same decision and must not share a key. The buttons KoL
				// already drew are how the form is submitted.
				//
				// IN A FREE BOX, only when you arrowed into the list, because
				// there Enter is the page's own key for "go" and the text you
				// typed is already the answer. Arrowing is the one moment you
				// have said you want a row instead.
				if (free && !moved) {
					list.style.display = 'none';
					return;
				}
				choose(active);
				event.preventDefault();
			}
		});

		// Whatever the select already says, so the box opens agreeing with it.
		if (select.selectedIndex >= 0) {
			var now = select.options[select.selectedIndex];
			if (now && now.value !== '0' && now.value !== '') box.value = now.text;
		}

		// FOR A LIST THAT CHANGES WHILE THE PAGE IS UP, which is the Maximizer's
		// -- its recent expressions grow by one every time you maximize. KoL's
		// own lists never change, which is why optionsOf() is read once and not
		// per keystroke; a page that rebuilds its options says so here.
		select.smsComboReload = function () {
			all = optionsOf(select);
		};

		select.smsComboBox = box;
		return box;
	}

	// FOR A PAGE THAT BUILDS ITS OWN SELECT, which the sweep and the observer
	// below cannot serve: the observer's callback is a microtask, so a page
	// that appends a select and wants its box in the same breath would have to
	// wait a turn for one. Calling this gets the box back there and then.
	window.smsCombo = combo;

	function sweep(root) {
		var selects = (root || document).querySelectorAll('select');
		for (var i = 0; i < selects.length; i++) combo(selects[i]);
	}

	sweep(document);

	if (window.MutationObserver) {
		new MutationObserver(function (records) {
			for (var i = 0; i < records.length; i++) {
				var added = records[i].addedNodes;
				for (var j = 0; j < added.length; j++) {
					if (added[j].nodeType !== 1) continue;
					if (added[j].tagName === 'SELECT') combo(added[j]);
					else sweep(added[j]);
				}
			}
		}).observe(document.documentElement, {childList: true, subtree: true});
	}
})();
