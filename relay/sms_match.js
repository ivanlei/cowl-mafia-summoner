// sms_match.js -- how something you typed is matched against a name.
//
// These rules were worked out against two real lists of KoL item names, 2,934
// and 1,337 of them, with every name that forced a rule written down. A second
// implementation of them would get a different ten names wrong, so they live
// here on their own and whatever narrows a list of names reads them.
//
// WHAT IS MATCHED AGAINST, which is not the name as written.
//
// KoL punctuates item names and a person typing does not. There is an item
// called `"meat" stick`, and "meat stick" -- the obvious thing to type, and
// what the item is called out loud -- is not a substring of it. Nor is
// "drink me" of `"DRINK ME" potion`, nor "ben gal balm" of
// `Ben-Gal&trade; Balm`.
//
// So both sides lose their punctuation and the query is matched a word at a
// time: every word has to appear, in any order. One word behaves exactly as a
// substring search did, which is the common case; several words stop being a
// demand that the name be punctuated the way you guessed.
//
// An accent is punctuation for this purpose too, and dropping it with the rest
// is not good enough: `black garden rose` with an accent, flattened on the
// pattern below alone, is "black garden ros ", which "rose" -- the only thing
// anybody is going to type -- does not match. So the accent comes off the
// letter rather than out of the word: NFD splits an accented letter into the
// letter and its mark, and the marks are removed. Nine of the ten non-ASCII
// names in that second list come back typeable that way; the tenth answers to
// its first word either way.
//
// An apostrophe and a quote are DROPPED rather than turned into a space, and
// everything else becomes one. `Dolphin King's map` has to answer to "dolphin
// kings", which it does not if the apostrophe leaves a gap -- the words would
// be king and s, and "kings" is neither. `"meat" stick` wants the quotes gone
// the same way. A hyphen keeps its gap, because `ten-leaf` really is two
// words.
//
//   var hay = window.smsFlatten(name);          // once, when the list arrives
//   var words = window.smsWords(box.value);     // once per keystroke
//   if (window.smsMatches(hay, words)) { ... }  // per candidate
//
// THE FLATTENING IS SPLIT FROM THE MATCHING because the two happen at
// different rates. A list is flattened once and a query once per keystroke,
// and flattening the haystack inside the match would be a few thousand
// normalize() calls per letter typed. Callers keep the flattened form beside
// the thing it describes.

(function () {
	'use strict';

	// A second load is a no-op: a page may ask for this itself and also load
	// something else that asks for it.
	if (window.smsFlatten) return;

	window.smsFlatten = function (text) {
		return String(text == null ? '' : text).toLowerCase()
			.normalize('NFD').replace(/[\u0300-\u036f]/g, '')
			.replace(/['\u2019"]/g, '')
			.replace(/[^a-z0-9]+/g, ' ').replace(/^ | $/g, '');
	};

	// The query as the words to look for. An empty query is no words, which
	// smsMatches answers true to -- "nothing typed" is not a filter.
	window.smsWords = function (query) {
		return window.smsFlatten(query).split(' ').filter(function (w) { return w; });
	};

	// `hay` is already flattened; `words` is already split. Every word has to
	// appear somewhere in it, in any order.
	window.smsMatches = function (hay, words) {
		for (var i = 0; i < words.length; i++) {
			if (hay.indexOf(words[i]) < 0) return false;
		}
		return true;
	};
})();
