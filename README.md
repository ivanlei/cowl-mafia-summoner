# cowl-mafia-summoner

Three KoLmafia relay pages over questions the game will not answer for you.

**Summon my Summoner** lists every monster you could put in front of you on
purpose, beside the three ways of doing it: what it drops, where it lives,
whether a fax bot carries it, whether a wish can name it, and whether the Mimic
DNA Bank will hand you an egg of it.

**Meowster Thief** lists every item a Cat Burglar could steal, one row per
drop, ranked by what a heist is worth spending on. Same data module, same
stylesheet, a different question — see its own section below.

**Beret Busking** ranks every busk your gear can reach by how much of whatever
you asked for it gives, and will dress you for one and cast it.

The first two are read-only. Nothing on either page sends a fax, makes a wish,
spends familiar experience, uses an egg or runs a heist. The single exception is
the Refresh button described below, which reads the bank and puts your familiar
back.

Beret Busking is the one page here that spends something, and it takes two
clicks to do it — see **What it spends** in its own section.

## Install

In KoLmafia's own CLI, not your shell's — `git checkout` here is mafia's
command for installing a script project, which a terminal has no idea about:

```
git checkout https://github.com/ivanlei/cowl-mafia-summoner
```

It arrives in the relay menu as **Summon my Summoner**, **Meowster Thief**,
**Beret Busking**, **Maximizer**, **Moods** and **Fax** — mafia makes one entry
per `relay_*.ash`, naming it after the file.
There is no build step and no CDN — but one other project comes along with
it. `dependencies.txt` at the root names `libraryaddict/KolItemPrices`, which
mafia reads on checkout and again whenever that file changes in an update, so
Irrat's price file arrives with this page and the Meat columns have their
default source. A copy you already have is left where it is:
`ScriptManager.installDependency` returns the moment the project's folder
exists and clones only when it does not.

The branch on that line is deliberate. Mafia's project id is
`<user>-<repo>-<branch>` and `GitManager.getRepoId()` appends nothing when the
branch is null, so a line reading only `github libraryaddict/KolItemPrices`
looks for a `libraryaddict-KolItemPrices` nobody has — and clones a *second*
copy beside the `libraryaddict-KolItemPrices-master` already there. Anyone
writing a dependency line of their own wants the branch on it.

Mafia copies only the folders it knows — `scripts`, `data`, `images`, `relay`,
`ccs`, `planting` — so what lands is `relay/` and nothing else. The tests and
their fixtures stay behind in the checkout under `git/`, which is right for
using the page and not enough for working on it: `tools/dev-install.sh` is what
puts those where KoLmafia's CLI and the tests can read them.

## What it needs

A KoLmafia new enough to install script projects. Type `git list` in the CLI:
if it answers, you are fine, and if it calls the command unknown, update first.

**The Fax columns need KoLmafia to have the bots' lists**, which it downloads
the first time you ask it about a fax and not before. Until then the page is
not wrong so much as uninformed — every Fax cell reads *no*, because as far as
the data goes no bot carries anything. Open the Fax panel once, or run `faxbot`
in the CLI, and the lists arrive in `data/`.

**The Mimic column reads `?` until the bank has been read**, which is the
Refresh button below, and that needs a Chest Mimic as your familiar. A `?` is
not a *no*: it says this page has not looked.

**The Meat columns want Irrat's price file**, `data/irrats_item_prices.txt`,
which the dependency above installs. It is read off the disk rather than
fetched — `git update` is what keeps it current — so it costs the page no
request. Without it the page still draws every number, on KoLmafia's own
stored prices instead, with the *KoLmafia prices* tick ticked and disabled and
a line at the top saying why. Nothing is estimated and nothing is missing in
that state; it is the coarser of the two sources, described below.

**The page reaches the network, which a relay page usually does not.** Twice,
for two of KoLmafia's own data files: `monsters.txt` for how many of an item a
multidrop gives, and `zonelist.txt` for what a zone is called and what it sits
inside. Neither is in this repository, both are fetched from KoLmafia's own
source, each is cached for a week in `data/`, and a failed fetch is never fatal
— the page falls back to what it showed before either existed. Nothing else
here talks to anything; the Refresh button is the only thing that touches the
game.

Drawing all 1,461 rows takes about eight tenths of a second, the fetch
included.

## Why all three routes on one page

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

The row says whether each route reaches the monster. What each one costs is
the table above and not repeated per monster: the answer is the same for every
row, so the panel behind a click says nothing about it.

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
**1,461** — with its picture, its name linked to the wiki, where it lives, what
its drops are worth twice over, the three route columns and the Sword column.
There was a Drops column, a count of the kinds of thing it drops, and it is
gone: a tally is not a quantity anybody acts on, since two worthless drops
outrank one worth a million, and the two Meat columns next to it already
answered the question it was standing in for. Every drop is still listed in the
panel, and the *has drops* filter still finds the rows that have any. The
~900 monsters no route reaches get no row: three columns saying no explain
nothing.

A monster's phylum and what it attacks with are *not* columns. They were, and
neither one answers the question this page is for — nothing here is summoned
because of its phylum — so the table lost both, along with their filter
groups. Both are still in the panel, as two of the Monster Manuel icons below —
with the Manuel's own sentence on each as its title — and the find box still
matches them either way, so "beast" or "sleaze" still finds rows.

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
of kills is a plan rather than a fact. Both are remembered across a reload, as
is the **KoLmafia prices** tick beside them, which picks which of the two price
sources below the Meat is worked out from.

A drop's chance is KoLmafia's own formula — its rate raised by +item and
capped at 100%.

- **Long run** is chance × kills × price. It is what the drops average out to
  if you did this over and over, and it counts fractions of items.
- **Likely** rounds the count to whole items first, then multiplies. It is
  what one batch of this size most likely hands you.

The gap between them is a rare drop of an expensive item. At +250% and 25
kills the Tin of Submardines is **502,188** long run and **2,200** likely:
all but 2,200 of that is a 0.1% sardine can key priced at 20 million, which
you will see once in forty batches. Sorting by Long run puts those rows at the
top of the page; sorting by Likely puts monsters you can actually farm there.

That row is also the plainest look at the two price sources. Tick *KoLmafia
prices* and its Long run becomes **1,113,299**, because mafia's feed holds the
same key at 44 million — and Irrat's file adds what mafia's cannot: nobody
bought one last week, and the last one that sold went for 19,999,999.

The rounding is not arbitrary. For a drop rate *p* over *n* kills the count is
Binomial(*n*, *p*), whose median is always floor(*np*) or ceil(*np*) — so
rounding picks the right one of the two. Checked against the exact median
summed from the pmf over 64 rate/kill pairs: rounding is wrong 8 times and
flooring 15, never by more than one item. Because rounding goes up as well as
down, Likely can exceed Long run on a row whose drops sit just past a half
(the ghastly organist reads 1,008,000 against 980,000).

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

**Prices come from one of two sources and the *KoLmafia prices* tick picks
which.** Neither is a mall search: a search is a request to the game, and this
asks after 3,861 items every time the page is drawn. Unticked, which is the
default, the figure is Irrat's — `data/irrats_item_prices.txt`, from the
`libraryaddict/KolItemPrices` the Install section installs for you. Ticked, it
is KoLmafia's own stored mall price: the ask on the 5th cheapest copy, as
recorded by whoever last searched for one.

Irrat's is the default for two reasons, both measured over the two files as
they stand today:

- **Mafia's feed reports a parked price as a market price.** 36 of its items
  are above 100 billion Meat. Long run multiplies a drop rate by that figure,
  so one item nobody is really selling can carry a whole row — the sardine can
  key above is the mild version of it.
- **Mafia's feed has no volume at all.** 3,930 of Irrat's 8,561 items — 46% —
  sold nothing in the last week, and mafia's feed cannot tell you which, so a
  price nobody has ever paid reads exactly like one somebody pays daily.

It is not a wholesale re-pricing, which is the other half of why it can be the
default: the median ratio between the two is exactly 1.000, 36% of prices are
identical and 92% are within a factor of two. The disagreement is concentrated
at the cheap end and at the parked prices, which is the correction worth
having, and is why the popup shows both rather than only the winner.

Irrat's own header is explicit that its prices are for valuation and not for
maximising profit: they ignore `well_stocked` and store limits. That is the
right trade for a page answering "is this worth summoning". Its `last checked`
column also refreshes only every three days for an item whose price has not
moved, so a figure can be older than it looks — and neither source shows its
age here.

Either way the fallback is the same chain, one link longer for Irrat: its
price, then KoLmafia's stored mall price, then an untradeable item's autosell,
then nothing. So the Irrat source can never be worse covered than the tick —
the 87 items its file writes as `-1`, and anything missing from it, fall
through to the exact figure the tick would give. On today's 3,861 drops that
middle link never fires: every drop mafia prices, Irrat prices too. 73 are an
autosell either way, and 299 have no price from either and are honestly worth
nothing.

### Whether the Meat is real

A price is what one copy went for. It is not a promise that a second one will,
and the gap between those two is wide enough here to make a rich-looking row
worthless: a drop priced at 400,000 Meat with nothing sold all week prices a
monster at four hundred thousand it cannot be sold for.

So a **green edge** marks the rows whose Meat you could actually realise, and
the **high sales volume** filter shows only those. A drop counts as moving
when last week's sales are at least **95%** of the number you would collect,
and a row is marked when at least **95% of its Likely Meat** is in drops that
do. At +1000% over 90 kills that is **252 of the 1,205** rows with anything to
collect.

**Weighted by Meat, not counted**, and that is the whole of the design. The
obvious rule — a monster's total sales against its total expected drops —
hides exactly what this is for. The alielf drops three lunar isotopes and an
elven medi-pack; the isotopes sold 2,212 copies last week and the medi-pack
none, and the totals (360 collected against 6,636 sold) clear the bar on the
strength of the isotopes while a fifth of the row's Meat sits in something
nobody buys. Summed, 435 rows qualify; per drop, 214; weighted by Meat, 252 —
and the 252 are the ones where the figure in the Likely column is a figure you
could get. The alielf is at 80% and is not among them.

Both sides of the comparison are whole items, from the **Likely** column
rather than Long run: a mean counts fractions of items nobody holds and
nobody can sell.

The marks are per drop too, in the panel's **Sold/wk** column, which is where
to look when a row you expected to be green is not:

| | meaning |
|---|---|
| green | a week's sales cover what you would collect |
| red | they do not — this is the drop holding the row back |
| grey, italic | Irrat's file has no row for the item, so nobody counted |

That last one is **not** the same as a zero and is never treated as one. A
zero is a finding — 46% of priced items sold nothing last week — while an
absence is silence, and silence cannot make a drop liquid. 35 rows have a
drop worth Meat that nobody counted; they are not marked, and the panel says
why rather than letting them read as dead.

Three numbers move with the toolbar, because all three are answers about what
*you* would collect: at 5 kills 473 rows qualify, at 500 only 71. And on
KoLmafia's prices nothing qualifies at all — its feed has no sales column, so
the tick's count reads **—** and the empty table says so rather than leaving
you to wonder.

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
and pickpocket-only drops out of the marked table. A row's Value with *count
conditional drops* off is therefore a floor for what the sword route would
actually yield, not an estimate of it.

**The Wish column** is KoLmafia's `NOWISH` flag, which is how the game states
it too: the wiki keeps a list of the monsters you *cannot* wish for rather than
a list of the ones you can.

**The Mimic column has four answers, not two.** *yes* means the bank can
extract it now; *N short* means the bank carries it but it is that many
donated samples away from being unlocked for everybody; *no* means the bank
does not carry it; and **?** means this page has not read the bank yet, which
is not the same as a no.

**The head of the panel is laid out like the relay browser's own fight page**,
which is the Monster Manuel's entry rearranged: the monster's picture, then its
name and its facts in the middle, then the Manuel's badges beside them —
attack, defence and HP with the game's own icon beside each, and its three
flavour icons for phylum, element and initiative. Beside the facts rather than
out at the panel's right edge: the panel is as wide as its drops table, which
is wider than this head needs, and against that far edge the badges read as a
separate thing from the monster they describe.

Every fact in the middle is one label-and-value line, as the fight page writes
them: *Sub-type*, *Instakill*, *BofA* — the Book of Facts line, a factoid in
the Manuel's own sense — and *Meat*. The label is the bold half, so the labels
read down the block as a column; the answers vary in length, and a bold one
made every line look like a heading of its own. Instakill answers *Yes* or *No* rather
than appearing and disappearing, because the 50 rows of 1,461 that cannot be
instakilled are the ones where a missing line is the thing a reader must not
have to notice; a fact the monster has not got reads *none* for the same
reason. The Meat is one of those lines rather than a fourth badge: it is a
range more often than not, and a 30px icon made the one number nobody came
here for the loudest thing in the panel.

The phylum and the element are **not** written out in words beside all that.
The two icons say them, each carrying the Manuel's own sentence as its title,
and a line repeating what the icon above it shows is a line doing nothing. A
sub-type stays — a ghost, a skeleton, a snake — because no icon says that one.

The icons come from KoLmafia's `/images/itemimages/`, the same place the
monster pictures already do, so nothing new is fetched and there is still no
CDN. The filenames and the sentences on them were read off the real Manuel
(`questlog.php?which=6`) rather than guessed, which is why the element titles
carry their weaknesses word for word and the articles are uneven: *a Beast*,
*an Orc*, *Undead*.

The numbers in it are not the Manuel's. The Manuel prints the flat data; these
are KoLmafia's, worked out at your current Monster Level, which is the figure
that decides whether a fight is worth starting. The gap between the two is
exactly the Monster Level on each of attack, defence and HP and KoLmafia's own
`initPenalty()` on initiative — checked monster by monster against the game's
own Manuel pages, which is also where the one phylum no sampled page carried,
*mer-kin*, is the only entry in the icon map that follows the pattern rather
than a page.

**Click a row** for the rest: every drop with its icon, its rate, how it
behaves (pickpocket only, conditional, a fixed rate), how many of it those
kills should yield, what one of it sells for, and both of the totals that
multiplies out to — the row's two numbers are sums nobody can check from the
outside, so the panel shows the working, every factor stated, through the same
code as the columns. That drop table is a tab per price source, so the two can
be read against each other on one monster without re-pricing the 1,461 rows
behind the panel. A tab opens on whichever source the tick has selected, so the
panel and the row's own cells agree at first sight, and clicking the other tab
changes nothing else — not the row, not the tick, and not the size of the panel
itself: both tables are laid out, one on top of the other, and a click only
changes which one is painted. Drawing the chosen one on demand moved the box
by up to 110px and, since it is centred, slid it sideways under the pointer.
Irrat's tab carries the two columns its file has and mafia's feed has not: how
many sold in the last week,
and what the last one went for. A drop that sold nothing reads `0`, which is
the whole point of the column, while one Irrat's file has no row for at all
reads `—`. Then the monster's attack, defence,
HP and meat — computed at your level, so a scaling monster's numbers are the
ones you would actually face; every zone it appears in; its Book of Facts
fact; and each route it has with what that route costs.

**Where it lives is one axis, and it is named the way a person would name it.**
KoLmafia's own zone list is a tree, and a monster is filed under its zone's name
plus every name above it that is not a root's.

Both halves of that rule earn their place. Climbing all the way up puts 265 of
these monsters under *Seaside Town*, a filter that tells a reader nothing.
Stopping at the monster's own zone loses *Spookyraven Manor* altogether, because
the Manor has no locations of its own — its floors are four separate zones
(`Manor0` to `Manor3`) under a parent that is only a parent. Keeping a root when
it is the monster's *own* zone is right, and is not the same thing: the ~20
monsters whose zone really is Town do live in town proper.

| place group | climbing all the way | **this rule** | own zone only |
|---|---|---|---|
| Seaside Town | 265 | **21** | 21 |
| Removed Areas | 264 | **gone** | 0 |
| Big Mountains | 96 | **21** | 21 |
| Time-Twitching Tower | 59 | **58** | 58 |
| Spookyraven Manor | 56 | **50** | 0 — no such group |
| Elemental International Airport | 48 | **48** | 0 — no such group |

That leaves **107 groups, the largest 58**. (The right-hand figures count the
page's own rows; the left-hand ones every copyable monster, which is a slightly
wider set, so they sit a little above.)

**The zone's name is the one thing ASH will not tell you about a location.** The
location proxy offers `zone`, `parent`, `parentdesc` and `root`; `zone` is
KoLmafia's internal code, and `parentdesc` is the description of the *parent*, so
a Time-Twitching Tower location reports "Seaside Town" and the tower disappears.
"Time-Twitching Tower" is the description of the location's own zone, which lives
in `AdventureDatabase.ZONE_DESCRIPTIONS` and is exposed to no script, and
`file_to_array("zonelist.txt")` returns nothing. So the tree is fetched from
KoLmafia's own `zonelist.txt` by the same route and for the same reasons as the
multidrop counts above, cached a week in `data/sms_zonelist.txt` — 7.5KB, 148
zones — and a failed fetch is never fatal: the old cache stands however stale,
and with no cache at all a group falls back to the raw zone code, which is what
the page showed before this existed.

**There is no group for the bots' own categories any more**, because it was a
second grouping of the same places and a worse one. onlyfax's *Twitch Tower*
named **5** monsters where the Tower holds 58; one of those 5 lives in the
Defiled Cyrpt instead; and easyfax files all **466** of its monsters under the
literal category `None`. Where a category *does* name one of KoLmafia's zones it
now feeds the places above — matched on the slug, so there is no alias table to
go stale, which is how three Crimbo 2017 monsters KoLmafia has no location for
reach *Christmas 2017* and could reach it no other way. Every category is still
searchable in the find box and still named in the panel's *Filed under* line.

**Retired content is a flag rather than a place.** *Removed Areas* is the parent
of Christmas 2023, 2022, 2017 and Past Events, and it is a root — so the rule
drops it, as it drops Seaside Town, and for the same reason: 264 rows is not a
filter. But a monster whose zone is gone from the game can be met by summoning
and by nothing else, which is this page's whole subject, so it joins the flags
instead, where the root of the chain is what decides it.

**Find** matches a monster's name, anything it drops, any zone or area it is
in, and any category a bot files it under — including the categories that no
longer have a filter of their own.

**Filters** live in one of the page's three section boxes (below), and the bar
folds the whole thing away. There is no *Filters* button in the toolbar any
more; the bar is the control. The bar carries the name and nothing else, the
way the game writes one — no count of what is ticked, no second line — and
what a folded box would have said is already on the page, since the tally line
reads *N shown.* whenever anything is narrowing the table.

Inside, nothing is hidden from you. The places were a 20em box that scrolled,
which is the wrong answer once the section folds: a scrolling box inside a page
that also scrolls hides its own contents from anyone who does not notice it has
a scrollbar, and ticks nobody can see are ticks nobody uses. Open, the box is
about 700px of filters; shut, it is one bar.

Filters are four groups, and the rule throughout is that ticks within a
group are *any* while ticks across groups are *all*.

*Can summon with* — **fax**, **wish**, **mimic**, **locked**, **none** — is one
group, so ticking two shows the rows with either. *Cannot summon with* —
**fax**, **wish**, **mimic** — is the same three routes answered the other way,
and it is a **second** group rather than three more ticks in the first for
exactly that rule: asked inside the first group, *wish* and *can't fax* would
OR and narrow nothing, where as two groups they ask for the wishable monsters
no bot carries, which is the question somebody ticking both has in mind. The
mimic tick in either group waits until the DNA Bank has been read, since an
unread bank is not a no.

*Also* is the flags: **has drops**, **has BofA**, **can instakill**, **must
summon** (it lives nowhere, so a summon is the only way to meet it) and
**retired**.

*Where it lives* is the 107 places above, in one group — a monster lives in one
or two of them, so splitting them across groups would AND a tick from each and
show nothing — sub-headed inside it by the root of each place's chain, which is
the division already in the data and the one thing the place names themselves
leave out on purpose. That is what gathers the 24 Christmas years and White
Wednesday under *Removed Areas* and the Spookyraven floors, the Monorail and
the Airport under *Seaside Town*. The 18 roots that name a single place would
be a heading above one tick, half of them repeating it word for word, so those
places share one *Everywhere Else* heading at the end: 14 headings for 107
names.

## The three boxes

The page is divided the way KoL divides its own: a blue bar with the section's
name on it in white, the section's contents under it inside a thin blue border.
*Summon My Summoner* holds the tally and everything you set, *Filters* holds
the ticks, *Monsters (Click For Details)* holds the table. A page that invents
its own headings instead is a page that does not look like the game it is part
of.

Each box is a `<details>` and its bar is the `<summary>`, so tapping a bar
folds that section away — the browser's own folding, with no script, still
working with scripting off — and which way each was left is remembered. The
first bar is the page's `<h1>`: the box whose name is the page's name should
not carry that name twice, once as a heading and once on a bar. Every bar is
the same height and weight, the h1 included, because a section's name is not
more or less important for being the page's name too.

They open as *Summon My Summoner* and *Monsters* open and *Filters* shut: the
filters are the one section you have to ask for, and a page that opens with its
own name and its own table folded away looks broken rather than tidy.

## What the page remembers

Eight KoLmafia preferences, which is where this moved to from the browser's own
localStorage:

| preference | what it holds |
|---|---|
| `smsHeaderOpen` | whether the *Summon My Summoner* box was left open |
| `smsFiltersOpen` | whether the *Filters* box was left open |
| `smsMonstersOpen` | whether the *Monsters* box was left open |
| `smsFilterTicks` | the ticked filters, as their tokens separated by spaces |
| `smsItemBonus` | the *+item* figure the Meat columns are worked out at |
| `smsKills` | the number of kills they are worked out over |
| `smsConditional` | whether conditional drops are counted |
| `smsPriceSource` | `irrat` or `mafia` |

A preference follows the **character**, not the browser, which is the whole
reason for the move: the page opens the way you left it in a second window, in
another browser, and in KoLmafia's own — where three localStorages were three
different memories of one page. It is also something you can read and change in
KoLmafia itself, which is why these are eight named preferences rather than one
line of JSON.

The page writes them into the HTML as it draws: the ticks already ticked, the
numbers already in their fields, the box already open or shut. So the page
arrives filtered rather than drawing all 1,461 rows and hiding 1,200 of them a
moment later.

Saving is the other direction, through `relay/sms_prefs.ash`, coalesced so that
ticking five places in a row is one request. **That endpoint never takes a
preference name from the request.** A relay script is reachable from any page
open in the browser, so a `name=`/`value=` endpoint would be a way for anything
at all to write any of KoLmafia's settings; each of the eight is read from its
own field and checked before it is written, which is also what keeps a stray
newline out of a settings file where a preference is one line.

The first time you load the page after this change it carries your old
browser-stored *+item* and *kills* over once, and takes the old key away.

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

**It can only read the list the bank is showing.** The bank writes its extract
list to a mimic with 100 familiar experience to spend and egg slots left in the
day; short of either it writes a sentence instead of a list, and short of both
an egg and the experience it writes no form at all — a page with nothing on it
a script can recognise as the bank. *Refresh* says which of those it got, in the
bank's own terms and with your mimic's experience in it, rather than claiming the
page was wrong. It also refuses before touching your familiar if you are in a
fight or have another choice open, since the game answers with those instead of
the bank — and because the walk-away above, pointed at somebody else's choice,
would abandon it.

What it stores, in `data/sms_bank.txt`, is numbers: a monster id and how many
samples it still needs. The page's **donate** list — which is the contents of
*your* egg — is never parsed, never cached and never shown.

## Meowster Thief

The Cat Burglar earns a heist for every 10 combat wins, then 20, then 40, 80,
160, 320 — and a heist **ignores the drop rate entirely**: you pick an item off
a list and get it. It also does not use the monster up. One encounter plus the
heists you have banked is that many copies of the same item.

So the decision is never "which monster" — it is **which item**, and this page's
rows are drops rather than monsters. It is a page you read before spending a
resource you waited two hundred fights for.

### What a heist cannot take

Four rules, three of them settled:

| cannot be heisted | KoLmafia's flag | here |
|---|---|---|
| a boss's drop | the monster's `BOSS` | not on the page at all |
| an accordion steal | drop flag `a` | not on the page at all |
| a conditional drop | drop flag `c` | not on the page at all |
| the Sea — "nearly everything there is impervious to pickpocketing" | drop flag `n` | a tick, **off** |

The conditional row was a tick for a while, on the strength of the wiki's own
hedge that *some* modern conditional drops can be stolen while their condition
is met. It is an exclusion now (settled 2026-12-30): the page cannot see
whether your condition holds, the usual case is that the quest is shut and the
drop is not there at all, and a tick that is wrong whichever way it is set is
worse than no row. That removes 804 rows, and 145 monsters whose only takeable
drops were conditional leave the page with them.

### Monsters nothing reaches

Crimbomega is a Crimbo 2014 boss KoL took out of the game. It has no zone, no
fax, no wish and no copy, so every row it drew was an item nobody can ever
heist. KoLmafia's data has no "removed" flag, so three facts stand in for it,
and a monster leaves the page only when **all three** hold:

| fact | read from | on its own it would hide |
|---|---|---|
| named by no location | `get_monsters`, every location | 191 |
| no summon route | Summon my Summoner's `copyable`, `wishable`, fax, sword | — |
| no Monster Manual entry | the monster's `NOMANUEL` | 114 |

The zone column is no use for the first one: it comes from `appearance_rates`,
which answers 0 for anything **your character** cannot meet today, so going by
it would hide 266 monsters including the Mine dwarves and the alien queen.
Summonability is the half that makes the rest affordable — copy, wish, fax and
sword between them rescue 51 of the 64 no-location `NOMANUEL` monsters. And
`NOMANUEL` is what keeps everything an *item or a skill* summons: without it the
first two facts alone hide 99 monsters, among them every BRICKO monster, the
eight seals, the Genie and the five hat hackers, all perfectly fightable and
none named by a location.

Four monsters pass all three facts and are reachable anyway, so they are kept by
id in `mtStillReached`: `oddly-proportioned ghost`, `large-headed werewolf` and
`giant pumpkin-head`, which mafia files under `SpecialMonster.HOLIDAY` and which
turn up at Halloween rather than in any location; and the eldritch horror
`Sssshhsss…`, which an **eldritch rub** summons.

Forty-eight monsters in the catalogue match all three facts, but the heist rules
above had already dropped thirty-nine of them as bosses or as monsters with
nothing takeable. So **nine monsters and fifteen rows** actually leave the page,
led by Crimbomega: `The Unquiet Bones of Claus`, `The Thing in the Basement`,
`Blofeld`, `Caveman Dan`, both 7-Foot Dwarves, `rock snake` and `snakefire in
the grassfire`.

Being wrong here is lopsided — a monster wrongly hidden is a heist you never
learn about, one wrongly kept is a row you can see is silly — so this is a keep
list with no tick, and anything uncertain stays on the page.

The Sea stays a tick because its hedge is the other way round — *nearly*
everything there is impervious, not everything — so the page shows you which
answer it is assuming.

Four more the wiki does not settle at all, each with its own tick:

- **fixed-rate gear** (`f`) — the 0.1%–0.33% drops +item does not move. The
  wiki's exclusion list does not cover them, and Hugs and Kisses — which a
  heist is explicitly a superset of — ignores the drop rate. Against that, the
  collection leaderboards for these items top out in single figures, which is
  not what a mintable item looks like. **On by default.**
- **pickpocket-only** (`p`) — Hugs and Kisses cannot take one, and "any item
  that can be taken with Hugs and Kisses! can be heisted" is a one-way rule.
  **On by default.**
- **quest items** — "most quest items cannot be stolen (notable exception:
  filthworm scent glands)". KoLmafia's own quest flag is the closest a script
  gets to "most", and it is a near fit rather than the rule. **On by default.**
- **ultra-rare monsters** — nothing excludes them and KoLmafia flags their drops
  as ordinary, but no route can summon one and their items sell for hundreds of
  millions. **Off by default.**

They sit in the top box with the `+item` and heists figures, and apart from
*Filters* on purpose: a filter narrows a table the page is sure of, and these
say what the table is **claiming**. Each tick's own title names the rule it is
unsure of and quotes what the wiki does and does not say about it, which is
where that reasoning belongs — beside the tick that acts on it, rather than in
a paragraph above five of them. A row resting on one carries a `?` with the same
words.

**The two kinds of tick do not work the same way.** The filter box's rule is any
tick within a group, all across groups — right for facets ("the Hidden City *or*
the Palindome"). The take- ticks are ANDed over a row's own doubts instead: a
quest item that is also pickpocket-only needs **both** ticked before the page
will claim it, because showing it on one would be the page claiming more than
you asked it to. That is why the two live in separate attributes with separate
predicates, pinned against each other in `tests/mt.test.js`.

### The columns

Icon, Item, Monster, Where, then four numbers the browser works out from what
you set:

| column | what it is |
|---|---|
| Rate | how often the drop falls on its own, at your *+item*. A heist ignores it; it is here because it is what the heist is saving you. **Sort it the other way for the rarest things first** — the question this page was asked for. |
| Meat each | the price, from whichever source is selected |
| Worth | one of the item for every heist you spend |
| Worth stealing | price × the fights a heist saves you. High means expensive **and** hard to get any other way. A ranking rather than an amount of Meat, and the sort the page opens on. |

A rate of 0 in KoLmafia's data means nobody has measured it, not that it never
falls: those rows read `—` and sort last rather than being counted as
worthless.

**+item** is what you would be wearing if you farmed the thing the hard way — it
changes what a heist *saves*, never what it gives. Two flags opt out of it:
a fixed-rate drop, which +item does not move, and a pickpocket-only drop, which
+pickpocket moves instead and this page has no field for. **heists** prefills
from KoLmafia's own counters (`catBurglarBankHeists` plus today's earned from
`_catBurglarCharge`, less `_catBurglarHeistsComplete`) with a line saying so,
because that is arithmetic on mafia's bookkeeping rather than the game's answer.
There is no *kills* field: nothing here is farmed.

A multidrop's count is in the fights-saved denominator and nowhere else. Mafia's
`HeistManager.heist` posts the choice once per item, so one heist is one item;
whether a multidrop hands over several is not something the game has said, and
one is the honest reading of what you get.

### The panel

Clicking a row opens the same Manuel entry Summon my Summoner draws — the same
picture at the size the game draws it, the same badges, the same facts in the
same order — because `smsPure.manuelHead` and `smsPure.whereItLives` build it
for both pages. It is a `smsPure` function rather than a copy for the usual
reason: the first version of this panel *was* a copy, and inside a day it had a
30px picture and a different word for the same fact. This page adds two lines of
its own through the same column of labels — how you could summon the monster,
and whether it is an ultra-rare — and keeps its own table underneath, which is
the one part the two pages genuinely disagree about: the monster's **whole**
menu, including the drops a cat cannot take, each saying which rule took it
away. "Why is the Chest of the Bonerdagon not on this page" is a question the
page should answer rather than leave to silence.

That table carries **Sold/wk** and **Last sold** on Irrat's prices, the same
pair the sibling's panel shows and for the same reason — a price nobody has
paid is not a price. The figure is coloured against **the heists you would
spend**, not against a farming session: a heist hands you exactly one of the
item each time, so three sold in a week is plenty for the one heist you have
banked and nothing at all for the twelve you were saving up. A plain `0` means
nothing moved, which is the point of the column; a `—` means Irrat's file has
no row for the item at all, which is nobody *counting* rather than nobody
buying. Both columns disappear on KoLmafia's prices, which know no volumes —
an empty pair of columns would be a question rather than an answer.

**Every row of that table is three characters in its last column** — `yes`, `?`
or `no` — with the sentence behind it in a title. It read "only if you say so"
and "no — an accordion steal" until the width those words got wrapped them to
four lines of one word each, and every row beside them stood as tall. The `?`
is deliberately the same mark the main table's rows carry, saying the same
sentence, because the page writes that sentence once, server-side, next to the
rule it is about.

**The picture opens KoL's own description, and the name opens the wiki.** Those
are the two things worth knowing about an item you are deciding whether to
steal, and clicking an item's icon is how you read it everywhere else in the
game, so it does the same here — `desc_item.php` keyed by the item's *descid*,
which is the only handle that is reliably the item (the prismatic beret alone
wears 34 names, one of them a different real hat).

The description is drawn **in a box the page puts up**, beside the picture you
clicked, not in the bare 400×200 window the game opens for one. That window is
a second thing to find and close for every item you glance at, it comes up
behind what you are reading on some setups, and a popup blocker eats it with no
sign that anything was asked for — all of it in the way of a question ("what
*is* this?") that a box next to the item answers. The contents are the game's
own markup, enchantments and picture and all, so nothing here can fall behind
what an item actually does; only KoL's own window-resizing script comes off it.
Answers are remembered once fetched, a failed one is not. Click the same
picture again, click away, press Escape or scroll, and it goes.

**Summon my Summoner's panel raises the same box from the same code** — the
whole of it lives at the end of `sms.js`, and each page gives it the element
its panel rewrites and marks its pictures `.sms-desc`. Writing it twice is how
two panels end up with two ideas of what a description is. The monster's name is a wiki
link at the top of the panel and **plain text in the main table**: a column of
blue on 4,675 rows reads as a column of things to click, where the thing worth
clicking is the row.

### Population

Every monster with an id, not only the summonable ones — a cat works on whatever
you walked into. That is ~200 monsters more than Summon my Summoner carries, and
they are reachable only by fighting them where they live; they carry an
**unsummonable** tick in the route group so you can isolate them, and the
*Cannot Summon With* group excludes them the way it already does for fax, wish
and mimic.

### What it remembers

| preference | what it holds |
|---|---|
| `mtHeaderOpen`, `mtFiltersOpen`, `mtDropsOpen` | which boxes were left open |
| `mtFilterTicks` | the ticked filters, as their tokens separated by spaces |
| `mtItemBonus` | the *+item* figure |
| `mtHeists` | the number of heists, once you have typed over the prefill |
| `mtPriceSource` | `irrat` or `mafia` |
| `mtTakeFixed`, `mtTakePickpocket`, `mtTakeQuest`, `mtTakeNoPickpocket`, `mtTakeUltraRare` | each take- tick, one preference each |

Each take- tick gets its own preference rather than a line of JSON for the same
reason the sibling page's eight are named: a tick you can read in a settings file
and set from the CLI is a tick you can script around. `relay/mt_prefs.ash`
saves them, and like `sms_prefs.ash` it **never takes a preference name from the
request** — every field is read by name and checked before it is written.

### Still unsettled

Whether a fixed-rate gear drop or a pickpocket-only drop can really be heisted
is not known. One fight settles both: a monster with one of each, a heist
charged, and `heist` in the CLI. Until somebody does that, they are ticks rather
than assumptions, which is the point of their being ticks.

## Beret Busking

A prismatic beret grants Beret Busking: five casts a day, each handing you a
band of effects decided **entirely by the total power of your hat, shirt and
pants at the moment you cast**. KoL shows you nothing about that. You cast, you
get a band, and what another outfit would have given you is not a question the
game will answer.

KoLmafia knows — `BeretManager` holds the seeded draw and hands it to scripts as
`beret_busking_effects()`. So this page walks every power your gear can reach,
asks KoLmafia what each one busks into, and ranks them.

### The arithmetic, which is KoLmafia's and not ours

    P     = hat × (1 + tao) + pants × (1 + tao + hammertime) + shirt
    Pcap  = P                        up to 1100
            1100 + (P − 1100)^0.8    above it
    meat  = ceil(Pcap / 5) + 1
    count = ceil(Pcap / 100) effects, 10 turns each — Fishy gets 1
    seed  = Pcap + the casts you have already made today

`tao` is 1 with the Tao of the Terrapin. `hammertime` is 3 while Hammertime is
up — so **pants count quadruple with Hammertime, or quintuple with Hammertime
and the Tao**, which is why Hammertime is worth asking for and why the page
offers it as a search of its own.

The page never reimplements the draw or the softcap: `beret_busking_effects(power,
cast)` runs the same seeded code KoL will run. What this repository adds is the
search over outfits, and the question of which of them you could actually wear.

### The hat slot is usually free

A hat's granted skill survives being worn by a **Mad Hatrack** — KoLmafia's
`EquipmentManager.manageConditionalSkills` passes a noncombat self skill through
to the familiar ("hat - Mad Hatrack - willowy bonnet - YES"), and Beret Busking
is tagged `nc,self`. So the beret can sit on the Hatrack and your hat slot is
free for a hat with power in it.

It is worth a great deal, and how much depends on what hats you own: freeing the
slot adds every hat's power to the range and multiplies the number of distinct
powers you can land on, which is the thing the search is walking. The page says
the counts for your own gear under the controls — hat powers, pants, shirts,
reachable powers, effects — so tick the box and watch all five move.

The tickbox is yours either way, and the page says which assumption it is
drawing under. If you have no Mad Hatrack it says so instead and stops offering.

### Two questions, two sections

**Every Busk You Can Reach** keeps the cheapest outfit that reaches each power
and ranks the lot. Pick a modifier from the list — only the ones your reachable
effects actually carry, so nothing in it comes back empty — or type an effect's
name, or leave it on *most effects*.

**Try An Outfit** answers the other one: *if I had this on, what would the busks
be?* The ranked table cannot, because you dress for other reasons and your hat
is rarely the cheapest way to its own power. It is cheap to answer because the
seed is power plus casts made and nothing else, so any outfit summing to the
same P gives the identical busk — three numbers added up and one call.

It shows the rest of today in that outfit, and **stops at a busk that grants
Hammertime**: that triples pants power, so every line after it would be drawn at
a power the outfit no longer has.

### Where a piece could come from

A row's three pieces say where each one is: worn, inventory, your closet, your
display case, Hagnk's, craftable, a coinmaster, an NPC store, or the mall. The
scope and the price limit are the Modifier Maximizer's own three controls, read
from its preferences when this page has none of its own set — and **never
written back**, so a page about busking cannot change what the maximizer does
next.

A mall price here is `historical_price()`, KoLmafia's fifth-cheapest recorded
listing, which is the same number the maximizer screens with. The page never
runs a mall search, and a piece it would have to buy from the mall gets no Busk
button: buy it yourself first, and the button comes back.

### What it spends

The Busk button goes to a page that says exactly what it is about to do — every
piece, where each would be fetched from, and that this is one of your five —
and does nothing until you press the second button.

Then it fetches, dresses, puts the Hatrack out, **checks the power came out to
what the row promised**, casts, and puts all five pieces back. If the power is
wrong it puts everything back and casts nothing, rather than spending a busk on
a band nobody predicted. The put-back is in a `finally`, so a failure half way
through still leaves you dressed as you were.

The check asks KoLmafia for the band twice over: once for the power the menu
promised, once for right now. Neither side of that comparison is this
repository's arithmetic, which is the point of doing it that way.

### What it remembers

`bskEquipmentScope`, `bskPriceLevel` and `bskMaxPrice` are this page's own
copies of the maximizer's three, and `bskHatrack` and `bskHammertime` are the
two tickboxes — those five are written when you press *Apply*, and each is
unset until you do, which is what makes it fall through to the maximizer's own.

`relayBskHead`, `relayBskOutfit` and `relayBskResults` are which sections you
left open. They carry the `relay` prefix the other two pages' folds do because
they are the same kind of thing, written the same way: the browser posts them
to `bsk_prefs.ash` as a section opens or shuts. The five above are the page's
settings rather than the browser's, so they are not named for the relay at
all.

## Maximizer

KoLmafia's Modifier Maximizer has a window in the Swing client and a `maximize`
command in the gCLI, and nothing in the relay browser. This is that window,
drawn where you are playing: an expression, the equipment scope, the price
controls, the eight filters, and the list of suggestions with its two buttons.

Nothing here maximizes anything. ASH's `maximize()` runs KoLmafia's own Java
maximizer — the same code the window and the command run — and hands back the
rows the window would list. The page carries them to the browser and sends your
clicks back.

### What it adds to the window

Three things the maximizer does not tell a caller, worked out in
`relay/mxr_relay.ash`:

**Which toggle a suggestion belongs under.** `maximize()` returns seven fields
and not one of them is which filter produced the row, so the row's *verb* is
read instead — the same word KoLmafia's own filter switches on. It is the verb
of the **last** step of the command, because a chain is acquisition and then
action: the first word of `make X;use 1 X` is about shopping, not about the
row.

**Which suggestions *Equip All* may run.** An allowlist of two verbs, `equip`
and `familiar`, so it fails closed. The obvious rule — an effect boost is not
equipment, and neither is the Horsery — lets `boombox`, `mcd` and `absorb`
through as equipment. A button labelled Equip All should not be the thing that
changes your Mind Control Device, burns one of the day's eleven song changes,
or eats an item.

**Which suggestion a row number means.** The browser sends row numbers, never
commands; the commands come from the file the last maximize wrote. So the most
any page in your browser can get out of the exec endpoint is a suggestion the
maximizer has already made, and only with the password hash a page KoLmafia
drew for you carries.

### One box, not a field and a dropdown

The expression is `relay/sms_combo.js`'s box in its **free** mode: what you
type is the answer, and the list under it is a shortcut to something you typed
before. Focus shows the whole list rather than what matches what is already in
the box, and Enter maximizes unless you have arrowed into the list.

It is not a `<datalist>`, which is what this started as and which was the wrong
tool twice over: a datalist filters its options against whatever is already in
the box — and the box opens holding your most recent expression, so ten entries
showed as the two that happened to contain it — and Safari draws its popup in
the wrong place entirely when the page is inside a frame, which in the relay
browser it always is.

### What it will not tell you

**Why a refusal was refused.** A command that fails tells ASH `false` and
nothing else; KoLmafia's own words go to the gCLI, which has no log of its own
and nothing in ASH reads. The only way back to them is the mirror the gCLI can
be pointed at — and KoLmafia keeps exactly **one** mirror for the whole
process, so a page that opened its own would silently take it away from
anything else using it. So a refused maximize says that it was refused, a
command that would not run names itself, and the reason stays in the gCLI.

### What it remembers

`mxrEquipmentScope`, `mxrPriceLevel` and `mxrMaxPrice` are this page's own
three, written when you maximize. Each is unset until then, which is what makes
it fall through to the maximizer's own `maximizerEquipmentScope`,
`maximizerPriceLevel` and `maximizerMaxPrice` — the values *Preferences →
Maximizer* sets and the window opens with. Writing those from here would change
what the window opens with next time, so this page never does.

`maximizerLastFilters` and `maximizerMRUList` **are** shared with the window, on
purpose. It reads the filters when it opens and writes them on every change, so
this page doing the same keeps the two in step; and `maximize()` adds every
expression to the recent list whoever called it, so the window's dropdown and
this page's list are one list without either side arranging it.

`mxrGroups` is whether the suggestions are grouped by kind at all. `relayMxrControls`,
`relayMxrResults` and `relayMxrCollapsed` are which sections and which groups
you left open — they carry the `relay` prefix the other pages' folds do because
they are the same kind of thing, written the same way: the browser posts them to
`mxr_prefs.ash` as something opens or shuts.

## Moods

A mood is the list of triggers KoLmafia runs between adventures to keep your
buffs up. Its only two doors are the Swing window and the gCLI, and neither is
open in a browser — so you can run a mood from a phone and never see what is in
it. This page shows every mood, what each one holds, what those effects come to,
and lets you add or take away a spell.

### What KoLmafia will tell you, which is very little

Four facts shape the whole page:

| | |
|---|---|
| `get_moods()` | names only — no triggers, and no `extends` parents |
| `mood_list()` | the **current** mood's triggers, and only those |
| the file | `settings/<user>_moods.txt` is refused by `DataFileCache`: a read of anything whose parent is `settings/` returns empty, on purpose |
| writing | no ASH function writes a mood at all — every change is a CLI command |

So reading every mood means walking them with `mood <name>`, which moves
`currentMood` — a real setting that decides what KoLmafia does between your
adventures. The page takes the original first, puts it back last, and **checks
that it did**. If it could not, that is the loudest thing on the page, because
the wrong mood quietly selected is acted on between every adventure from there.

### Two boxes

The page is divided the way the other four here are and the way KoL divides a
page of its own — a blue bar with the section's name on it in white, the
contents under it inside the game's thin border. See *The three boxes* above
for why that shape and not a heading of our own; the first bar is this page's
`<h1>`, so the name is said once.

The first box is **what is current**: the sentence naming the moods in play,
and, when several are, the line totalling what they come to between adventures.
The second is **Your Moods** — every mood there is, and the field that makes a
new one.

Neither remembers being folded, which is the one way these boxes differ from
every other page's. That is not a saving on the endpoint below: the alarm lives
in the first box, and a box that opened shut because you left it shut would hide
the only thing on this page that must not be missed. If they ever learn to
remember, the alarm leaves the box first.

### Three things that are not obvious

**A trigger line is cut, not split.** `mood_list()` formats one as
`type | name | action`, and the action is arbitrary command text that may itself
contain that separator. So the line is cut at the first two and everything after
the second is the action.

**A cast action can name no skill.** KoLmafia writes `cast 1 null` when the
effect comes from somewhere that is not a skill — familiar equipment, an item —
and the trigger is then real, in your file, and unable to ever fire. The page
marks those rather than hiding them, and **offers to remove them**: refusing to
remove what it refuses to create would leave the only tool that can see such a
trigger unable to do anything about it.

**A switch is checked, not trusted.** `mood_list()` always answers with whatever
mood is current, so a switch that did not happen hands back the *previous*
mood's triggers to be drawn under this one's name. A mood whose name is empty is
enough to cause it — `mood ` with nothing after it is the command's own `list`
subcommand — and so is any name it reads as one of its own words. Such a mood is
shown, and shown as unreadable, because it is in KoLmafia's list and this page is
the only place it is visible at all. Except when it is a combination, below,
which is what a nameless mood usually turns out to be.

### Several moods at once, which the Swing window cannot do

Tick the box on a mood's row and it becomes part of what KoLmafia keeps up. Tick
three and all three run together.

This is not something the page invents on top of KoLmafia — it is a feature of
KoLmafia that nothing in KoLmafia's own interface can reach. A mood name with a
comma in it is **not a name**: `Mood`'s constructor sets the name to the empty
string and makes each comma-separated part a *parent*, and the mood's triggers
become the union of those parents', de-duplicated. `MoodOptionsPanel` picks from
a single-select combo box, so the Swing window can select a combination that
already exists but has no way to build one. The gCLI can. Now so can this.

Three consequences worth knowing:

- **A combination is never written to the moods file.** `toSettingString()`
  returns `""` for an empty name. It survives restarts anyway, because
  `currentMood` is a preference and KoLmafia rebuilds the combination from it at
  load.
- **`get_moods()` returns an empty name while one is current**, because the
  nameless composite is put into the available moods. That is what the nameless
  row used to be. The page now recognises it and shows what the combination
  actually casts — count, modifiers and MP — above the rows instead, since those
  are not the sum of the ticked rows: duplicate triggers merge.
- **The ticks are worked out from `currentMood`, not remembered.** The page
  stores nothing of its own about which moods are on, so it cannot come to
  disagree with KoLmafia about what is being cast.

Unticking everything selects `apathetic`, KoLmafia's own do-nothing mood. The
page never sends an empty name, which would be the `list` subcommand and would
change nothing while looking like it had.

One sharp edge, handled: the moods are joined with a bare comma and **no space**.
`MoodCommand` reads the text after the last space in its argument as a repeat
count when that text is numeric, so `a, b, 3` would drop the mood named `3` and
cast `a, b` three times. With no space in the string there is no last space.

### What the buttons do

**use** switches to that mood, and only that mood — the one-press version of
ticking its box alone. **add** puts a trigger on it for a spell you
picked. **create** makes a mood and *does not* switch to it — `mood <name>` is
the only way to make one and switching is its side effect, so the page puts your
mood back and says so, rather than quietly changing what KoLmafia casts because
you typed a name into a box. A mood created and left alone is in memory and not
in the file, since a plain switch does not save settings; the page says that too.

**remove** is the one that asks first, and the only one that does. KoLmafia
cannot remove one trigger — `MoodManager.removeTriggers` has no CLI caller, only
`trigger clear`, which takes the lot — so removing one means clearing the mood
and putting the rest back. The list as it stands is written to
`data/mds_moods_backup.txt` **before** anything is cleared, the triggers go back
with their action text exactly as it was rather than recomposed, and the mood is
counted afterwards to check it came out one shorter. The clear is also how the
page learns what is *inherited*: a mood can extend another, `mood_list()` mixes
the parent's triggers in with its own, and `trigger clear` removes only the local
ones — so whatever survives the clear is the parent's and is deliberately not put
back as a local copy.

Switching, adding and creating are all reversible from the same page and do not
ask. A question on each would train you to dismiss the one that matters.

### What it will not do

**Deleting a mood is KoLmafia's own window's job.**
`MoodManager.deleteCurrentMood` has no CLI or ASH caller at all, so there is
nothing for a page to call. Two ways round it exist and are both declined: one
leans on a gap in `DataFileCache`'s guard over `settings/`, the other on
`relogin`.

It also will not add an effect whose name contains a comma.
`EditMoodCommand` splits its parameter on commas before it reads the name, so
`trigger lose_effect, Frenzied, Bloody` would name *Frenzied* and take *Bloody*
as what to do about it. Of the effects whose default action is a skill cast —
the only ones this page offers — exactly one has a comma. It is refused with a
sentence rather than written wrongly.

The page keeps **no preferences of its own**, and so has no `mds_prefs.ash` to
go with the three endpoints the other pages write their folds through. There is
nothing on it whose state is worth remembering between visits: the current mood
is KoLmafia's own setting, which row you left open is answered by which mood is
current, and the two boxes stay open for the reason given above.

## Fax

KoLmafia has a whole window for the fax bots in its Swing client and nothing at
all in the relay browser. So getting a fax while you are playing means either
leaving the game to drive the desktop client, or remembering how a monster's
name is spelled at the CLI. `relay/relay_Fax.ash` is that window, drawn where
you play, and arrives in the relay menu as **Fax**.

### It reads what KoLmafia already downloaded

Nothing is fetched from the bots. KoLmafia keeps the bot list in
`data/faxbots.txt` and downloads each bot's monster list to `data/<bot>.xml`
when it configures them, so the page reads those two files — through the same
`smsBots()` and `smsBotRows()` that the monster catalogue is built from, rather
than a second reader of its own.

Today that is **easyfax** (467 monsters) and **onlyfax** (295), merging to
**622** distinct monsters, most of which both bots will send.

`faxbots.txt` is read as text rather than with `file_to_map`: its first line is
a version number rather than a row, which `file_to_map` returns `true` and zero
entries for — a file that looks empty rather than one that failed.

### The two spellings of a monster

Which string identifies a monster depends on the bot, and neither one works for
both:

| bot | writes | how its rows resolve |
|---|---|---|
| onlyfax | `[1650]ambulatory robo-minecart` | **295 of 295** from the bracketed id |
| easyfax | `Adventurer echo<!-- monsterid: 1595 -->` | **454** from the hidden id, **11** by plain name, 2 by neither |

easyfax hides the id in an HTML comment inside the name, which the bot needs and
KoLmafia cannot read. So the comment comes out of what is shown and stays in what
is sent, and the id is taken from it directly. The two rows that answer to
neither are still listed, and say so: the page offers the exact string to ask the
bot by hand rather than quietly being two monsters short of the list.

**easyfax's XML is double-escaped.** The comment arrives as `&amp;lt;!--`, so one
`entity_decode` leaves `&lt;!--` and anything looking for `<!--` finds nothing.
`smsPlain()` decodes until it settles, which is why the comment is readable at
all.

**Every `<` in the JSON is written as `\u003c`.** The data is embedded in a
`<script>` element, and a comment opener or a `</` left raw in one ends the
script early. `JSON.parse` turns them back, so the command a bot receives is
unchanged.

### `<actual_name>`, not `<name>`

A bot's list carries both, and they are the same string in all 467 of easyfax's
rows and in 293 of onlyfax's 295. In the other two, `<name>` holds **a player's
handle** and `<actual_name>` holds the monster: the game calls that fight
`somebody else's butt` and the bot files it under whose butt it was.

Which id is read does not change — the command brackets it either way — so the
catalogue was never wrong. What changes is the name a reader is shown, and this
is the page that shows names. The command keeps the handle, because
`[1049]<handle>'s butt` is what the bot answers to and nothing else will do, so
the handle rides in the wire format and never in what is drawn. That is why
`shown` and `command` are separate fields in `smsBotRows()` rather than one
string used for both, and `tests/sms_data.test.ash` pins them apart.

Neither list is stored here: both are read out of your own KoLmafia data
directory at run time, and the operator's player id in `<botdata>` is parsed by
nothing in this repository at all.

### It asks twice before spending anything

Every action on the page costs something that cannot be had back the same day: a
request uses the clan machine's one fax, sending puts your photocopy in and takes
it out of your inventory, and receiving takes whatever is in the machine. So each
one goes through `smsAsk` — the same question Beret Busking asks before spending
one of its five — with the word on the button naming the act rather than saying
OK, painted as the loss it is.

That question used to be `window.confirm()`, and the reason it is not is worth
keeping. This page runs in an iframe inside the Scripts pane, inside the
frameset, inside a home-screen web app, and whether a modal dialog is allowed
from there is the browser's to decide. A refused one returns `false` without a
word, and `false` is indistinguishable from "no" — so the button does nothing,
every time, with nothing said anywhere, which is exactly what a dead button looks
like. Everything else on the path was measured working before that changed.

The header says whether today's fax is already spent and whether you are carrying
a photocopy, which is what decides whether any of the list below is worth
clicking at all.

### It looks like the rest of them

Two `sms-box` sections — KoL's blue bar with the section's name on it — **Fax
Machine** over the status line and its two buttons, and **Monsters** over the
search, the category and the list. No `<h1>` of its own: the first bar is the
page's name, and a heading above a bar is the page named twice.

The category is picked from an `sms_combo.js` box rather than a native dropdown,
with `data-sms-ask` set to "every category", since the shared placeholder is
"type to find an item" and these are not items. The search field borrows the
combo's box so the pair reads as one control.

**`window.smsCombo()` is called after the select is in the document**, which is
not a tidiness point: `combo()` does `select.parentNode.insertBefore()`, so on a
detached select it throws, and since the call sits at the top level of the page's
IIFE the throw took `drawStatus()` and `draw()` with it — the page came up as two
empty boxes with nothing in the console. `tests/fax.test.js` pins the ordering
for that reason.

## Sweet Synthesis

Casting Sweet Synthesis drops you on a choice page with two dropdowns of candy
and nothing anywhere saying what any pair of them makes. KoLmafia knows — its
Swing client has a panel under **Tools** — but you cannot open that from the
relay browser, and you cannot look at the choice page to decide whether to cast
at all, because reaching it *is* casting. `relay/relay_Sweet_Synthesis.ash` is
that panel drawn where you play, and arrives in the relay menu as
**Sweet Synthesis**.

It never casts by itself. Nothing on the page spends a spleen until you have
read a box naming both candies and said yes.

### The fifteen effects

Which one you get is fixed by the two candies: the **tier** by whether each is
simple or complex, and which of that tier's five by the sum of their item
numbers modulo 5.

| | simple + simple | simple + complex | complex + complex |
|---|---|---|---|
| **0** | Hot Res +9 | Mus +300% | Meat +300% |
| **1** | Cold Res +9 | Mys +300% | Item +150% |
| **2** | Stench Res +9 | Mox +300% | Mus Exp +50% |
| **3** | Spooky Res +9 | Max HP +300% | Mys Exp +50% |
| **4** | Sleaze Res +9 | Max MP +300% | Mox Exp +50% |

Each lasts 30 turns and costs 1 spleen. The page shows every effect with how
many pairs you actually hold for it, so an effect you cannot reach says so
rather than leaving you to find out.

**That table is written out by hand**, because `CandyDatabase.getEffectModulus`
is not bound to ASH. A wrong row would offer a pair that makes something other
than what the button said — the one bug on this page that costs a spleen and two
candies to discover. So `tests/syn_rows.test.ash` checks every row three ways
against KoLmafia itself: the tier against `candy_tier()`, the modulus against a
**real pair put through `sweet_synthesis_result()`**, and the words beside each
effect against that effect's own modifiers.

### Why the candies, not just the arithmetic

Most candy is a potion. Of the 261 candies KoLmafia has spaded, most carry an
effect of their own, so "which two should I spend" is a question about the
candies rather than about residues — and that is what the two tables are for.
Every row carries what spending that candy would cost you: its own enchantments,
the effect it would otherwise grant, what it is worth, and how many you hold.

Pick an effect and **Candy A** fills with everything that can reach it. Pick a
candy there and **Candy B** narrows to just its partners. Neither costs a round
trip — the page carries its own facts in a JSON block and reads them once.

The price is Irrat's estimate where his file has a row, otherwise KoLmafia's own
recorded mall price, and the row says which: they answer different questions,
and one is not a quote for the other. **Nothing here searches the mall, and
nothing here buys.**

### Filters

Three groups, and two of them do different jobs:

- **kinds** and **what its own effect gives** *narrow* — they change which rows
  are drawn and nothing else, so the pair counts beside the effects do not move.
- **also allow as ingredients** *widens* — chocolates and blacklisted candy are
  left out of the pairing entirely until you say otherwise, so ticking one
  changes which pairs exist, and the counts do move.

Ticking a property also sorts by it, which is almost always what you wanted it
for. Unticking does not take the sort back.


## Summon Clip Art

Casting the Tome of Clip Art puts ten little pictures in front of you and says
*"Touch three pictures"*. That is the whole of the help you get: nothing on that
screen says what any three of them make. The sixty answers exist and KoLmafia
holds them — `concoctions.txt` has every triple — but the one place the question
gets asked is the one place they are not. KoLmafia's own answer is a line in the
Item Manager's creatable list, which is a name: not what the thing does, not
whether you already have one, and not how many summons are left.

`relay/relay_Summon_Clip_Art.ash` is all sixty on one page, and arrives in the
relay menu as **Summon Clip Art**.

It never summons by itself. Nothing on the page spends a Tome summon until you
have read a box naming the item and said yes.

### The ten pictures

Numbered as KoLmafia numbers them, which is also the order the game shows them:

| 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
|---|---|---|---|---|---|---|---|---|----|
| donut | bomb | kitten | wine | cheese | bulb | snowflake | skull | clock | hammer |

Three of them, repeats allowed, and **order does not matter** — donut, bomb, bomb
makes exactly what bomb, donut, bomb makes. Of the 220 ways to pick three, sixty
make something.

### What a row tells you

Its three pictures, as KoL's own images; what the item **does**, which is the
column the page exists for — a halo's enchantment, a food's adventures and
fullness, and the prose for the ones no modifier covers ("Destroys opponent",
"Banish monster for 20 adv"); how many you already have within reach; and what
one is worth, from Irrat's file where it has a row and otherwise from what
KoLmafia last recorded somebody asking, which the row says, because the two are
not the same claim.

The icon opens KoL's own description. Nothing searches the mall and nothing buys.

### Three a day, and whose three

In a run, those three are **one allowance shared across all six Tomes** —
Snowcones, Stickers, Sugar Sheets, Clip Art, Rad Libs and Smithsness — so a
Snowcone summoned this morning is a clip art summon gone. Out of a run each Tome
has three of its own. The page does not work that rule out: it asks KoLmafia,
whose `dailylimit` already knows which of the two you are in, and says which in
words under the count.

### Filters

Three groups: **Made from**, which is the one worth having, since "what can I
make out of the clock" is the question the pictures invite; **Type**; and whether
you already have one. Within a group the ticks are *or*, across groups *and*. The
Find box matches the name, the pictures and the type, every word of the query
having to land somewhere.

### The triples are written down, and that is safe

KoLmafia will not hand them over — `craft_type()` answers only the method's name,
the concoction's param is not bound to ASH, and `file_to_array("concoctions.txt")`
answers with nothing at all. So `relay/clp_data.ash` carries all sixty, taken
from KoLmafia's own file and cross-checked against the wiki's table, which agrees
on every row.

**They are never sent anywhere.** A summon is `create(1, it)`, and KoLmafia looks
the triple up in its own data and posts `clip1`/`clip2`/`clip3` itself. So the
worst a wrong row here can do is draw the wrong little picture beside the right
item — the opposite of the Sweet Synthesis table above, where a wrong row costs a
spleen and two candies to discover.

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

That pins the things this script reads but did not write. A fax bot's list,
in both shapes the bots write it: an id in square brackets at the front of the
command, or an id hidden in an HTML comment inside the name of a file that is
escaped twice over. And the DNA Bank's page, which carries **two** lists of
monsters — the bank's, and the contents of your own egg. The test reads the
bank's and checks that the other is ignored, because that is the one mistake
here that would put your own state on the page.

It pins the zone tree and the place rule too — that a Twitch location lands in
the Tower and **not** in Seaside Town above it, that a Manor floor lands in both
itself and a Spookyraven Manor which has no locations of its own, that a root
kept as a monster's own zone survives, and that a zone code the tree has never
heard of becomes its own group rather than disappearing. That last one is a
stale cache meeting a new zone, which is the case nobody notices until it
happens.

It also pins the drop pack the Meat columns read — the exact strings
`tests/sms.test.js` parses back, so the two halves of that format cannot drift
apart — and checks over the real catalogue that a price saying it came from
the mall came from the mall and one saying autosell came from autosell, which
is how the fallback order would go wrong if it ever did.

Beret Busking has one:

```
call scripts/bsk_outfit.test.ash
```

It pins the power arithmetic against hand-worked cases — including the two that
differ only in which of the two power functions you call, which is the bug that
would spend a real busk — the splitting and shortening of a modifier string, the
three folds and the percent rule the boxes are drawn with, the order places are
searched in, and that the ask price is never the autosell counter. Signed in, it
also checks that every outfit it assembles lands on a power the table reached and
that every piece it offers can be looked back up; logged out those three skip,
since there is no inventory to read.

It writes nothing and casts nothing, so it is safe inside the KoLmafia playing
the day.

Meowster Thief has two of its own:

```
call scripts/mt_data.test.ash
```

```
node tests/mt.test.js
```

The ASH half pins the heist rules against KoLmafia's live data — that a
filthworm scent gland is still flagged a quest item (the wiki's one named
exception, which is *why* that rule is a tick), that an ultra-rare is not a boss
and so is not quietly covered by the boss exclusion, that the doubts come out
space-separated with no space at either end, and that a monster with nothing
takeable gets no entry, so a row can never point at a monster the page did not
write out. It writes nothing, so it is safe inside the KoLmafia playing the day
— which is why the 10/20/40 doubling is tested through `mtHeistsFromCharge`
rather than by setting `_catBurglarCharge`.

The node half pins the take- tick rule (the AND, including both ways a row with
two doubts can be half-ticked), the two flags that opt out of +item, and the
ranking's claim that rare-and-expensive outranks both expensive-and-common and
rare-and-worthless. It also reads the five ticks **out of the page** and checks
each one's `data-field` against the token `mtDoubts` writes, because `mt.js`
joins `hr-` to that field: the ultra-rare tick was written `data-field="ur"`
against rows carrying `hr-ultrarare`, which hid all fourteen of them with no
error anywhere, and this test is what found it.

`tests/sms.test.js` runs under `node` with no browser, and pins the filter
rule — any within a group, all across groups — along with the agreement
between the page and its script about what a filter token is called. The two
files have to spell a prefix the same way, and a tick whose prefix the script
does not know filters nothing while looking perfectly fine.

A prefix being right is not the same as a token being right, which cost
something here: the flags group derived each tick's token from the prose beside
it and offered `fl-can-be-instakilled` against rows carrying `fl-instakill`. All
four prefixes were `fl`, the check above passed, and every tick in that group
showed an empty table — which looks exactly like a filter that worked. The flag
counts are now keyed by the token itself, with the prose alongside, and the test
pins all three places that token appears against each other.

It pins the Value arithmetic in the same way: the +item formula and its 100%
cap, a fixed-rate drop refusing to scale, every flag that cannot be counted
and the marker each one raises, and the two number formats — because a 0.1%
drop over one kill printed as "0" next to 44,444 Meat is the panel
contradicting itself. The pack each row carries its drops in now has an
optional field in the *middle* — a second price, written only where the two
sources disagree — so the ASH that writes that pack and the script that reads
it are pinned against each other over both forms of it, empty field and all,
and `killValue` is pinned at each source against the same skipped set. And
because a column was inserted in the middle of the table, it checks that the
headings the page writes and the column map the script sorts by are the *same
list*: out of step, sorting silently sorts a
different column and nothing anywhere says so.

Moods has two of its own:

```
call scripts/mds_relay.test.ash
```

```
node tests/mds.test.js
```

The ASH half pins how a trigger line comes apart — including an action holding
the `|` separator, which is why the line is cut rather than split — which skill a
cast action names and that `cast 1 null` names none, what kind each trigger is,
and the names the `mood` command will refuse because it reads them as its own
words. `exec` and `repeat` are **prefix** matches there, so `executioner` is
refused too; a check that only tried the bare words would pass while the page
offered to make a mood you cannot select. It also pins that a mood keeps up only
what its `lose_effect` triggers name — a `gain_effect` trigger exists to take an
effect *away*, so counting it among what the mood gives you would be exactly
backwards, and it reads as a plausible summary either way.

It calls `cli_execute` nowhere, so it is safe inside the KoLmafia playing the
day — which matters more here than for the other suites, since the page it covers
edits moods. The two functions it does **not** cover are the two that move
`currentMood`, because there is no way to exercise those that does not write the
setting.

Sweet Synthesis has both halves too:

```
call scripts/syn_rows.test.ash
```

```
node tests/syn.test.js
```

The ASH half is the one that matters, because the fifteen-row effect table is
written out by hand (see above). It checks every row's tier against
`candy_tier()`, every row's modulus by **putting a real pair through
`sweet_synthesis_result()`**, and the words beside each effect against that
effect's own modifiers — so a mislabelled button, a row at the wrong residue and
a row at the wrong tier each fail rather than costing you a spleen to find. It
also checks, over KoLmafia's whole candy table rather than over what you happen
to hold, that every candy lands in a category the filter panel actually offers:
a candy in none would be a row you could not reach with every box ticked.

Summon Clip Art has both halves as well:

```
call scripts/clp_rows.test.ash
```

```
node tests/clp.test.js
```

The ASH half is about the **set** rather than about the pictures, because the
pictures cannot be checked from inside KoLmafia at all. It scans the whole item
table — twelve thousand of them — for KoLmafia's own clip art craft type and
compares both ways, so an item KoL adds upstream fails here rather than quietly
being a row nobody has. It also asserts that the scan walked a large table before
concluding anything from what it found, since a scan that silently walked nothing
would agree with any table at all.

The JS half pins the sort token against the shape `sms_prefs.ash` will actually
store, read out of the ASH rather than copied. That one is not hypothetical: the
first draft wrote `name asc` with a space against a checker that wants
`name:asc`, which would have made the page forget its sort every time with
nothing anywhere to explain it.

It reads KoLmafia's own tables and writes nothing, so it is safe inside the
KoLmafia playing the day.

The JS half pins the arithmetic the page does in the browser — the tier from two
kinds, the residue, and that **the same candy twice needs two pieces** — plus
the contract between the page and its script: that every sort token the script
can write is one `smsCleanSort` will store (it reads the pattern out of the ASH,
so the two cannot drift), that only `syn_do.ash` casts, and that the cast
re-asks everything the page assumed before spending anything.

The node half pins what three files have to agree on. The four verbs the script
sends are the four the endpoint knows, and there is no fifth — a verb only one
side knows reaches you as a sentence about a word you never typed. The file the
question *promises* your list was saved to is the file the endpoint writes, and
the write happens **before** the clear and not after, because a backup taken
afterwards is a backup of the damage. And a class the page writes is either drawn
by the stylesheet or looked for by the script: a class that is neither is dead
markup, which is what that check found three of on its first run.

Fax has one:

```
node tests/fax.test.js
```

It pins the ordering that once broke the page — `window.smsCombo()` called only
after the select is in the document, because `combo()` reaches for
`select.parentNode` and the throw takes the rest of the file's top level with it
— and the three things that would drift back now the page wears the shared
widgets: that both kinds of act reach `act()` only through `smsAsk`, that the
word on the button is never "OK", and that the page draws `shown` while sending
`command`, which is what keeps another player's handle off a public page.

## Licence

0BSD — see `LICENSE`. Two things in here are not ours:

- Monster names, item names and zone names are Asymmetric Publications'. The
  fixtures under `testdata/` are written by hand in the shape of the real pages
  and of KoLmafia's own data files, rather than captured or copied, so no
  account's state is in here and no game data of any size either.
- The page shows KoL's own monster and item pictures by fetching them through
  your session as it draws. None of that is redistributed here; this
  repository holds no game art.
