# cowl-mafia-summoner

**Summon my Summoner** — a KoLmafia relay page listing every monster you could
put in front of you on purpose, beside the three ways of doing it: what it
drops, where it lives, whether a fax bot carries it, whether a wish can name
it, and whether the Mimic DNA Bank will hand you an egg of it.

It is read-only. Nothing on the page sends a fax, makes a wish, spends familiar
experience or uses an egg. The single exception is the Refresh button described
below, which reads the bank and puts your familiar back.

## Install

In KoLmafia's own CLI, not your shell's — `git checkout` here is mafia's
command for installing a script project, which a terminal has no idea about:

```
git checkout https://github.com/ivanlei/cowl-mafia-summoner
```

It arrives in the relay menu as **Summon my Summoner**. Nothing else is needed:
no other script, no shared stylesheet, no build step and no CDN.

Mafia copies only the folders it knows — `scripts`, `data`, `images`, `relay`,
`ccs`, `planting` — so what lands is `relay/` and nothing else. The tests and
their fixtures stay behind in the checkout under `git/`, which is right for
using the page and not enough for working on it: `tools/dev-install.sh` is what
puts those where KoLmafia's CLI and the tests can read them.

## Why both routes on one page

The DNA Bank has no relay page at all, and KoLmafia stores nothing about it. As
measured on 2026-12-06, its extract list runs to **1,443** monsters, **1,434**
of them already unlocked, against **612** the fax bots carry between them and
**1,252** a wish can name. So availability is nearly always "yes" and the real
question is what a summon costs you:

| route | cost |
|---|---|
| fax | your clan's one fax for the day |
| wish | one of three monster summons a day, from a genie bottle or a pocket wish |
| DNA Bank extract | 100 familiar experience and one of 11 daily egg slots |

The row says whether each route reaches the monster; the panel behind a click
says what it would cost.

**The three routes do not reach the same monsters.** A fax and an extraction
both need a *copyable* monster; a wish does not, and 209 copyable monsters
cannot be wished for at all (the Cyrpt's, barring the bugaboo). Going the other
way, 24 are reachable by **nothing but a wish** — the old Sorceress' Tower
stairs monsters, retired from the game, which KoLmafia marks `NOCOPY WISH`.
They have rows here for that reason, and the panel says plainly that KoLmafia
has no usable numbers for them: those were puzzles beaten with the right item,
not fights.

## What is on the page

One row for every monster some route reaches and that has an id of its own —
**1,461** — with its picture, its name linked to the wiki, its phylum, what it
attacks with, where it lives, how many things it drops, what those drops are
worth twice over, the three route columns and the Sword column. The ~900
monsters no route reaches get no row: three columns saying no explain nothing.

A dozen more are left out for having no id at all: they are KoLmafia's name
for a monster that is really several — the four Elfbot variants, the Slime
Tube's forms, the ancient protector spirit — and no route can name one of
those, since a bot's command is an id and the bank's list is a dropdown of
ids.

**Likely and Long run** both answer "is this one worth summoning", and they
disagree, which is why there are two of them. Set **+item** to the item drop
bonus you will be wearing for these fights and **kills** to how many you mean
to get. Nothing is read off your character: +item is what you will be wearing
*then*, which is rarely what you have on while reading this page, and a number
of kills is a plan rather than a fact. Both are remembered across a reload.

A drop's chance is KoLmafia's own formula — its rate raised by +item and
capped at 100%.

- **Long run** is chance × kills × price. It is what the drops average out to
  if you did this over and over, and it counts fractions of items.
- **Likely** rounds the count to whole items first, then multiplies. It is
  what one batch of this size most likely hands you.

The gap between them is a rare drop of an expensive item. At +250% and 25
kills the Tin of Submardines is **1,113,299** long run and **2,200** likely:
all but 2,200 of that is a 0.1% sardine can key listed at 44 million, which
you will see once in forty batches. Sorting by Long run puts those rows at the
top of the page; sorting by Likely puts monsters you can actually farm there.

The rounding is not arbitrary. For a drop rate *p* over *n* kills the count is
Binomial(*n*, *p*), whose median is always floor(*np*) or ceil(*np*) — so
rounding picks the right one of the two. Checked against the exact median
summed from the pmf over 64 rate/kill pairs: rounding is wrong 8 times and
flooring 15, never by more than one item. Because rounding goes up as well as
down, Likely can exceed Long run on a row whose drops sit just past a half
(the ghastly organist reads 1,027,638 against 999,093).

**A multidrop gives several of the item, and the count is not in KoLmafia's
API.** Krakrox the Barbarian's row in mafia's own monster data reads `3 time
residue (m100)`, and that 3 reaches no script: the record `item_drops_array`
answers with is `{item drop; float rate; string type;}`, and `itemCount()` has
three references in all of KoLmafia, none of them script-reachable. The monster
proxy has no count, nor does any library function that takes a monster;
`monster_manuel_text` carries no drop list at all; and the two CLI commands that
do print the count take a *location*, which is no use for a monster you summon
rather than walk into — Krakrox has none.

So the counts come from mafia's own data file, over the one route a script has
to it: `file_to_array` hands an `http`/`https` name straight to
`DataUtilities.getReader`, so it can fetch a URL. 174 counts for 79 drops on 75
of these rows (180 multidrops exist; six are on monsters with no id of their
own, which this page excludes anyway). They are cached in
`data/sms_multidrop.txt` for a week, because the file is 429KB and the page
would otherwise fetch it on every draw. A failed fetch is never fatal: the old
cache stands however stale, and with no cache at all every count falls back to
1 and the row keeps the marker that says it gives several — the behaviour this
replaced, so the worst case is the old answer rather than a new wrong one.

The count multiplies the *drops*, so Likely rounds twice and each rounding is
the median of the thing it describes: how many of the kills dropped anything,
then how many items those kills handed over. A range like `8-12` counts as its
midpoint and the panel still shows `×8-12`, since the data was never more
precise than that. Krakrox at 25 kills reads 247,500 rather than the 82,500 he
read before.

Prices are KoLmafia's stored mall prices, not a mall search: a search is a
request to the game and this asks after 3,861 items every time the page is
drawn. Where there is no mall price, an untradeable item's autosell stands in;
299 drops have neither and are honestly worth nothing.

Some things are *not* counted, and a **+** beside a number says so — hover it
for which. The two columns carry their own marker, because Likely leaves out
one thing more than Long run does:

- **a drop too rare to show up in this many kills**, from Likely only — the
  one the whole column exists for. Long run has it.

- **conditional drops**, unless you tick *count conditional drops*. They only
  fall while their quest is open. They are 602 of the 3,861 drops here but
  **48% of all the Meat**, because they are quest items with mall prices, so
  counting them by default would hang a few hundred thousand Meat on monsters
  that today drop nothing of the sort.
- **pickpocket-only drops** and **accordion steals**, which you do not get by
  killing the thing at all.
- **drops with no known rate**. A rate of 0 in KoLmafia's data means nobody has
  measured it, which is not the same as a rate of nothing — folding those in as
  zero would print "worthless" where the truth is "unmeasured".
- the count on a **multidrop** that is not in the cache — one added to the game
  since the last fetch. Those are counted as one; the 174 that are in it are
  counted in full and raise no marker.

A drop flagged `f` is counted at its own rate and **+item is not applied** —
mafia prints "(no modifiers)" beside those, and they are the 0.33% boss gear
drops, which are most of the richest rows by Long run and almost none of the
richest by Likely.

**The Sword column** is not a fourth route. The Sword of S Words has a combat
skill, *%fn, kill a lot of these guys*, that marks the monster you are fighting;
every monster you fight after that drops the marked one's loot instead of its
own, up to 100 times a day from three casts. So the column says whether this
row's drop table is one you could be collecting all day, rather than once per
summon — which is the question the Meat columns beside it raise.

The skill is simply not offered in a fight against an uncopyable or a boss
monster, so a row qualifies on both counts: copyable, and not a boss. Today
that is every row but the 24 wish-only ones above, since KoLmafia flags 410
bosses and not one of them is copyable. Both halves are still tested, because
that is a fact about this week's `monsters.txt` and not a rule.

Worth knowing against the exclusions above: the sword **does** copy conditional
and pickpocket-only drops out of the marked table. A row's Value with the tick
off is therefore a floor for what the sword route would actually yield, not an
estimate of it.

**The Wish column** is KoLmafia's `NOWISH` flag, which is how the game states
it too: the wiki keeps a list of the monsters you *cannot* wish for rather than
a list of the ones you can.

**The Mimic column has four answers, not two.** *yes* means the bank can
extract it now; *N short* means the bank carries it but it is that many
donated samples away from being unlocked for everybody; *no* means the bank
does not carry it; and **?** means this page has not read the bank yet, which
is not the same as a no.

**Click a row** for the rest: every drop with its icon, its rate, how it
behaves (pickpocket only, conditional, a fixed rate), how many of it those
kills should yield, what one of it sells for, and both of the totals that
multiplies out to — the row's two numbers are sums nobody can check from the
outside, so the panel shows the working, every factor stated, through the same
code as the columns; the monster's attack, defence,
HP and meat — computed at your level, so a scaling monster's numbers are the
ones you would actually face; every zone it appears in; its Book of Facts
fact; and each route it has with what that route costs.

**Find** matches a monster's name, anything it drops, any zone or area it is
in, and any category a bot files it under.

**Filters** group by how it can be summoned — the three routes are one group,
so ticking two shows rows with *either* — then phylum, what it attacks with,
where it lives, a handful of flags (a boss, can be instakilled, has a fact), and the bots' own categories, which are kept beside
ours rather than instead of them: a bot's grouping says something no game
datum does, and the bots do not agree with each other about it. Ticks within
a group are *any*; across groups, *all*.

## Refresh the DNA Bank

The bank's page exists only while the Chest Mimic is your active familiar, so
reading it means a familiar swap, which is why it is a button and never
automatic. It asks first, then notes what you have out, puts the Mimic out,
reads the page, **leaves without answering either of the page's two options**,
and puts your familiar back.

That last part is the whole care in it. The page is a choice with two submit
buttons: one spends 100 familiar experience and one of the day's eleven eggs,
the other gives away a monster from your own egg. Neither is what somebody
pressing *Refresh* asked for, so the script drops the choice by visiting
`main.php` instead of submitting anything. Verified against the game: no turn
spent, no egg obtained, none donated, no familiar experience gone, and the
familiar back whether or not it had to be swapped.

What it stores, in `data/sms_bank.txt`, is numbers: a monster id and how many
samples it still needs. The page's **donate** list — which is the contents of
*your* egg — is never parsed, never cached and never shown.

## Checking it

```
python3 .github/check.py
```

ASH symbols and reserved words, the `replace_string(...).to_int()` buffer trap,
the JS tests, and a hygiene sweep over every tracked file *and every commit
message*. None of it needs KoLmafia.

What it cannot do is compile ASH, or run the parsers. For those, in KoLmafia's
CLI after `tools/dev-install.sh`:

```
call scripts/sms_data.test.ash
```

That pins the two things this script reads but did not write. A fax bot's list,
in both shapes the bots write it: an id in square brackets at the front of the
command, or an id hidden in an HTML comment inside the name of a file that is
escaped twice over. And the DNA Bank's page, which carries **two** lists of
monsters — the bank's, and the contents of your own egg. The test reads the
bank's and checks that the other is ignored, because that is the one mistake
here that would put your own state on the page.

It also pins the drop pack the Meat columns read — the exact strings
`tests/sms.test.js` parses back, so the two halves of that format cannot drift
apart — and checks over the real catalogue that a price saying it came from
the mall came from the mall and one saying autosell came from autosell, which
is how the fallback order would go wrong if it ever did.

`tests/sms.test.js` runs under `node` with no browser, and pins the filter
rule — any within a group, all across groups — along with the agreement
between the page and its script about what a filter token is called. The two
files have to spell a prefix the same way, and a tick whose prefix the script
does not know filters nothing while looking perfectly fine.

It pins the Value arithmetic in the same way: the +item formula and its 100%
cap, a fixed-rate drop refusing to scale, every flag that cannot be counted
and the marker each one raises, and the two number formats — because a 0.1%
drop over one kill printed as "0" next to 44,444 Meat is the panel
contradicting itself. And because a column was inserted in the middle of the
table, it checks that the headings the page writes and the column map the
script sorts by are the *same list*: out of step, sorting silently sorts a
different column and nothing anywhere says so.

## Licence

0BSD — see `LICENSE`. Two things in here are not ours:

- Monster names, item names and zone names are Asymmetric Publications'. The
  fixtures under `testdata/` are written by hand in the shape of the real
  pages rather than captured from the game, so no account's state is in here.
- The page shows KoL's own monster and item pictures by fetching them through
  your session as it draws. None of that is redistributed here; this
  repository holds no game art.
