# Huhu Chinese (formerly Huhulingo, XueCi Mandarin) — project notes for Claude

**Huhu Chinese** (Josh, 10 Dec 2026 with v2.0.5: renamed from Huhulingo, before that XueCi Mandarin, briefly Tutulingo; the `.huhulingo` backup extension and Drive file names stay so older backups open; mascot Huhu the tiger cub with 王 on its
forehead; 学词 stays the Chinese name, as the opening's seal and in About). The repo stays `armstrang/XueCi`, the package `com.armstrang.xueci`, the GitHub Pages URLs,
the backup prefix `XUECI1:` and Dart names like `XueCiApp`: only what users see changed. HSK 1–9 vocabulary app for Android (HSK 7–9 hidden until the gate opens, see *Realms*): word list, flashcards, quiz,
per-word mastery, a goal-driven daily plan. By **Armstrang** (GitHub `armstrang`, goes by Josh). Formerly "Merdeka
Mandarin". Josh writes in Indonesian: **reply in Indonesian**. Goal: a proper **Google Play** release; plan and open
decisions in `docs/play-store.md`.

The app is **Flutter** (Dart, `mobile/`). It is in testing as **1.0-alpha** (pre-releases `v1.0-alpha-N`). The earlier
WebView version was removed from this repo (archived in `armstrang/Merdeka-Mandarin`; don't bring it back).

## Layout

| Path | What |
|---|---|
| `content/vocab.json` | the words (one per line), canonical: edit here |
| `content/speak/` | `daily_talk.json` (the daily conversations; HSK 3–6 second dialogues come from `talk2.py`, see *Syllabus Map*) and the HSKK bank, edited by hand: `1-dasar.txt`, `2-menengah.txt`, `3-lanjutan.txt` (sections `#R` repeat, `#S` retell, `#T` read aloud, `#Q` question \| keywords, `#R-latihan` extra repeats from word sentences) and `questions.tsv` (question → id/en/th/vi). Each level uses its own band's words (Dasar HSK 3, Menengah 4, Lanjutan 5–6) and nothing past `TOP`; every hanzi must be in the font subset (`hskk_test`) |
| `content/i18n/` | interface text: `base.js` (`I18N`, helper `r`), `id.js`, `en.js`, `th.js`, `vi.js` — **each key defined once per language**; strings, or arrow functions for text with numbers. Text past the gate sits between `/*<seal>*/ … /*</seal>*/` at the end of each file |
| `content/grammar/` | the grammar book, edited by hand: `1.txt`…`6.txt` (HSK 3.0 syllabus) and `7.txt` (the advanced band, **sealed**). Block `= cat \| 中文名 \| formula`, `k:` words that show the point (they find example sentences and are the practice gap; empty = read only), optional `m:` regex, `id:/en:/th:/vi:` one short human line each, optional `ex:` own examples `汉字 \| pinyin \| id \| en \| th \| vi`; since v1.7 also `i:` frozen id, `n:` pinyin \| id \| en \| th \| vi (the name), `fs:` formula parts split by `+`/`，` with optional `part{id|en|th|vi}`, `w:` warning in 4 languages, `e:` ≥3 examples with `[slot word]` tags (words glossed from `content/grammar/terms.txt`, then the word list; `word{id|en|th|vi}` overrides). Categories W V P N A R C U S F K E. `mobile/tool/make_grammar.py` (run by make_assets) → `assets/data/grammar.json` (ids `l-nnn`, `ex` ≤3 and `pool` ≤40 word ids from levels ≤ l+1); level 7 goes into `s0.bin` (`x.gram`). Every hanzi must be in the font subset. v1.8: `t:` learning stage 1–10 (the list's order, names `gramStage`), `v: h2 n, yct n, bct A/B` the point's level in the other books; `x.txt` = points of the other books only (`i: x-nnn`, `l:` base level, never in the HSK 3.0 book or the tests); a sentence shows a point only where its word stands alone (`inside()`: 及 in 涉及 does not count) |
| `content/tools/` | `sentence_pinyin.py` (field `zp`), `word_freq.py` (fields `f`, `g`) |
| `mobile/lib/engine/` | `learn.dart` = `LM` (FSRS, plan, questions, realms, tests, optimizer…), `fsrs.dart`, `model.dart` (Mem, LogE, Item…), `js.dart` (exact helpers: `jsRound`, `jsSort`, LCG random, `jsJson`) |
| `mobile/lib/data/` | `store.dart` (progress store, one file per key in `files/store`, schema + migrations), `words.dart`, `pinyin.dart`, `seal.dart` |
| `mobile/lib/i18n/` | `l10.dart` + generated `keys.g.dart`; text functions are expression trees (`tool/make_i18n.js`, acorn) evaluated by `Tpl`; only `<b>` markup (`Rich`) |
| `mobile/lib/app/` | `app.dart` (`App`: boot, language, theme, fx, realm helpers, reminder/rest sync, backup timing, widget, `memo`), `runner.dart` (Cards/Quiz/session/mock runs), `backup.dart` (XUECI1/XUECI0 codes), `native.dart` (method channel), `mastery.dart` |
| `mobile/lib/ui/` | `shell.dart` (MaterialApp, background, tab bar, toasts, back), `home.dart`, `focus.dart` (capsule header, list, menus), `run_view.dart` (cards, questions, summary, mock), `stats.dart`, `soul.dart`, `realm.dart`, `tests.dart` (placement, tribulation, gate ceremony), `splash.dart` (the opening, `Rise`, `MarkSlot`, `CountUp`), `settings.dart`, `goal.dart`, `backup_sheet.dart`, `info.dart`, `share.dart`, `fx.dart`, look: `glass.dart`/`theme.dart`/`lens.dart`/`widgets.dart`/`icons.dart`/`sheet.dart`/`word_ui.dart`, `screens.dart` (screen hosts, `wireSheets()`) |
| `mobile/tool/` | `make_assets.py` (needs `npm install --prefix mobile/tool acorn@8.15.0`): `assets/data` (core + per-language words, sealed `s0.bin`/`s-<lang>.bin`) and `assets/i18n`, plus `assets/data/speak.json` from `make_speak.py` (pinyin read from the word list: a fewest-words split, names, 一/不, erhua, apostrophes; keywords per band; it lists problems); refuses public text with a secret word. `make_fonts.py` (font subsets; re-run after new characters; sources in `fonts-src/`, not committed). `cloud_sdk.sh` (Flutter SDK for Claude's cloud sessions) |
| `mobile/android/` | Kotlin: `MainActivity.kt` (method channel `xueci/native`), `Reminder.kt` (+ `ReminderReceiver`), `XueciWidget.kt`; `assets/legacy.html` (progress move) |
| `mobile/test/` | `engine_trace_test` (replays `fixtures/engine/*.json` call by call; a deliberate engine change = update the fixture with care), `i18n_test`, `store_test`, `backup_test`, `secret_test`, `contrast_test`, `screens_test` (screenshots → `test/goldens/`, not committed: look at them), `perf_probe_test` (`PERF=1`) |
| `art/` | the icon (Josh, Dec 2026, concept H3: Huhu the tiger cub, 王 on its forehead, in a cream moon with a thin gold ring on seal red `#C63A2F`→`#A62822`; no night variant): `art/icon.html` (drawn by hand in 108 units, composition at 0.8 with the moon centred so it stays in the 66 dp circle), `python3 art/make_icons.py` (Playwright) writes the adaptive, legacy and themed icons (head and ears, eyes and 王 cut out) into `mobile/android`, the Play icon, the badge and `art/icon-preview.png` (look at it); the notification icon `drawable/ic_stat_xueci.xml` is Huhu's head with the eyes and 王 cut out |
| `store/listing.md`, `docs/privacy/` | Play listing text; privacy policy (GitHub Pages) |
| `store/device/` (not committed) | device screenshots: Galaxy S26 1080×2160, Galaxy Tab 1600×2560, OPPO Pad Mini 1680×2520 (+ landscape), ID/EN: `STORE=1 flutter test --no-pub --update-goldens test/store_device_test.dart`, then `python3 art/make_device_bars.py` (status bar) |

In Claude's cloud sessions: `. /opt/flutter-env.sh`, then in `mobile/`: `FLUTTER_ROOT=/opt/flutter dart pub get --offline`,
`flutter analyze --no-pub`, `flutter test --no-pub [--update-goldens]`. No Android SDK here: Kotlin is compiled by CI only.
After a change: `python3 mobile/tool/make_assets.py` (if `content/` changed) → analyze → tests → look at the screenshots.

## Rules

- **Progress keys never change** (users' data): `mm_stats`, `mm_lang`, `hsk16_ui`, `hsk16_theme`, `hsk16_known`, `xc_mem`,
  `xc_log`, `xc_logA`, `xc_goal`, `xc_w`, `xc_fit`, `xc_onb`, `xc_lvl` (+ `th`, `pt`, `gate`, `gs`, `stab`, `hist`),
  `xc_rem`, `xc_tests`, `xc_rest`, `xc_game`, `xc_amb`, `xc_note`, `xc_schema`, `xc_days`, `xc_bk`, `xc_res`, `xc_fx`,
  `xc_fxd`, `xc_mock`, `xc_legacy`, `xc_dn`, `xc_spk` (v1.4: HSKK — `n` where each list's walk stands, `c` counts, `m` mocks), `xc_gram` (v1.6: grammar point id → [d, s, t, n, right], FSRS with the learner's parameters; in backup codes as `gram`); `xc_rw` (Dec 2026 rewards: `g` earned, `u` unit seals, `t` title worn, `p` waiting for the sheet, `c` charms, `f` failed breakthroughs; backup `rw`), `xc_ear` (Sharp Ear: `p` pair → days right, `w` own confusions; backup `ear`), `note['tp']` (Tone Pairs tally; backup `tp`), `xc_wrap` (weekly look-back rows by Monday's day, `seen`; backup `wrap`); Android SharedPreferences `reminder`, `widget`. Schema `xc_schema` = 3; a data format
  change = a new migration + schema + a test in `store_test`; migrations never delete keys.
- **Saving progress without re-encoding** (v2.0.7): `xc_log`/`xc_logA`, `xc_mem` and `mm_stats` are written with
  `encodeLog`/`encodeMem`/`encodeNumRows` (`engine/model.dart`), which reuse each entry's JSON and must give exactly
  `jsJson` of the whole value (`model_enc_test`). A new field on `Mem` must also go into `_MemEnc` (its copy and
  `same`), or a change to only that field would not be saved. `Store.predecode` parses the big keys on an isolate at
  boot; `get` hands each out once.
- **Moving progress from the earlier version** (first start): `App.boot` asks `Native.legacy()` when the store has no
  `xc_schema`; `MainActivity` opens a hidden WebView on the old origin `https://appassets.androidplatform.net`
  (`assets/legacy.html`) and returns its IndexedDB `xueci/kv` (or localStorage). On failure (8 s) it answers `!`,
  `xc_legacy` = 1 and the next start tries again (adopting the old data while fewer than 30 words were practised).
  **Never delete that WebView data or change the origin.**
- **The secret** (Josh: HSK 7–9 must be a real surprise): before the gate nothing may hint at more — no realm after 飞升,
  no help/glossary rows about it, no 译 strike, nothing in CHANGELOG, README, listing or privacy policy. Secret words:
  真仙 玄仙 大罗 仙门 'HSK 7' 'HSK 8' 'HSK 9' '7–9' '7-9' xiānmén zhēnxiān xuánxiān dàluó. Text that names them goes in a
  seal block; `make_assets.py` seals it (deflate + xoshiro128** keystream seeded by SHA-256 of `'天外有天|'` + all HSK 6
  hanzi + `'|'` + file name; each file starts with a short readable header and a zero byte). `secret_test` enforces it.
- **App text sounds human** (Josh, Oct 2026: "masih sangat AI"): short sentences, "kamu", concrete words; no stacked
  colons, no "model memori/klaim/ulangan berjarak" jargon; say what to do, not how the algorithm works. Indonesian first.
- **Our own look, never another app's** (Josh, Dec 2026, so "Huhu Chinese" stays clearly distinct): never name
  another language-learning app in code, comments, notes, commit messages, the listing, keywords or ads (no
  "X-style", no "an X alternative"); never add their signatures: an owl, XP, hearts/lives, leagues, or bright green
  as the brand colour (the icon, store graphics, the main accent). The jade themes `giok`/`giokm` are fine: one theme
  among seven, not the brand.
- Package **`com.armstrang.xueci`** never changes. `versionCode`: release 2000 + run, test builds 1000 + run (the earlier
  version used 100 + run). Signing: no key ever goes in the repo. The APK on GitHub (release and alpha) is signed with
  the sideload key from the secrets `XC_SIGN_*`, made once by the manual workflow `make-sideload-key.yml` (Dec 2026; it
  replaced the public `keystore/xueci.jks`, which stays in the git history and must never be used again). Without
  those secrets build-apk.yml stops and flutter.yml builds no alpha APK; local builds use the debug key. Never replace
  the sideload key unless Josh says so: GitHub APK users would have to reinstall. The first release after the key change
  carries the "Unreleased" note in `CHANGELOG.md` (GitHub APK users reinstall once, after a backup; Play users are not
  affected). The Play bundle uses the upload key from the secrets `XC_UPLOAD_*` when `XC_PLAY=1`; Josh creates that key himself.
- Privacy policy (`docs/privacy/index.html`, ID + EN): update it whenever data behaviour or permissions change. Terms of
  service: `docs/terms/index.html` (ID + EN; Josh declared **trader** status on Play, Nov 2026, so each app links its
  terms; Play shows his contact details, the app and the sites still only GitHub Issues). Contact
  is GitHub Issues only — never publish an email. About never says who wrote the meanings/examples (README does).
  "by Armstrang" only in About. About → Licences shows `mobile/assets/legal/licenses.txt` (hsk30 MIT + the fonts' OFL):
  keep it when fonts or data sources change.
- **Commit author** (Josh, Dec 2026): commits on `main` are authored *and* committed as
  `Sultan Jorgi <32195239+armstrang@users.noreply.github.com>` (`git -c user.name=… -c user.email=… commit`, or
  `GIT_AUTHOR_*`/`GIT_COMMITTER_*`); the AI that helped goes in a `Co-Authored-By:` line. On 8 Dec 2026 the whole history
  of `main` was rewritten this way (`git filter-repo`, files unchanged); the old commits are on branch
  `backup/before-author-rewrite` and the release tags still point at them. Any other clone must re-sync:
  `git fetch origin && git reset --hard origin/main` (after saving its own work).
- CHANGELOG is in English; the `## vX.Y` section is the release text. v2.0 (Dec 2026, Josh: "perubahan total") is the first Huhulingo release; the next is 2.0.5 (Josh, Dec 2026: not 2.1), the first named Huhu Chinese.

## Look and motion (Josh notices)

- **v14 (Dec 2026, Josh: prototype rounds 1–9, "ink & paper on a painted sky")** — the layer under everything:
  - `sky.dart` `PaintedSky`/`SkyPainter`: a painted sky (sky, stars, sun/moon + halo, cranes, three mountain layers
    with mist, city rows whose windows light up in the BCT world, fade to the page), drawn in 412×640 units scaled by
    width, layers cached as Pictures per theme. One global `sky` (`SkyCtl`): `m` (tall on Home, low elsewhere,
    `modeOf(screen)`), `pull` (Home pulled down shows 学而时习之), `world` (HSK ↔ BCT), `rise` (opening), `dip` (theme
    pick), `ex` (Home's realm block height), `gate`, `gating`.
  - Themes `auto` (system dark → malam, else by the hour: 05–15 pagi, 15–18 sore, else malam), `light` (pagi), `sore`,
    `dark` (malam), `giok`, `giokm`, `black`; `sky_pal.dart` `SkyPal` + `CityPal` per theme, `Pal.sky`, `Pal.skyInk()`
    for text written straight on the painting (`OnSky`, `SkyZone`, `SkyNote` = a mist pill for small lines). Glass on
    the sky is `GK.mist`; panels are paper (`Pal.paper` restores page ink inside them). `contrast_test` covers all six.
  - `motion.dart`: SwiftUI-style springs `Spr(response, damping)` (tokens pin pout snap glide bounce lens sheet zoom
    close soft world flip calm), `springTo`, `SpringValue` (a global spring with its own ticker), `rubber`, `ss`,
    `TapOrigin`; light motion (`calmOf`: remove animations or effects low) = short calm springs or fades. Springs
    started outside a frame need several short pumps in tests (`settle()` in `v14_test`).
  - `stage.dart` `ScreenStage` (in the shell): swipe between tab roots (rubber ends; `NoPager` marks areas that keep
    their own drags), slide on a tab tap (a jump of more than one starts half-way, only the two pages move), pages
    zoom out of the tapped control (`TapOrigin`) and back, edge swipe ≤30 dp goes back; one `GlobalKey` per screen.
  - `orb.dart` `WordOrb`: the trackball word orb (Home and Soul Sea; momentum, slow turn that comes back, sleeps when
    idle). `flight.dart`: the Home orb flies into the Soul Sea orb (`Flight.orbToSoul`, an `OverlayEntry`).
    `home14.dart` = Home (phones ≥ 560 tall and tablets): greeting + date + `WorldSwitch`, mist capsule (days · 护 ·
    backup cloud · Settings), realm in brush + `StageSeal`, orb at the halo (tap: it flies into the Soul Sea), mist band, paper Today
    card, pastel tiles. Tablets: the same column at most 600 wide, word mastery (`MasteryFull`) under it upright
    (`extra`, fixed 236 tall: the column measures itself) or beside it in landscape (`side`). The Soul Sea orb shows a
    word tip that sticks to its point and turns with it (`WordOrb.tipI`).
  - `world_shift.dart`: HSK ↔ BCT passes behind a mist wall with 商/修. BCT world:
    - `bct_tower.dart`: the rank tower on the BCT home (five floors 实习→董事, lit by `BctRankInfo.prog`), brush rank
      name + a mist pill, mist band; the band and the name open the 商路 sheet (`openRankPath`: every rank and what it
      asks); `BctGain` (marked when a practice starts) makes a "+n" chip rise and the floor glow when solid words grew;
      tapping the tower runs `TowerMorph` (its floors fly on 28 dp bows into the city's buildings, the city appears at
      .84–.98 and lights up only after, `CityHooks`).
    - `word_city.dart` (商海, BCT stats): one building per topic, one window per word, always the same window
      (new/met/growing/solid, a breathing lamp = due); slides with a spring that stops at a building, far shore at
      .4×, water with reflections, a junk with a lantern, lights up from the left; tap = nearest window ≤20 dp, hold
      300 ms and slide = walk the windows; the panel: the building's seal, counts, what 60 % needs, its words as 44 dp
      buttons, "practise this building" (`app.bctPendingTopic` → cards on that topic). Own ticker, ≤30 fps, asleep 12 s
      after the last touch.
    - `niaga.dart`: the trade abacus (本 capital 时 time 利 profit 信 trust 通 reach, beads counted rod by rod, a tap
      explains, pushed beads slide back) and the ledger (14 days: solid words in / fading out). All from `xc_bct` and
      the rank: nothing new is stored.
    - Bicara BCT (`talk.dart`): the client's patience bar, bubbles that pop in, a recording bubble, hint chips (A: hanzi
      + pinyin + meaning, B: hanzi), good-step chips that light in turn (`TalkDialog.practiceSteps` for practice tasks,
      the client's flags for the full talks), a 好 seal on a good result. Ujian BCT: `_BctHero` in `exam.dart`.
  - `sheet.dart`: spring sheets (drag down, rubber up, `SheetOpen`, `SheetStagger`). `focus.dart`: `FoldTitle` (the
    large title folds away as its page scrolls) + `FloatTitle`. `splash.dart`: the opening (Josh, Dec 2026: "Huhu Chinese" big,
    MANDARIN small under it, a red square seal with 学 over 词 that drops and lands with red drops; the seal's ink flies
    into the orb, the page opens from it; short after the first start of the day = the seal alone, `note['spd']`).
  - Fonts (`tool/make_v14_fonts.py`): the interface is **Hanken Grotesk** 300–800 (`F.ui = 'Hanken'`, replaced Plus
    Jakarta Sans; no ǖǘǚǜ → Noto Sans SC, the prime ′ → Newsreader), `F.brush` (Ma Shan Zheng subset, realm/rank names
    and seals only: the script lists its characters) and `F.news` (Newsreader 500, greetings).
  - Settings › Help › "Play the opening" / "See the short version" (`splashReplay`).
  - Widgets: the realm widget (4×2, and a 2×2 ring version picked by size) shows the app's painting: `widget_sky.dart`
    paints the plain HSK sky (`SkyPainter(plain: true)`, no city, nothing of the gate) for pagi/sore/malam into
    `files/widget_sky_*.png` once per `skyArtVersion` (`note['wsky']`); `XueciWidget.kt` picks one (dark mode →
    malam, else pagi before 15:00, sore after), scales it to 640 px, draws the realm with the app's brush as a bitmap,
    Start = `!session` through the word widget's extra. Refreshes hourly. `gate_rite.dart`: the sealed ceremony (texts in seal blocks,
    door characters from `app.sealedX`). `v14_test.dart` = springs, gestures, flights, every theme into `test/v14/`
    (not committed).
  - **v14 · 100 %** (Dec 2026, Josh: "terapkan semua … sampai 100%", the prototype "XueCi Kabut Hidup" on every
    screen): the accent follows the painting (`Th.acc` = `SkyPal.primary`: pagi terracotta, sore blue, malam/black
    peach, giok green, giok malam mint; the realm widget's Start is `wr_go`), the greeting follows the chosen
    painting (`App.dayPart`, auto = the clock). Shared pieces in `kit.dart`: `ScreenTitle` (Newsreader on the sky,
    `brush` for 商海), `SecTitle`, `GoBtn` (accent pill + light round mark, ink ripple from `Press(ripple:)`),
    `Tonal`, `SoftPill`, `HanTile`/`TileGrid` (four pastel tiles with live lines, `App.tileLive`), `SegPill` (sliding
    accent thumb), `KindCard`, `SealTile`, `WordChip` (tap/hold → `peek.dart` card grown from the chip), `RoundBtn`,
    `Paper`, `FillBar`, `WriteIn`, `Ruby` (pinyin over hanzi). Sheets: grab handle, Newsreader titles. Quiz: `_Seg`
    progress, `OptBtn` with a 对/错 stamp and shake, feedback on paper. Soul Sea: `soul_dial.dart` (`SoulDial` ring
    that turns to the chosen element, `WordOrb` with `core`/`labels`/`feeds`, `ElPanel`, `Journey` 14-day bars).
    商海 (`bct_stats.dart` = "Lautan Niaga"): city card with crowned buildings (pagoda, mast lamp, set-back, tank),
    a pin over the chosen one, round arrows, panel with the topic's two-character seal and name from
    `data/bct_topics.dart` (all 98 topics, 4 languages), the wooden 算盘 with diamond beads + a swipeable rod panel
    (`bctPendingAct` new/review/quiz, 通 → the building nearest 60 %), the ledger. Brush subset now also holds the
    topic seals and 本时利信通海 (`make_v14_fonts.py BRUSH`). Light ink on the painting (giok, night) gets a soft
    dark shade, dark ink a sky halo (Home realm, BCT rank). `contrast_test` treats text scrolled under the tab bar
    and the Soul Sea seal as covered.
  - **v14 · hidup** (Dec 2026, Josh: "instant and measured", "HSKK messy", "Ujian lacks a progress picture", "not
    alive yet"): Quiz and Cards start at once on every unit of the level (`App.runPool`, `qUnit` 0 = all, `qN`
    5/10/20, `cN` 10/15/25 in `hsk16_ui` as `qsc`/`qn`/`cn`); the header shows one `ScopeChip` (tune.dart) that
    opens the Atur sheet (type, level, unit, length); the result card (`_Summary`): `ResultRing`, a 好 `Stamp`
    from 80 %, the change against the last round of that kind (`xc_note.rq`), time, grown/streak/again tiles,
    "Redo the misses" (`Runner.redoMissed`) and "n more"; the grown words fly into the seal (`SealFlight`, the seal
    swells on `SealFlight.pulse`). Segments fill the moment an item is answered, "+1" rises over a right one, three
    right in a row glow gold. List: one level pill, a rail of unit chips, a divider per unit when every unit shows
    (`unitBy` defaults to 0); the floating title names the unit under it ("Daftar · Unit 03", divider positions
    noted while on screen in `_at`). HSKK is a hub of three modes (`hskkHubMode`: HSKK, Shadowing, Conversation)
    with one big microphone each and a 7-day speaking strip (`_SpeakStrip`: `SpkLog.spoke/days`, kept in `xc_spk`
    as `d` = {day: [answers, score sum]}, 30 days, in backups; fed by HSKK marks, the first try of each shadowing
    sentence and each conversation reply); Shadowing/Conversation preview today's sentence/situation and open their
    screens at that level/situation (`shadowStart`, `dailyStart`); Bicara BCT the same (`talkHubMode`,
    `shadowStartBook`). Ujian: `_ProgressCard` (tabs solid words by week = `LM.solidTrend` from `Mem.k` with two
    dashed weeks at the forecast's pace, simulations vs 60, accuracy by day = `LM.dailyAcc`), readiness per section
    in the hero (`LM.skillReady`), `_StagePath` 初中后圆 with the 圆满 date; in the BCT world `_BctProgressCard`
    (rank pillars `_RankPillars`, practice papers vs the next rank's pass line, the ledger's 14 days `ledgerDays()`;
    nothing new stored). `TrendChart` (draws itself, finger reads a point, pass label on the far side of the last
    point), `Count`/`RollNum` count numbers up. Tests: `progress_test`, `v14_test` hub/round/bct progress/list
    unit shots.
  - **v14 · cepat** (Dec 2026, Josh on alpha-56: "back to Home lags", "BCT tiles have no motion", "back from inside
    BCT A/B lands on Home", "a native's creative right answer scores low"): back returns to the screen a page was
    opened from (`App.cameFrom`, `backTarget()`, cleared on tab roots; used by the back button, the arrow and the edge
    swipe); BCT study modes (words/cards/quiz) grow out of the tapped tile (`ZoomSwap` in motion.dart); while the
    stage moves pages `blurLive` turns backdrop blur off (frosted fill stays) and the qi clock, sky and ink wash hold
    still, so only the moving page is drawn (`perf_nav_probe_test`, PERF=1). Bicara BCT practice: each task's action
    words gain their other business ways of saying it (`widenAction`, `_sameAction` in practice.dart); the task's
    detail said firmly in other words scores 6 (`practiceDetailFirm`); refusals (不了/做不到) never pass; off the task
    the client asks the same question again (B keeps no hints). `talk_creative_test`, `nav_back_test`.
    Round 2 (Josh's screen recording of alpha-57): the real "lag" was Home drawn as nothing while a page closed (the
    stage's moving stacks gave pages loose constraints, Home14 shrank to 0×0): every stage page is now
    `SizedBox.expand`; a closing page is drawn from a picture of its last look (`_takeShot`, `toImageSync`), since
    leaving a run clears it at once; `backHook` is taken in `build` only by the open screen (`app.screen` check), so
    a page built during a move no longer steals the back button (Bicara BCT A/B → Home). `page_motion_test`
    (FILM=1 → `test/film/`, not committed).
  - **v14 · mulus** (Dec 2026, Josh's grill answers on alpha-58: "still laggy" on a Snapdragon 8s Gen 4, BCT B needs
    guiding words, HSKK like the real exam): a hidden frame meter (`frame_meter.dart`; Help › About: tap the heading 5× (7× opens the review mode below and puts the meter back);
    `note['fm']`; each page change records Flutter's own frame timings on the phone, ui/gpu worst/median, in a pill at
    the top); page springs quicker (`Spr.zoom` .36/.92, `Spr.close` .3/1, stage `eps` .004), a closing page and its
    own painting fade before they are small (no dark block over the tile), Home dims less. HSKK follows the real
    paper (`hkPaper`): Dasar 听后重复 15 · 听后回答 10 (new kind `a`, `#A` in 1-dasar.txt, 101 questions with
    keywords and 4-language translations, scored by `scoreTalk` with a short-answer weighting) · 回答问题 2; Menengah
    听后重复 10 (`x`) · 朗读 2 (for 看图说话) · 回答问题 2; Lanjutan 听后复述 3 · 朗读 1 · 回答问题 2; heard parts
    (`hkHeard`) show no text before the answer, also on the hub; question pinyin for Dasar and Menengah; Dasar's read
    aloud stays as free practice. BCT B tasks show two harder hanzi-only words (the recipe's hint slot).
  - **v14 · tinta** (Dec 2026, Josh: the alpha-59 motion "uglier", "make it one with the app"): one motion language
    replaces the zoom out of the tile. A page **rises like paper** on the painting (24 dp + fade, `Spr.rise` .3/1; it
    brings its own still low painting `_PageGround`), the screen under it steps back to .97 and dims 8 %; it **sinks**
    (18 dp, `Spr.sink` .22/1) from a picture of its last look; the tile's hanzi seal flies on an arc to the page's back
    button and back into the tile (`SealHop` armed by `HanTile`, landing on `HopTarget` measured at rest, `_Hop` in
    stage.dart); tab screens cross-fade with a 16 dp shift (`Spr.tab`); the edge swipe slides the page right; content
    inside a page swaps with `inkSwap` (8 dp, 180 ms: quiz/cards runs, BCT study, grammar); BCT study modes rise and
    sink the same way (`ZoomSwap`). Quiet background: the sky stirs only on Home (`PaintedSky(live:)`, still
    elsewhere), qi only on Home and in a tribulation (its slot stays in the shell's Stack: a missing child shifted the
    stage and rebuilt it), the orb holds while pages move. `preview_film_test` (PREVIEW=1 → `test/preview/`, joined
    into a video with ffmpeg) films it for Josh before a build. Polish (8/10 → 10): rise 32 dp with the fade along
    70 % of the move (`Spr.rise` .36/1, `sink` .26/1, `tab` .3/1), the seal 34→30 dp with a lifting shadow on a 36 dp
    arc, tabs fade old-first (no double image, no bare painting), a closing page's screen has its painting in place
    at once (`sky.m.jump` when leaving a page; the ink wash only between tabs). The frame meter is off by default
    (v1.15, Josh: off for Play; `FrameMeter.defaultOn` = false; 5 taps on About's heading turn it on).
  - **v14 · sutra** (Dec 2026, Josh on alpha-60/61: "too fast, a placebo; smooth like an Apple device", "blinking",
    "appear where the button is, out of it and back into it, extraordinarily smooth, at 60 Hz too"):
    - **Pages grow out of the button** (`stage.dart`, a container transform): the press's rect (`TapOrigin`, noted at
      touch-down) opens as a rounded rect to the screen (`Spr.rise` .5/1, `v: 1.6`, ≈450 ms), the page scaled to its
      width inside, fading in over its first fifth while still small; the screen under it leans 3 % towards the
      button and dims 14 %; going back the picture shrinks into the same rect (`Spr.sink`, landing on the tile) and
      fades out as it lands (`_origins`: rect + the screen it was opened on). No button (the app opened it): the page
      **rises the full height** as paper and **falls** away (`Spr.fall` .56/1). Every move aims a little past its end
      and rests the moment it arrives (`_fallen`); a move can be turned round half-way from its value and speed.
    - **Pictures, not screens, move**: while anything moves, every screen on the stage and the painting are drawn from
      a picture made once (`SnapshotWidget` + `stageSnap`; the shell's `_SkyHost` too); `MoveLook` (motion.dart) draws
      a picture scaled/clipped/faded/dimmed straight onto the canvas (no offscreen layer); a closing page is its
      picture taken before it was left (`ShotPainter`). A page's picture stands on a picture of the painting
      (`skyGround`, per mode, `SkyPainter(asShell: true)` = exactly the live painting); between tab screens each
      picture carries its own painting, so they cross-fade together (the stage jumps `sky.m` once pictured; the shell
      leaves tab moves and opening pages to the stage). `_prepare`: frame 1 builds the new screen unseen, frame 2
      pictures it (anything measured after a first frame is in place), frame 3 starts the spring. While moving,
      screens get `TickerMode(false)` + `Arriving` → `motion(context, ms)` = zero, so counters, rings and bars arrive
      finished and the live screen after the move looks like its picture. The arriving page takes touches from 85 %.
    - `motion_steps_test` measures every frame at 60 and 120 Hz (largest edge step ≤ 75 / 40 dp, never backwards);
      `preview_film_test` (`PREVIEW=1 PREVIEW_FPS=60 PREVIEW_THEME=dark`) films it; check films for dips/pops (a
      frame-diff jump after calm frames = the picture and the live screen differ). Tests pump in big steps:
      `bootApp` sets `stagePrepare = false` (moves start at once); the motion tests set it back to true.
    - `BctStudy`'s `ZoomSwap` (now in stage.dart) does the same inside the BCT world (grow from the tile, shrink back).
    - Sheets: `sheetHold` (counted in `openSheet`) pictures the stage and rests blur while a sheet moves; `blurOn`
      (glass.dart) = nothing moves (blur, the orb's turn, the mist); `blurHold` for in-place views. The shell's tab
      bar and notices keep their blur (`Glass(steady: true)`): blur switching at each move read as a blink.
    - Frame meter: reads the display's refresh rate and counts frames late for it (`late`: the UI or the GPU took
      longer than one refresh).
    - Round 4 (Josh on alpha-62: "the orb is hard to spin, a swipe scrolls", "yellow lines", "scroll not smooth at 60
      and 120 Hz"): the orb takes touches only on the ball (`_BallHit`) and claims a drag after 4 px, before a scroll,
      the Home pull or the tab pager; overlays (word peek, flights, the tower morph) carry their own `DefaultTextStyle`
      (an overlay without one gets Flutter's yellow double underline; `orb_peek_test`). While a page scrolls
      (`scrolling`, from a `NotificationListener` around the stage, rests 120 ms after the last scroll ends) blur rests
      everywhere, the shell's steady bar included, and comes back over 220 ms (`_Frost`); the mist and the orb hold too
      (`blurOn`). The painting is drawn from a picture wherever it is still (every screen but Home; `_SkyHost` makes it
      anew when `sky.all` changes). `scroll_rest_test`.
    - Presses .965 with `pin` .12/1 and `pout` .34/.72. **Haptics** = one vocabulary `Hx` (`lib/app/haptics.dart`:
      tap tick snap sheet unsheet close open grab ok no streak seal win lose; never call `HapticFeedback` directly):
      `Press` runs its action through `Hx.touch`, which says "tap" only if the action said nothing by the end of the
      next frame (a tile that opens a page buzzes "open" once); within 120 ms a second word is dropped unless it is an
      answer or result that outranks the first. `Haptics.kt` plays each word with the motor's primitives
      (`VibrationEffect` compositions, Android 11+; predefined effects before; `USAGE_TOUCH` follows the phone's
      touch-vibration setting); method `haptic` on `xueci/native`. Settings › Getar: Penuh/Halus/Mati (`hsk16_ui`
      `hx`, soft = 60 %). `haptics_test` checks one action = one word.
- **Glass** (Josh: Samsung Galaxy "Fluid AI" glass + Apple Liquid Glass; the earlier flat cards looked cheap):
  `paintGlass()` in `glass.dart` is the one material — milky fill (`Pal.glassA/B`, `innerA/B`), light from the top left
  (`sheen`), a white glow inside the edge (top-weighted on dark), a rim bright along the top with a glint at the
  bottom-right. Kinds: `GK.panel`, `GK.inner` (inside a panel/sheet: `GlassDepth`), `GK.frost` (floating, real blur),
  `GK.lens` (chosen tab/level/segment: `TabLens`, `HskLens`, `LensPill`). Dark and true black use `_darkGlass`
  (the mockup Josh chose, Oct 2026): a thin white veil, one even hairline, light on the top edge, shade on the
  bottom, no milky glow; frost lets the blurred page through; no drifting glow on dark; the tab lens is a soft pill. `GlassFlat` = grouped rows in one glass
  (`SGroup`). Background = the v14 painted sky (above). Shadows only outside shapes
  (`OuterShadow`). `contrast_test` (WCAG 4.5:1, large text 3:1, light/dark/black) must stay at 0 findings: tune `Pal`
  against it (`CDUMP=1` writes the measured images to `test/cdump/`). Locked/unreached things are drawn in ink
  (`p.soft`), never faded with `Opacity` (the test reads them as text).
- **Motion**: transform/opacity only; v14 springs (`Spr`) for anything a finger or a page moves, 200–300 ms
  fades elsewhere; a 1 s morph with staggered entrances was rejected. No light that
  follows the finger, no tilt. Screen and question switches show only the incoming view (`reverseDuration: Duration.zero`,
  `layoutBuilder` = current) in a `RepaintBoundary`; `Press` springs inside its own boundary.
- **Smoothness**: blur only on floating layers (tab bar, header capsule, sheets, menus, toasts), grouped with
  `BackdropGroup` + `BackdropFilter.grouped` (σ 16); shadows of rounded rectangles are analytic (`drawRRect` with a mask
  blur), never a blurred path; `paintGlass(rr:)` takes the RRect fast paths. Engine views go through `app.memo(key, f)`
  (kept while `Store.ver` and the minute are unchanged). Clocks redraw themselves, not the app. No `dynamic` in hot loops.
- **Opening** (`splash.dart`, Josh Nov 2026: no app icon, it may change): the system splash is only the background
  (`splash_none`, `mm_bg`; it fades out in 150 ms), then on a cold start that opens on Home the v14 ink opening
  (above; ≈1.8 s, `splashT`, Home's pieces `Rise`); a tap skips; remove animations = a fade. Start tasks (tour, goal
  sheet) wait for it. Tests set `splashOn = false`.
- Home must fit one screen (360×680 up) and keeps its order (Apple redesign, Josh, Oct 2026): header (wordmark, one
  frosted capsule: cultivation days, 护法 coin, backup cloud, Settings) → `RealmRow` (small orb beside the realm name and stage bars,
  ? top right) → `PlanCard` (Today: big numbers, one wide Start, 2 min + 试 below, goal link; `tight` on small
  phones/large text puts them in one row) → word mastery (one line: % + bar + "HSK n · words ⌄"; a tap opens the sheet with the HSK lens and counts) → tab bar.
  Tablets: Home14 in a centred column with `MasteryFull` (HSK lens, bar, counts) under or beside it (v14 above). Don't add rows to Home without taking space elsewhere. Text follows the phone's size (clamped 0.85–1.6; compact chrome
  uses `Compact`, half-way).
- Tab bar (v1.4, Josh: like Gala): a capsule of three tabs **HSK · HSKK · Ujian** (`TabBar2`, `tabOf()`: home, list,
  card, quiz count as HSK) plus a separate **Soul Sea button** (`SoulOrbButton`, v1.6 Josh: a red seal with the realm's hanzi top to bottom, slightly askew, stamps again on a new realm (250 ms, fade with remove animations), gold line while open, label "<Soul Sea> · <realm>"; the black hole of v1.5 is gone, don't bring it back), 64 tall, icon with
  its name, a glass lens that can be dragged; hidden in session/placement/tribulation/`hkrun`, while typing and in
  exams. List/Cards/Quiz/Grammar (语法, v1.6) sit on Home as `StudyRow` under the plan, icon over name (on tight phones word mastery becomes a 5th tile in front).
  A one-time toast `navMoved` (`note['nav14']`) tells old learners.
- HSK lens (Josh: clear, "murim"): clear glass tinted by the level, the realm's colour glowing inside, a faint ring of
  the five elements, a thin gold line on top; the chosen number takes the level colour.
- Focus header (`Capsule` in focus.dart, iOS large title): back chevron + 31 pt title (+ trailing buttons in one
  frosted capsule), then a row of glass pills (Quiz/Cards: the one `ScopeChip`; List: the HSK `HeadPill`); menus drop from under the pills
  (`Capsule.menuTop`). Quiz: the prompt alone in its card, answers below (rows; a 2×2 `tile` grid for hanzi/tones),
  a line only where needed (typed pinyin, what you chose) + Listen again + a big Next; the run's count sits at the
  right of the pill row (`pillTrail`). Big actions are 56 tall (`MainBtn(big: true)`). Gestures: sheets drag down,
  the card front swipes (right = know, left = don't; `_Swipe`), scrolled screens show `FloatTitle`.

## How the app works

- **Words**: fields `l` level · `n` number · `u` unit · `h` hanzi · `p` pinyin · `s` pinyin per character · `z` example
  sentence · `zp` its pinyin (word in `{}`) · `m`/`t` Indonesian meaning/translation · `em`/`et` English · `vm`/`vt`
  Vietnamese · `hm`/`ht` Thai · `f` Zipf frequency · `g` jieba part of speech. Re-run `sentence_pinyin.py` after editing
  any `z` or pinyin. Hand-fixed pinyin: 目的 mùdì, 充分 chōngfèn, 更换 gēnghuàn, 尽力 jìnlì, 牛仔裤 niúzǎikù, 适当 shìdàng,
  水分 shuǐfèn, 挑战 tiǎozhàn, 相册 xiàngcè, 行业 hángyè, 背包 bēibāo. Sentence pinyin reads HSK 1–6 sentences with HSK 1–6
  words only; `NOT_BEFORE` and `FIXED` cover the rest; 的 alone is de, 周一 is yī.
- **Engine `LM`**: FSRS-5 with one state per word (`w`, drives schedule and level) and per skill (`m` meaning, `f`
  form/recall + sentence, `s` sound/tones + listening). Level = round(20·ln(1+S)/ln 121), capped at 13 until `f` and
  `s` were passed. `LM.answer(...)` is the only way answers are recorded. `plan(goal)`, `session()`, `cardDeck()`,
  `quizRound()`, `mockExam()`, `question(d, q)` (look-alike distractors). `optimize()` fits the parameters to the
  learner's reviews (≥100, pulled towards the defaults), at most daily. `modelCheck()` shows predicted vs real recall.
  Mastery bands: 0–6 red, 7–13 yellow, 14–20 green; **solid** = level ≥10 + passed `f` and `s`.
- **Runs** (`runner.dart`): Cards, Quiz and the session share one `Run` of items. Cards: "Don't know" / "I know it" →
  adaptive quick check → back side; "I was wrong" undoes an unchecked claim. Quiz types `m`, `f`, `s`, `l`, `c`, `p`
  (typed pinyin: tone numbers or marks, ü as v, same-meaning words accepted), `t` (sentence → translation, multiple
  choice), `mock`. Guided and the Quick exam were removed (Josh); a saved `auto`/`exam` falls back to `m`.
  Wrong items come back 4 items later (max twice). **Sentence-gap help by level** (Josh: beginners give up or cheat;
  change how questions are asked, never the word lists): HSK 1–2 meaning + pinyin, 3–4 meaning, ≥5 the sentence
  alone (`clozeAid` in `run_view.dart`); in practice the help fades as the word gets strong (pinyin off from level 7,
  meaning from 14); tests keep the level's help (placement counts helped gaps as easier, `itemB`); this help keeps
  full credit, *Show translation* = no skill credit; *My choice fits too* (3/day) undoes and marks the pair. After
  misses (<70 % of the last 8), a well-known word comes next (`_ease`, ≤4 per run, not in tests). **2′** on Home =
  six of today's reviews (`quickOf`).
- **Grammar book (v1.6, Josh)**: `app/grammar.dart` (`GBook` loaded at boot, band added by `openBand`; `GProg` =
  `xc_gram`, held = n ≥ 3 and S ≥ 10 d; `GPractice`: `gap` (the point's word blanked, 3 grammar words of the level as
  distractors) and `order` (`lm.pieces`), `run(p)` uses each sentence both ways when few, `review(l)` = mixed;
  `gramFirst` = sentences showing the level's points first, hooked as `lm.grammarFirst` (placement `wo`, mock
  `wo`/`c`/`lj`, tribulation 语)), `ui/grammar.dart` (`GrammarScreen`, route `grammar`, HSK tab; level menu, points by
  category, point page, practice with feedback at once, end). Home `StudyRow` has a 4th tile 语法 (icon = 语). Mock
  advice names the points behind missed sentences (`bk:'gram'`); realm guidance adds `gramAdvice` (third). Advanced
  points show as one level 7 only after the gate (label built at runtime, never written in sources).
- **Syllabus Map** (`app/syllabus.dart`, `ui/syllabus_screen.dart`; marks in `note['sy']`, in backups): chapters built
  from `syllabus_core.g.dart` (`mobile/tool/make_syllabus_core.py`, needs jieba: core words = level words the chapter's
  dialogues say + `HAND` + topic stems; grammar placed by the same sentences). **Second dialogues** (Josh, Dec 2026:
  "percakapan kedua per bab"): every HSK 3–6 chapter has two (`SyllabusChapter.talks`); 4 HSK 3 chapters reuse a bank
  dialogue (`REUSE` in `content/speak/talk2.py`), the other 72 are written in `talk2_h3.py`…`talk2_h6.py` (h3-21…h3-32,
  h4/h5/h6-21…40: 4 turns + close, 4 languages, 2 slot values, words within the level: HSK 5–6 have none above it).
  `python3 content/speak/talk2.py` checks fonts, secret words, model answer vs `re`, nonsense, keywords, unique last
  lines, lists words above the level, then writes `daily_talk.json` + `syllabus_talk2.g.dart`; then run
  `make_syllabus_core.py` and `make_assets.py`. The mission pillar wants both (`m` gets `t2:<chapter>` for the second:
  chapter and dialogue ids can collide, e.g. h3-12); chapters sealed under the one-dialogue rule stay sealed: a one-time
  step (`note['sy2']`) computes them with the frozen maps in `syllabus_core_v1.g.dart` (never regenerate) into the mark
  list `dn`. Backups say `syv: 2` (marks already follow these rules): `applyRestore` turns this phone's own marks
  first (`beforeRestore`), and a backup without `syv` (made by an older app, also another phone's Drive copy) has only
  its own missions converted (`adoptOldMarks`). `talk2.py` keeps the learner's voice the bank's: Thai ผม/ครับ (เรา
  among friends), one pronoun per speaker in Vietnamese and Indonesian. Core-word coverage per level: HSK 3 60 %,
  4 37 %, 5 28 %, 6 22 %.
  **Graded readings** (Bab Hidup 2.1, plan 5.7): one reading per HSK 4–6 chapter in `content/story/h4.txt`…`h6.txt`
  (format in `docs/bab-hidup.md`: cast, zh 120–250 hanzi, py, id/en/th/vi, `new:` 15–25 level words no chapter
  dialogue says (HSK 5 up to 28, PENDING-JOSH), 3 questions A/B/C). `python3 mobile/tool/make_story.py [--report]`
  checks fonts, secret words, every word within the level (cast names allowed), `new:` words said and untaught, answers
  not copied from the text, then writes `assets/data/story.json` + `syllabus_story.g.dart`; `make_assets.py` runs it
  (does nothing without story files). Chapters carry these as `SyllabusChapter.storyWords`, apart from `words`/`core`,
  so the word pillar asks finished chapters for nothing new and `syllabus_core_v1.g.dart` stays frozen. With the
  readings: HSK 4 70.6 %, 5 60.1 %, 6 46.0 % (6 stays under its 60 % goal at 25 a reading). Cast glyphs 刘 娜 are
  not yet in the font subset: `make_fonts.py` now reads `content/story` and `content/lesson`; re-run it with `fonts-src/`.
  Home's word-of-the-day chip stays removed (Josh, Dec 2026: "clean look"); the Today card is the chapter card.
- **Realms** (Josh's cultivator idea): 凡人 (0, untested), 炼气 筑基 金丹 元婴 化神 渡劫 (1–6 = HSK 1–6), 飞升 (7). Only
  tests change the realm. Stages 初期/中期/后期/圆满 = progress <25/25–50/50–80/≥80 %, progress = (solid words + ½ × the
  placement estimate for the rest) ÷ the level's words. One test a week (placement or breakthrough); leaving after 10
  answers counts. Placement (v1.6, Josh: an exam, difficulty 9): 60 timed blind questions, "Don't know"/time out = wrong; HSK 1–3 choice (+ order at 3), HSK 4 typed pinyin, listen → meaning (6 options), cloze, order; HSK 5–6 typed pinyin + meaning (`pm`, both right); strict pass (`ptNeed`, ≥.85/.92 + ratio); `placement_sim_test` keeps an HSK 4–5 learner out of 渡劫. Sets the realm once (at most 渡劫; one retake
  within 14 days). Breakthrough = 雷劫 tribulation: strikes 识 m ×5, 忆 p ×5, 听 l ×5 (skipped without TTS), 读 c ×5,
  语 wo ×5 (v1.6, sentences of the level's grammar first), 速 m ×8 timed; pass = every strike ≥70 % and total ≥ 75 % (80 % from HSK 5). Grade 道基: 完美 no mistake, 上品, 中品,
  下品; placement realms are 认定. Stability: a realm rests on the level below; fading (spaced answers <70 % or recall
  <0.6) makes it 境界不稳 until a 试炼稳固 (15 words, 80 %). Guidance (`advice()`), forecast, breakthrough chance.
- **The gate** (sealed): a breakthrough to 飞升 opens 仙门 (`xc_lvl.gate`), loads the sealed band (HSK 7–9, realms 8–10),
  shows the ceremony once (`gs`: ≈11 s on a 412×892 stage, the strike, the 飞升 orb in the five elements, the doors
  open, 天外有天 + 开 seal, the path 飞升→8→9→10, `gateNew`/`gateKeep`, a tap goes to the end; its screenshots only
  with `GATE=1` into `test/gate/`, never committed or made in CI); a 飞升 from placement gets a make-up tribulation on HSK 6 first. A restored backup
  keeps the gate only with a real breakthrough and ≥50 % of HSK 6 words stable.
- **Rewards, look back, Sharp Ear, exam date, weak kinds (Dec 2026, Josh: "kelima usulanmu", the Docs plan "XueCi: Kilas balik, hadiah, dan latihan pintar")**:
  - `app/rewards.dart` `RewardBook` (`xc_rw`) + `data/reward_data.dart` (`rwDefs`: 17 medals = Huhu in a costume each, 4 titles = hanging scrolls, 5 streak treasures 7/30/100/180/365; `rwQuotes` = the audited classical lines, 4 languages; unit seals share line 28). `check()` (on Home 520 ms after arriving, with `charmTick` and `wraps.keep`, so a page move never pays for it; after a paper, after Sharp Ear) gives what `facts()` meets; the first check ever gives what the learner already had in one welcome sheet, seals quietly. Charm 护身符: 1 per 30 days of a run (2 held), `charmTick()` mends a day just missed (yesterday or the day before) through `LM.keep` (days that hold `streak()` like practice) and `LM.streakGap()`. Pictures: `art/badges.html` → `node art/make_badges.js` → `mobile/assets/badges/<id>.webp` (288 px; drawn as PNG, turned into lossless WebP by `art/png_to_webp.py`, v2.0.7) + `art/badges-preview.png` (look at it). UI `ui/rewards.dart`: `CollectionRow` (Soul Sea), `RewardsScreen` (route `koleksi`), `openReward`, `openNewRewards` (stamp + `Hx.seal`, `app.onRewards` on Home), worn title as a red tag beside the Soul Sea title.
  - `app/wrap.dart` `WrapBook` (`xc_wrap`): each finished week summed once (`keep()`, a year back at most; the log is read once and split by week), month = weeks whose Thursday is in it, year = months. `due()`: the 1st–7th the month (January: the year), else last week, until opened. Home shows `WrapPill` in place of the date (no new row); `ui/recap.dart` `RecapScreen` (route `recap`, `app.recapOpen`; null = archive): swiped cards days/words/accuracy/simulations/rewards/advice (`AdviceList(max: 2)`). Not yet: sharing a month/year as an image.
  - `app/ear.dart` `EarBook` (`xc_ear`) + `mobile/tool/make_ear.py` (→ `assets/data/ear.json`, HSK 1–6 only: one syllable differs by tone, or initial zh/z ch/c sh/s l/n f/h r/l, or final an/ang en/eng in/ing ian/iang uan/uang; no neutral tone; single-character polyphones out; `--report` lists them). Own pairs = listening answers that picked the other word ≥2 times. Forms: which hanzi / same or different / which word in the sentence (HSK 3+). Passed = right on 3 days; form 1 and 3 answers go through `LM.answer(q 'l')`. `ui/ear_screen.dart` (route `ear`, from the quiz settings sheet and the guidance).
  - **Tone Pairs + Dictation (v2.1 practice)**: two more modes in Sharp Ear (`earMode` 0 ear / 1 tone pairs / 2 dictation, a `SegPill` under the capsule while no run is open; no Home rows). `app/tone_pairs.dart` `TonePairs`: the 20 two-syllable pairs (1–4 × 1–4 + neutral) from HSK 1–4 words up to the learner's level (no 一/不), listen → pick the pair → say it (`SpeakArea` only when `app.canListen`); tally per pair in `note['tp']` (pair → [right, asked], halved past 24), weak = <70% after 3; backup `tp` (replace sets, merge keeps the larger count). `app/dikte.dart` `Dikte` + `mobile/tool/make_dikte.py` (→ `assets/data/dikte.json` via make_assets: chapter dialogue lines, slots filled from the first variant, one syllable per hanzi; `--report` lists lines left out): type pinyin (`markPinyin`: letters aligned, tone numbers or marks, v = ü, 一/不 sandhi and neutral accepted) or order `LM.pieces`; long lines cut into sentences (`parts()`, phone voice, no translation). `VoicePack` plays whole unfilled lines, else `speak`. Grades: `app/practice_grade.dart` `gradeWord` (met words only, never Easy) — tone pairs `l`/`s`, dictation pinyin `l`, order `c`. UI `ui/tone_pairs_view.dart`, `ui/dikte_view.dart`, `ui/practice_kit.dart`; tests `test/practice_test.dart`, `test/practice_screens_test.dart` (shots `pr-*`, own contrast loop).
  - Exam date: the goal's `t: 'exam'` (already planned by the engine) now counts down in the Today card's pill (`ui/exam_date.dart` `examPill`); after the date one sheet asks the result (`goal.res` 1/0/-1; 1 gives 金榜). Official 2027 dates were not published when checked (Dec 2026), so no quick picks yet; BCT dates are not a goal yet.
  - `app/weak.dart`: `xc_mock` rows of written papers keep `{kind: [right, asked]}` at index 7 (index 6 then 0/1); a practice type (`weakQ`) is weak when <60 % in 2 of its last 3 papers with ≥8 questions, until the latest is ≥70 %; `Runner._withWeak` puts ≤6 such questions into the day's session once a day (`note['wk']`); the guidance shows it with its evidence (`'weak'`), and own sound-alike confusions (`'ear'`).
  - Soul Sea (Josh): the guidance, today's trial, cultivation days, rest and realm history cards are gone (guidance stays in the realm sheet, days in the header calendar); the three journey tiles are one short strip.
  - 护法 donor awards (Josh, Dec 2026: silhouettes with their names before, all open after any donation; policy text calls them "penghargaan"): `rwPatron` in reward_data.dart (badge `hufa` = the shield, titles `pHufa` 护法, `pZongmen` 宗门恩人, `pJishi` 济世, `pHudao` 护道者, quotes 101–105 outside the audited 36), given by `RewardBook.check()` when `app.patron`, kept in `xc_rw.g` but not in `rw.count` / the "n of 26"; the titles are wearable (`RwDef.wearable`). Their part of Koleksi sits before the unit seals; `openDonate` shows the new-reward sheet after a first donation. Pictures in art/badges.html (`guard()`, scrolls on a gold sunburst).
  - Soul Sea `PathCard` (realm.dart; Josh, Dec 2026: word mastery and the path in one compact card, mockup "path"): path (`RealmPath(quiet: true)`), realm + stage + %, stage bars, one next line, the level's new/growing/solid (solid = `LM.solid`, as the stage counts), placement + Statistik side by side for 凡人, else `TestBtns` + Statistik. Journey keeps the strip and the 14-day bars.
  - Look back as a picture: `drawRecap` in share.dart (1080×1350, dark ink like the cultivation card: period, four numbers, the week's seven days or the weeks/months as bars, up to five reward pictures, the realm); the share button sits in the recap's capsule; `openPngShare` is the shared preview sheet.
  - The real BCT exam (`App.bctExam`, hsk16_ui `bx` = {lv 101|102, date, res}, in the backup's ui): set in Ujian BCT's hero (`openBctExamSheet`, exam_date.dart), counts down there (`bctExamPill`), asked after the date (`askBctExamResult`, only when the HSK question did not ask that start); a pass counts for 金榜 (`examPassed`). It plans nothing.
  - The brush subset (`make_v14_fonts.py BRUSH`) now holds every reward name; the source font comes from google/fonts `ofl/mashanzheng` (a sparse git clone works in cloud sessions).
- **Soul Sea** (Stats tab): the orb (≤900 words, lines between words sharing a character, brightness = recall, colour =
  level; spins, slows to a stop), the five-element ring (土 root = realm progress, 木 cult = memory days, 水 sense =
  recall now, 金 dao = "I know it" that held up, 火 insight = days to solid; segments fill clockwise along 木→火→土→金→水;
  weakest = dashed, strongest = filled + title), today's trial, cultivation days (meditation days and one free day a
  week keep the streak), rest numbers, realm history, the cultivation card (1080×1350 PNG, shared via the phone).
- **Rest**: one 调息 break offer per sitting (accuracy drop, slowing, or 25 min) with a breathing guide; meditation days
  (0–2 weekdays: no plan, reminder quiet, reviews pulled a day earlier); late-night note; welcome back after ≥2 days.
- **HSK mock exam** (Josh: like the real exam; the **HSK 3.0** paper): `LM.mockPaper` = questions and minutes per
  section (听力/阅读/书写; HSK 1 has no writing; HSK 5–6 essays are replaced by sentence building), full or short (⅓,
  `mks` in `hsk16_ui`). Each section has its own clock, starting at its intro; time up = the rest of it unanswered.
  Kinds: `l`, `ls` (word heard in a sentence), `lj` (same/different: a written sentence, maybe with one word swapped),
  `lt` (meaning heard), `m`, `c`, `t`, `wo` (pieces in order; cut by the sentence's pinyin, `LM.pieces`), `wh`
  (hanzi for the pinyin in brackets, sound-alike options). Sentences play twice at most; HSK 1–2 print pinyin. The
  log keeps them as `l`/`f`/`c` (`LM.logQ`). No feedback until the end; each section /100, pass 60 % (HSK 3.0 marks
  unpublished), every question reviewed, advice with practice buttons; history in `xc_mock` (+1 = short).
- **The written paper (Dec 2026, Josh: "like the real exam", his recording of an HSK 3.0 mock)**: HSK 1–6 no longer
  use `LM.mockExam` but a written bank: `content/mock/<L>.txt` (by hand; five papers A–E per level, "written for
  XueCi, not official questions") → `mobile/tool/make_mock.py` (run by make_assets) → `assets/data/mock.json` +
  `assets/scenes/*.webp` (lossless WebP since v2.0.7; pictures: Fluent Emoji High Contrast bodies in `content/mock/scenes.json`, MIT, drawn once by
  Playwright and committed, tinted with the theme's ink by `SceneImg`; unused ones are pruned). Format: `## kind id`
  blocks, `key: value` lines, items `- text = ANS | id | en` (separator " | " with spaces), options `A=…/B=…`,
  dialogue lines `男：…/女：…/问：…`, `allow:` words above the level (several lines add up; global `NAMES`), py
  items `{字|pīnyīn}`. Kinds: `pq`/`pq2` (hear, pick one of three pictures), `pic` (dialogues → pictures A–F),
  `picr` (sentences → pictures), `dq` (a dialogue + its question), `mq`/`ml` (a dialogue or talk, several
  questions), `pair`, `gap`, `gapw` (word banks), `rq` (a text + ★ questions), `cz` (a passage with gaps, options
  per gap), `ins` (a passage, five gaps, six sentences), `po` (five sentences in order), `py` (pinyin → hanzi), `mk`
  (a sentence with a word), `ord` (pieces · in · order; `；` between right orders), `es`/`el` (an essay: `word:`
  all to use, `min:` characters, `ex:` a model). The tool **refuses** words above the paper's level, hanzi outside
  the font subset, secret words, a missing picture, an answer not among the options, two items with one answer in a
  group; HSK 1–2 get pinyin on every line and option. **Item standard** (`quality()`, `QUALITY_STRICT`, Josh Dec
  2026: "follow the standard even if the content differs"; `python3 mobile/tool/make_mock.py --report` prints the
  numbers): from HSK 3 the choices of one question are alike (longest ≤ 2× shortest + 2 hanzi); per level and kind the
  right choice is the only longest no more than chance + 12 points; the right choice is the only one heard/read word
  for word in at most 35/30/25/22 % (HSK 3/4/5/6), 35 % (BCT A) and 25 % (BCT B), so answers are paraphrased and wrong choices come from
  the script; no sentence (≥8 hanzi) on two pages of a level. Not checked by the tool but kept by hand: one right word
  per gap, HSK 5–6 passages ~250–400 / ~350–550 characters, HSK 1 `pq2` pictures related to the question (a place
  for 哪儿, food for 吃) with only one that answers it. Options are written with the answer wherever it fell and the
  tool puts them in an order of their own per page (`shuffle_letters`, seeded by the page id), so the letters spread. `app/paper.dart`: `paperPlan[L]` (the official parts, counts,
  instructions), `paperMinutes` (HSK 5–6 writing 40/45 min; the engine's own `mockPaper` stays for the fixtures),
  `paperShape` (what the Tests screen shows), `buildPaper` (recently used pages last, `note['mku']`; pages kept whole,
  other orders tried until a part adds up; short = a third of each part, a page cut to what is left), `paperRight`
  (essays and sentences: a guide — words used and long enough), `paperScore` → `mockSaveRaw`. `ui/paper.dart`
  `PaperScreen` (intro → section intro → pages → result with every question, script and translation; replays
  `paperPlays(L, short:)`: full = the official rule (每题听两次 HSK 1–3, 每题听一次 HSK 4–6; BCT（A） 2, （B） 1),
  short = practice (Josh, Dec 2026: HSK 1–3 free while the section has time, HSK 4 3×, HSK 5 2×, HSK 6 1×)).
  **Recordings play as ONE native queue** (`App.sayScript` → `speakScript` → `SpeechEngine.scriptNow`: the first
  line flushes, the rest and the silences are queued, 600 ms between turns, 2.6 s between questions; per line
  voice, taken when queued; **pitch is never shifted** (Josh, alpha-69: a shifted voice sounded robotic, both 男 and
  女); 男 = `App.otherVoice` (`hsk16_ui.tm`: `auto` = a second offline voice of the same locale with quality ≥ the main
  one, `same` = one voice, or a picked offline voice; Settings › Suara pria di simulasi, `_ManVoiceList`, a pick plays
  a two-voice line; never an online voice), 女 and 问 the main voice). Matching groups (`paperGroups`): a choice
  given to another number moves there (`_answer`), one choice per item as in the bank. Never chain lines from Dart on done events again: every TTS event carries
  `sid` (the caller's id) and `_onTtsEv` ends only its own utterance; a late done/stop of an earlier line used to end
  the next one, whose QUEUE_FLUSH then cut the line still speaking (alpha-68: "amburadul"). HSKK prompts use it too.
  `ttsNormalize` reads CA4108/G105, phone numbers and room numbers (房间是805, 楼1205) digit by digit, 1 = 幺.
  **Computer-test layout** (Dec 2026, Josh's video of an HSK
  CBT mock, in XueCi style): a top bar with the answer sheet (`_TopBtn(I.grid)` → `_openSheet`: number cells ≥52 dp
  stretched to fill the row (5–12 columns), answered = tint + a small bar (not colour alone) / ★ flagged / current page,
  each read to TalkBack with its state (`ppCellDone/Flag/Here`), tap jumps via `_jump`), a ★ flag for the active question (`PaperRun.flags`,
  `_activeKey`) and the clock; each page heads with 第N部分 + the instruction + the question range; listening shows
  `_player` (audio bar) and, for groups, a two-column chip grid (number, star, speaker, moving `_Wave` (still with
  remove animations), answer slot); reading groups (`pair/gap/gapw/ins/po/picr`) and texts (`rq/cz`) use
  `_SplitPane` (`_splitOf`: the text or bank on top, questions below, a drag handle, top share .22–.78; a tap on the
  handle steps .3/.48/.7 and TalkBack can raise/lower it; ≥900 dp wide the panes sit side by side, text left, and the
  page column widens from 720 to 1180 dp for those pages); Prev/Next at the bottom (`MainBtn(fit: true)`: one line that
  shrinks, never broken inside a word). The intro lists each section's name over its counts (no squeeze at 160 % text). `make_mock.py` `SPLIT_OK` (学会 才能 得了 一道; 成 from HSK 5) lists word splits that are not
  above-level words. `paper_test` checks the bank, every level's structure and full marks, and films each kind of
  page into `test/goldens/paper*-…` (look at them).
- **The BCT papers (Dec 2026, Josh: "a standard BCT mock, not one that looks like HSK")**: research in
  `reports/Gaya soal mock BCT.md` (Claude's session, from the official samples BCTA0001 / BCTB0001). Written banks
  `content/mock/bct-a.txt` (level **101**) and `bct-b.txt` (**102**), three papers A–C each, checked against HSK 1–2 +
  `content/bct/words-a.txt`, or HSK 1–5 + all BCT words (`make_mock.py` `BCT`). `paperPlan[101]` = 听力 `tf` 10 (picture +
  heard word → √/×) · `pq` 10 · `dq` 10 (3 options) | 阅读 `gap` 5 + `form` 5 (a form, bank A–F) · `rq` 20 (★, 3
  options) | 书写 `py` 10; 20/30/10 min, every recording twice. `paperPlan[102]` = 听力 `dq2` 20 · `dq4` 15 · `mq` 15
  (questions heard, four options printed) | 阅读 `rq` 20 · `ins` 10 (seven options A–G) · `mt` 10 (four texts A–D, a
  letter may come back) | 写作 `es` (a chart, ≥80 字) + `el` (a letter reply with (1)(2)(3), ≥150 字); 35/60/40 min,
  every recording once. Materials print as they look (`PaperDoc`: `look:` email/sms/web/notice/card/table/sign/
  chart/article, `head:` lines, "/" paragraphs, "|" table cells, `__underlined__`; `PaperChart` draws bar/line/pie
  from `chart:` with every value read to TalkBack). Essays mark by `need:` groups (hidden; the guide only). No pass
  mark: the result says so (`ppBctNoPass`). Ujian BCT's A/B open the written paper (`app.startPaper(101/102)`);
  `LM.bctExam` stays for section practice and the engine fixtures.
- **Backup** (Antigravity, PR #10, Dec 2026; tested on Josh's phone with alpha-72): a `.huhulingo` file = `HUHU2\n` +
  deflate-raw(JSON) with everything incl. the full answer log (`makeBackupBytes`/`readBackupBytes` in `app/backup.dart`;
  the old `XUECI1:`/`XUECI0:` codes still restore, `makeCode`/`readCode`/`applyCode` kept). Save/share/open-with
  through SAF (`BackupFile.kt`), restore as `RestoreMode.merge` (newest FSRS review per word, logs deduplicated, days
  and rewards united, realm/gate never lowered, Syllabus Map marks `sy` = `note['sy']` joined) or `replace` (a backup
  without `sy`, made before Dec 2026, leaves this phone's marks alone); one undo from `pre-restore.huhulingo`. **Google Drive
  sync** (opt-in, `drive_sync.dart` `DriveSyncController` + `DriveSync.kt`, `play-services-auth`, scope `drive.appdata`,
  no server): `huhulingo-sync.huhulingo` + one previous copy, synced on open/resume (>15 min), after study/background
  when dirty, and "Sync Now"; merges other phones. Drive sync always merges (never replace; an undo snapshot whenever
  the phone has any progress, `App.hasAnyProgress`: words, grammar, BCT, HSKK, Syllabus Map, rewards, Sharp Ear); a
  Drive backup this version cannot read or apply is never uploaded over (`cloud_unreadable`); dirty = `App.driveSig()`
  (`store.progressVer` + the `sy` marks), and progress made while an upload travels stays pending (`_gen`). The privacy policy, terms, listing (v2.0.5 text) and CHANGELOG `## v2.0.5`
  describe it. UI `ui/backup_sheet.dart` (texts in `app/speaking_i18n.dart`). **Within reach** (Josh, Dec 2026): a cloud in
  Home's capsule between 护 and Settings (`BkCloud`, `bkCloudLabel` in backup_sheet.dart; plain, + check = synced to
  Drive, + arrow = syncing; tap = `app.openBackupSheet`) and *Backup & Sync* as the first group of Settings
  (`bkCloudSub`: "5 min ago · email" while connected, else the last file backup). A quiet yellow dot on the cloud (no
  longer on the gear) when ≥30 words were practised and there's no backup in 30 days; `bkLastAt` counts the last Drive
  sync while connected. `bk_cloud_test` (screenshots `test/goldens/bk-*`).
- **Reminder** (Android): time and text from the goal sheet; quiet once practised that day or on a meditation day;
  re-armed after reboot/update/time change. **Widget**: realm, stage, today's practice, cultivation days, fed by
  `App.syncWidget` only when something changed.
  **Word widget (v1.4, Josh: memorising only, no quiz)**: `XueciWordWidget.kt` + `layout/widget_word_tall.xml`
  (2×3; from ~255 dp tall the example sentence) / `widget_word_wide.xml` (3×2, 4×2) / `widget_word_preview.xml`,
  chosen by size (`RemoteViews(Map<SizeF, …>)` on Android 12+, the widget's options before). Words of the realm's
  level (`App.widgetLevel`: 凡人 → HSK 1) come from `App.syncWords` (`wordsPayload`: `[u, h, syllables, tones, meaning,
  z, translation]`, written to `files/widget_words.json` only when level/lang/realm change, 1.5 s after Home settles).
  ‹ › = word in its unit (round), the small top arrows = unit; place per widget in SharedPreferences `wword`
  (`i<id>`, `l<id>`: a new level starts again). Hanzi = a bitmap in `serif-sc-900.ttf` (from flutter_assets), white
  ALPHA_8 tinted by `@color/ww_han`; look "Kertas" by day, "Malam" in dark mode (`values(-night)/colors.xml ww_*`);
  tone colours per syllable view (`setColorInt` day/night). A tap on the hanzi → `MainActivity` extra `xueci_word`
  → `Native.takeWord`/`openWord` → `App.openWidgetWord` (List at that level and unit, searching the hanzi).
- **Mandarin voice (v1.4)**: `askTts` (word_ui.dart) asks to open the phone's voice settings when the voice is
  missing: once at start (`note['tts0']`; a first start asks after its goal sheet) and at the first speaker tap of
  each app start (`ttsAskedRun`), a toast after that; Settings › Study has a Mandarin voice row (`Native.ttsNow`).
- **护法 donations** (Josh: no ads; honest, never guilt or urgency): the coin next to Settings on Home opens
  `donate.dart` (three tiers 一杯茶/一碗面/一桌宴 = Play one-time consumables `dukung_teh`/`dukung_makan`/`dukung_traktir`,
  prices from Play). Google Play Billing 8 in `Donate.kt` (method channel `donProducts`/`donBuy`; purchases are consumed at
  once, finished-earlier ones counted on the next open). Unlocks nothing; `xc_dn` = `n` donations + `r` realms already
  invited. After a passed breakthrough (not placement, not the make-up, not the gate) a quiet invitation once per realm
  (`DonateAsk`); donors get a 护法 seal in the Soul Sea. Off Google Play (GitHub APK) the sheet says donations need Play.
  Never an outside donation link in the app (Play payments policy).
- **Background sound removed** (Nov 2026). Keep pronunciation audio, HSKK prompts, and speaking-practice audio. Old ambience preferences are ignored.
- **The living layer** (`ui/qi.dart`, Josh, Nov 2026: alive but calm, "not over the top", **no lightning anywhere**):
  one clock `qiT` (one ticker in `QiField`, 30 fps, asleep 90 s after the last touch) drives 14 slow motes and thin
  mist behind every screen, `QiAura` around Home's orb (one breath per 6 s), `qiSweep` (a light ink wash on a screen change),
  `QiSmoke`, `QiSpin`. Answer animations stay inside the selected option. The tribulation's
  strike shows its sign softly (no bolt, no flash). Canvas only, in repaint boundaries. Still with light effects or "remove animations";
  `qiOn = false` in the measuring tests. `QI=1 flutter test --update-goldens test/qi_film_test.dart` films it into
  `test/qi/` (not committed).
- **Visual effects** setting: full (the default, Josh)/auto/low; auto steps down once if frames are slow (toast). Low = no blur, no glow.
- **First start**: a 3-step tour ending in the goal sheet; a new learner sees two ways in (start from zero / placement).
- **Easter egg**: seven taps on the wordmark → a seal stamps 天外有天 (封 before the gate, 开 after).
- Pronunciation uses the phone's TTS (zh-CN, rate 0.9); polyphonic characters are guessed by the engine. A missing
  voice opens a short install guide (`openTtsGuide`).
- **Speaking** (`app/speech.dart`): the app listens itself through `SpeechRecognizer` (`Listen.kt`, `Native.listenIn`,
  events `listenEv`: rms/partial; RECORD_AUDIO asked once, Josh Oct 2026: no Google pop-up); `RecognizerIntent`
  (`Native.listen`, its own window) only when the phone can't listen inside apps. Each target hanzi is aligned with what was heard: same hanzi or same syllable+tone
  (normal), any tone (easy), first guess only (hard); `spk` in `hsk16_ui`. A mic next to List sentences
  (`openSpeak`) and quiz type `u` (logged as `s`; the first try is the answer, later tries only show). Josh: one tap
  starts, a second stops, 15 s at most (`Listen.kt` restarts the recognizer at each pause and joins the pieces);
  `SpeakArea` (word_ui.dart) is shared: target, `ScoreRing` 0–100 (≤50 not yet, ≤75 getting there, ≤99 good, 100
  perfect), "you said", tap a hanzi to hear it. Quiz types show as line icons (`qtIcon`). v1.4: quiz type `u` is gone
  (HSKK replaces it); `listenIn(limitMs)` sets the limit per question (3 s–5 min) and tries `EXTRA_PREFER_OFFLINE`
  first, online again on an offline error before anything was heard.
- **HSKK (v1.4)**: `app/hskk.dart` (paper per level `hkPaper`, Dec 2026 after the new HSK speaking part: Dasar 8
  repeat × 10 s + 5 photos (`p`, one sentence each, 15 s; `#P` in 1-dasar.txt: `picture | model | keywords`) + 2
  questions; Menengah 2 retell + a story from three pictures (`g`, 2 min after 1 min to prepare; `#G`: `pic pic pic |
  model story | keywords`) + 2 questions; Lanjutan the same with 2.5 min stories; pictures = the paper's ink scenes;
  `hkOpen`: Dasar from HSK 1, Menengah HSK 4, Lanjutan HSK 5; `SpkBank`, `scoreTalk` = keywords (homophones count),
  length, characters per minute, band words; `SpkLog` walks every list in a fixed shuffle, practice from the start,
  mocks from the end), `ui/hskk.dart` (`HskkScreen`: level lens, practice path; `HkRunScreen`: intro → listen → prep →
  speak → result, live highlight while reading aloud), `ui/exam.dart` (Tests tab: **the only place for mock exams**: HSK
  simulation, HSKK simulation, realm tests, last results; alpha-64, Josh: under the title one `SegPill` Simulasi HSK · Simulasi HSKK · Terobosan (`_exTab`, kept while the app runs, not stored) switches one hero built on `_HeroFrame` (ring, paper parts as pastel tiles, minutes, one wide button): `_MockHero`, `_HskkHero` (last HSKK mock score, `hkPaper` parts), `_BreakHero` (way to 圆满, the strikes, `_StagePath`; Start when open, else "see what it needs" → realm sheet); then Kemajuanmu and the history. Ujian BCT: `_BctHero`, its progress and the rank card only; no Speak BCT or HSK simulation card there, no BCT practice card on the HSK side. `ujian_pill_test`). Scores are a guide, not an examiner's mark, and the screens
  say so. The tone check (pitch analysis of a repeat, `tone.dart` + `Rec.kt`) was removed in v1.5 (Josh: not useful, did
  not work on his phone); don't bring it back. `speech.dart` `hanDigits` turns digits the recognizer writes ("10") into
  hanzi (十) before marking. The HSK simulation is not a Quiz type: the Tests tab sets `app.mockMode` (not saved, off
  when leaving the Quiz screen).
- **BCT scoring honesty (2.1)** (Dec 2026; the synthetic-voice check in `asr-compare/HASIL.md` found 13.4 % of hard
  utterances falsely accepted with perfect text): `talk/honesty.dart` (part of nlu.dart) takes back `+` frames the
  words do not support, each by a named `HonestyRule` (askedNotDone, reasonDenied, undecided, admissionUnsaid,
  denialUnsaid, reasonForRefusal, hearsay, onTime, supposedOnly, topicTurnedDown, wordsNotMeant, deniedNotDone,
  refusalNotReason, choiceAsked, explainedAway, otherShopsSale, reportedOffer; `TalkNlu.honestyLog`); it never adds a
  frame. The model reads quotes out of the speaker's own words for every act but deny_fault/refuse. Practice tasks
  (`practiceAccepted`, `_practiceCommitments` in dialog.dart): a question across a comma, 没办法/无法, a plan given up
  (本来想…), a clause taken back (…现在不行了), a hedge or complaint about the detail (太长, 有点难, 还在核实, 没空), and
  the detail split from the action when something else is offered (只能, 最多) commit to nothing. Method: false accept =
  a hard utterance (tags negation/hypothetical/question/quote/offtopic) given a `+` frame the gold lacks, with the app
  model (`dart run tool/talk_eval.dart CORPUS model=../content/talk/model/talk_model.json [before] [falses] [gate]`);
  practice = `test/talk/practice_cases.dart` (every task × both details: model, polite, creative, hand-written right
  replies; wrong detail, refusal, question, hedge, echo, other task, off-topic, action/detail only, given up, boss's
  yes). Numbers (before → after): blind_final FA 13.4 → 4.0 % (27 → 8 of 201), blind_val 14.9 → 3.6 %, blind2 6.3 →
  5.2 %, blind3 6.0 → 4.0 %, blind4 0.7 → 0.7 %, dev 9.8 → 7.8 %; true positives unchanged in every corpus (blind_final
  tp 515, fn 96); practice FA 17.6 → 0 % (117 → 0 of 664), FR 0.8 → 0 % (2 → 0 of 247), creative replies all pass.
  The rules were tuned on blind_final and blind_val (no longer blind); blind2/3/4 and dev were not. `talk_honesty_test`.
- **Recognizer "ding"** (v1.5): `Listen.kt` mutes only the media stream (`Quiet`) while it listens and gives it back
  ~0.7 s after the end (a crash is repaired at the next start); ring/notification streams are left alone on purpose
  (they share the ringer on many phones). Unverified on Josh's phone until he tests an alpha.
- **Guided lesson (2.1)** (`app/lesson.dart` builder, `app/lesson/` data/marks/grade, `app/chapter_quiz.dart`,
  `ui/lesson.dart` route `lesson` + `ui/lesson/*.dart` one file per step; contract `docs/bab-hidup.md`): each HSK 1–6
  chapter is one lesson of nine steps 景 识 仿 法 演 写 用 验 结 (`LStep`), built from what the chapter has (dialogue 1 =
  `dailyId`, dialogue 2 = `talk2`, `pillarWords`, its grammar) plus an optional hand-written block
  (`content/lesson/<level>.txt` → `assets/data/lesson.json`, checked by `tool/make_lesson.py`, run from
  `make_assets.py`; no file = an empty one) and, at HSK 4–6, the reading in `assets/data/story.json` (read
  defensively). Open with `LessonNav.open(app, chapterId, revisit:)`. One main button per screen; steps without
  content (no new words, no pattern) are passed over. Every action is graded through `LM.answer` by `LessonGrader`
  (Good/Hard/Again set by the answer time, never Easy). Progress only in `note['sl']` {chapterId: {st, d, rv, sp, q,
  rq, try, ok}} and `note['sp']` {grammarId: [days]}, both in backups next to `sy` (merge: furthest step, best
  scores). A finished lesson opens the next chapter (`_pillars` rawDone) and plans the revisit 回 3 days later
  (Home's Today card swaps its meta line for "Kembali ke …"); the 好 seal only at the revisit (`LessonMarks.canSeal`:
  both quizzes ≥ 80 %, unaided speaking ≥ 70, ≥ 80 % core words level ≥ 7, words met new passed `f` and `s` on a later
  day, the pattern right on two days), else it comes back in 2 days. The chapter quiz (8 questions, revisit 5) uses
  only the chapter's words, lines and pattern plus due words; wrong options come from traps, `pair:` lines and
  `lm.similar`, never random level words; it is not the general Quiz tile. The old pillars stay below the lesson in
  the chapter sheet as *Latihan bebas*. The close shows the quiz per part (`ChapterQuiz.byPart`: sound, characters,
  words, pattern, story) and offers *Bab berikutnya* in the same screen; a lesson that cannot be built shows the
  empty state with a way to the free practice. `make_lesson.py`'s level check cuts a line so that the fewest pieces
  are above the level (四个人 = 四|个|人), skips the cast's names (also 晓露 alone) and `allow:` words;
  `make_fonts.py` reads `content/lesson` and `content/story` too, so re-run it (with fonts-src) once their cast names
  (刘, 娜) land. Tests: `lesson_test.dart`; screenshots `lesson_shots_test.dart` (`--update-goldens`). Defaults
  marked `PENDING-JOSH` in the code.

## Content checks (v2.1, bab-hidup p0)

- `python3 mobile/tool/check_content.py` (needs `jieba`; CI: `.github/workflows/content-check.yml`, PRs and non-main pushes only) checks: chapter dialogues use no word above their level unless `content/review/known_above.tsv` lists it (baseline; `--update-known` rewrites it, only when Josh approves new words), every chapter's grammar points fit its dialogues and the generated map is current, no duplicate talk titles per language, core words have 4 meanings, art manifest has a licence, and no sealed words in public content. Lesson/story blocks (`content/lesson/*.txt`, `content/story/h*.txt`) and `content/story/cast.txt` are checked leniently (fatal only with `--strict`).
- Grammar placement since v2.1 (`make_syllabus_core.place_said`): a point goes only to a chapter whose dialogue sentences use it (a matching gives each chapter one first); points no dialogue uses stay in the grammar book only. A chapter must have at least one point, or the generator stops. Edit dialogues, never the placement rule.
- Finished chapters stay finished: `syllabus_core_v2.g.dart` freezes the v2.0 maps (never edit it); `note['sy3']` runs once and adds every chapter that was done under them to `sy.dn`. Backups export `syv: 3`; restoring an older one (`syv` < 3) re-runs that step.
- `TermHelp` (`term_help.dart`): one-line explanations of Peta Bab, Pindah level and Selesai, each shown once; seen terms live in `note['tm']`.
- Cast: `content/story/cast.txt` (the learner is 你, cast `ni`, from the 你 profile in `app/me.dart` with tokens `{ME}` `{TA}` `{GUO}`; 王丹 is the close friend; roles `PENDING-JOSH`). Every cast hanzi must be in the font subset.
- Review mode for Josh (plan 5.5; `lib/app/review.dart`, `lib/ui/review_sheet.dart`, `test/review_test.dart`): About › tap the heading 7× within 1.5 s per tap (5× toggles the frame meter; going on to 7× toggles it back, so the meter ends as it was, and opens the review). Per level and chapter it lists the core words (4 meanings + example), both dialogues line by line (title, each turn's other-person line and model answer, closing), the grammar points, and the lesson block / story fields when `assets/data/lesson.json` / `story.json` exist (looked up in the asset manifest; absent = hidden). Each row: ✓ ok, ✎ ubah (note), ✗ buang, stored in `note['rv']` as `{"kind:id": [verdict 1–3, yyyymmdd, note?]}` (kinds `w` word id, `d` `<talkId>:<turn>:a|b` / `:t` / `:c`, `g` point id, `l`/`s` `<chapter>:<field>`; a word or point shared by chapters has one mark). "Salin hasil" / "Bagikan" export one text (`# huhu-review 1`, then `verdict⇥kind⇥id⇥date⇥note⇥text`). Apply it with `python3 mobile/tool/apply_review.py export.txt`: upserts `content/review/status.tsv` (kind kata/dialog/pola/pelajaran/cerita, id, status ok/ubah/buang, date, note; newest date wins) and prints the edits with the file to change; it never edits content. `Review.levelReviewed` / `reviewedLabel` (every row of every chapter of a level has a verdict) gate the "Diperiksa penerjemah Mandarin" line, shown nowhere yet.

## Pictures (art)

- Huhu's own "ink and seal" pictures, drawn in code: `python3 mobile/tool/make_art.py` writes the SVG sources to
  `content/art/{cast,scenes,words}/` with `manifest.tsv` and `LICENSES.tsv` (every row "karya sendiri"); `--check`
  (no `<text>`, no images or links, a licence per row), `--render` (cairosvg + Pillow: WebP, words 256 px, scenes
  720 px, into the git-ignored `mobile/android/art_pack/src/main/assets/art/` with `index.txt`), `--samples DIR`.
  The drawing lives in `mobile/tool/artlib/` (palette in `ink.py`, the fixed cast in `cast.py`, place templates in
  `places.py`, one scene per chapter in `scenes.py`, word pictures in `words_*.py`). A `spot:` line in a lesson
  file places a thing in its chapter's scene. Never third-party art, photos or AI image models; no text inside.
- Delivery mirrors the speech model: Play gets the on-demand pack `art_pack` (only with `XC_PLAY=1` and only when
  rendered), the APK outside Play carries the pictures in its assets. `ArtPack.kt` behind `artLocate`/`artRead`/
  `artFetch`; `lib/ui/art_img.dart` (`ArtStore`, `ArtImg`) loads, caches (20 MB) and fades in, and falls back to the
  hanzi (words) or nothing (scenes, people). Word pictures go on the card's back only (the front would give the
  meaning away) and in the peek. CI renders them next to the speech-model step and never fails on them.

## Android release build

- **R8 minification & resource shrinking** (`mobile/android/app/build.gradle.kts`, `mobile/android/gradle.properties`):
  release builds enable `isMinifyEnabled = true`, `isShrinkResources = true`, and `android.enableR8.fullMode=true`.
  All keep / suppress rules live in `mobile/android/app/proguard-rules.pro`:
  - `io.flutter.**`: Flutter Android embedding & plugin entrypoints (JNI + method channel `"xueci/native"`).
  - `-dontwarn com.google.android.play.core.{splitcompat,splitinstall,tasks}.**`: silences missing-class errors from
    Flutter's optional deferred-components embedding without adding a Play Core dependency.
  - `MainActivity`, `XueciWidget`, `XueciWordWidget`, `ReminderReceiver`: OS-instantiated manifest components.
  - `-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod` + `-keepclasseswithmembers` for
    `@android.webkit.JavascriptInterface`: keeps the anonymous `XcLegacy` bridge class and `done(String)` used by
    `assets/legacy.html` under R8 `fullMode`.
  - `com.android.billingclient.api.**`: Google Play Billing 8 client (`Donate.kt`; AAR also bundles consumer rules).
  - `com.k2fsa.sherpa.onnx.**` + `native <methods>`: JNI classes, constructors, fields, and native methods read by name
    from `libsherpa-onnx-jni.so` (`NeuralAsr.kt`).
  - Play Asset Delivery (`com.google.android.play:asset-delivery`, `AsrPack.kt`) ships its own consumer rules; no
    extra keep rule was added.
  - Play In-App Review (`com.google.android.play:review`, method `askReview` in `MainActivity`) ships its own consumer
    rules. Asked once ever, ~1.8 s after the first 好 seal at a chapter revisit (`_askReviewOnce` in `ui/lesson.dart`,
    `note['ar'] = 1`). No reward, no question first, nothing filtered: Play decides whether the sheet shows, and the app
    never learns what the person did (Josh, Dec 2026, marketing audit: ethical review asks only).
- **Reading R8 failures:** locally inspect `mobile/build/app/outputs/mapping/release/missing_rules.txt` after a failed
  release build; in CI check the `"Build signed APK"` step of `.github/workflows/build-apk.yml` or `build.txt` on branch
  `ci-out/main` (pushed by `.github/workflows/flutter.yml`).
- **Offline speech recognition (`mobile/tool/fetch_sherpa.py`, `AsrPack.kt`, `NeuralAsr.kt`, since v2.0.6):** downloads
  `sherpa-onnx-2.0.3.aar` (~50 MB) and `sherpa-onnx-streaming-zipformer-multi-zh-hans-int8-2023-12-13` (14,000-hour
  multi-domain Mandarin Zipformer2 int8, 72.8 MB raw — Apache-2.0; notices in `mobile/assets/legal/licenses.txt`).
  Bundled `vits-icefall-zh-aishell3` TTS was removed (robotic); TTS uses the phone's system voice (`SpeechEngine.kt`,
  offline-first `zh-CN`/`Hans`, then network system voice / `zh-TW`/`zh-SG` fallback, no forced startup download popup).
  `fetch_sherpa.py` writes the four model files (encoder, decoder, joiner, `tokens.txt`) as plain files into
  `mobile/android/asr_pack/src/main/assets/sherpa/asr/` (gitignored, never committed; cached in CI with
  `actions/cache` keyed on `hashFiles('mobile/tool/fetch_sherpa.py')`). No `.tar.xz`, no unpacking on the phone, no
  `org.tukaani:xz`. That one folder is used two ways:
  - **Play bundle (`XC_PLAY=1`):** `settings.gradle.kts` includes `:asr_pack` (`com.android.asset-pack`, pack
    `asr_pack`, delivery **on-demand**) and `app/build.gradle.kts` adds it to `assetPacks`. Play downloads it the first
    time a speaking screen opens (`AsrPack.fetch`, `com.google.android.play:asset-delivery:2.3.0`); progress goes to
    Dart as `asrEv` `{t: dl, v: %}` / `{t: wifi}` (Play's cellular / update question, `showConfirmationDialog`), and
    the model is read straight from `getPackLocation("asr_pack").assetsPath()/sherpa/asr/` (file paths, no copy).
    `build-apk.yml` / `play-test.yml` fail when the AAB lacks `asr_pack/assets/sherpa/asr/` or has it in `base/`.
  - **APK shared outside Play (no `XC_PLAY`, also debug):** the same folder is added as an extra `assets` source dir,
    so the APK stays one file that works offline; `NeuralAsr` loads it through the AssetManager (`assets/sherpa/asr/`,
    no copy on disk). `build-apk.yml` fails when the APK lacks it.
  - **Old copy:** builds before v2.0.6 unpacked `asr.tar.xz` into `noBackupFilesDir/sherpa/asr/` (~73 MB, plus a
    `.ready` stamp and the retired `sherpa/tts`). `AsrPack.cleanOldCopy` deletes the whole `noBackupFilesDir/sherpa/`
    on startup ("ready", off the main thread).
  - **When it loads:** never at app start. Speaking screens (`SpeakArea` in `word_ui.dart`, HSKK run, Bicara BCT,
    daily talk) call `app.prepareSpeech()` in `initState` (Dart `asrPrepare` → `NeuralAsr.prepare`: download if
    needed, then load on the file thread). `listenRaw` and the BCT `talkAudioSend` calls wait for it; the learner's
    stop (`Native.listenStop`) ends the wait. Notices: `spkPrepDl` (download %), `spkPrep` (only when loading takes
    over 0.7 s), `spkPrepWifi`, `spkPrepFail`. When there is no model (`none`) or it fails, Android `Listen` is used.
    `canListen` / `talkAudioSupported` answer true for a Play install whose pack is still a download away.
  - **One lock (v2.0.6 force-close fix):** `recognizerLock` guards getting, using and freeing the native recognizer.
    Every session/job takes a use (`acquire`, which loads if needed) and gives it back (`putBack`); `createStream`
    runs under the lock. `unloadRecognizer` (`onTrimMemory`) and `release` (`onDestroy`) never free it while a use is
    held (they mark `freeWhenIdle`; the last user frees it) and never take the lock on the main thread. A load
    failure sets `initFailed` for the run (then Android `Listen`).
  `modelType = ""` auto-detects `zipformer2`. The pre-v2.0.6 arm64-v8a APK was **114 MiB (119.2 MB)** with the xz pack;
  sizes after this change were not measured yet. `flutter.yml` keeps the APK out of `ci-out/<branch>` (GitHub 100 MB
  git file limit) and publishes it as a GitHub Release asset (`XueCiMandarin-alpha.apk`) on `main`.
- **Chapter dialogue voices (v2.1 "Bab Hidup", `mobile/tool/make_voice.py`, `VoicePack.kt`, `lib/app/voice_pack.dart`):**
  Kokoro v1.1-zh clips ("versi 2", Josh 11 Dec 2026) for every line of the HSK 1–6 chapter dialogues (`h1-01`…`h6-40`
  in `content/speak/daily_talk.json`; BCT `ba-`/`bb-` keep TTS): `<talkId>-<turn>-zh[-<variant>].webm` for the other
  person's lines and `<talkId>-<turn>-re<k>.webm` for their answer to the learner's k-th role-play pick (`pick` lines);
  你's own lines (`ex`) get no clip since voice-pack-v2 (phone TTS or the learner's own recording); turn 4 = the
  closing line; a `{slot}` line has one clip per variant, `DailySession.variantIx`), Opus mono 24 kbps WebM. Who speaks:
  `content/story/voices.tsv` (PENDING-JOSH; `make_voice.py --map` rules, `--check` and `test/voice_pack_test.dart`
  check it): a friend, classmate, flatmate or the manager is that cast member; a stranger (doctor, clerk, landlord…)
  is an unnamed role `role:<hanzi>:<m|f>` with a voice outside the cast (`make_voice.py ROLE_VOICES`), shown by its
  hanzi and no picture (`castLabel`/`roleName`, lesson.json `talks`, `Lesson.talkWhoFor`). Clips are **not in git**: made with `make_voice.py --gen` (sherpa-onnx, read back by the zipformer, see
  its docstring), packed by `--zip` as `voice-pack-v5.zip` (v3: each dialogue in the voice of the person its chapter shows), which Josh uploads as a release asset; CI
  (`tool/fetch_voice_pack.sh`, never fails) unpacks it into `mobile/android/voice_pack/src/main/assets/voice/`
  (gitignored). Play (`XC_PLAY=1` and the clips there): on-demand pack `:voice_pack`, fetched quietly on an unmetered
  network when a dialogue screen first asks (`voiceIndex`); APK: in its own assets (`noCompress` webm, MediaPlayer
  by fd). Dart: `VoicePack.instance.has/play/stop` (+ `variant`, `slow` = time-stretch, never pitch); `play` → false
  means speak with TTS. `Spk(text, voice: VoiceLine(...))` does that fallback; daily talk passes its lines (a line
  with an adaptive bridge in front stays TTS). Licence: `content/story/VOICE-LICENSE.md`, `assets/legal/licenses.txt`.
- **ABI splits & native libs (`XC_ABIS`, `packaging.jniLibs.excludes` in `build.gradle.kts`):** sideload/alpha APKs build
  `arm64-v8a` only (`XC_ABIS=arm64-v8a`); Play AABs build `arm64-v8a,armeabi-v7a` (before v2.0.6: estimated ~105 MB 2-ABI
  AAB, ~89 MB per-device Play download; since v2.0.6 the speech model is an on-demand pack outside that download, new
  sizes not measured yet). Because Flutter's Gradle plugin injects its default ABIs (`armeabi-v7a`, `arm64-v8a`,
  `x86_64`) into `ndk.abiFilters`, `build.gradle.kts` also enforces `packaging.jniLibs.excludes` for every ABI outside
  `targetAbis` and excludes unused `libsherpa-onnx-c-api.so` and `libsherpa-onnx-cxx-api.so` (`libsherpa-onnx-jni.so`
  only needs `libonnxruntime.so` + Android system libs, verified by `readelf -d` in `flutter.yml`).
- **Speech & ASR source order (`MainActivity.kt`):** TTS uses phone system `SpeechEngine` directly (no bundled robotic
  TTS); ASR runs bundled offline `NeuralAsr` first on-device (with DC-blocking, soft gain normalization, silence padding,
  and dual hotword/raw decoding for Bicara BCT), falling back to Android `Listen` (`SpeechRecognizer`) only if needed.

## CI

- **Work happens on `main`** (only branch). `.github/workflows/flutter.yml` (every push): assets → analyze → tests → APK;
  its output (summary, logs, screenshots, `xueci-dev.apk`) goes to branch `ci-out/main`
  (`git fetch origin "+refs/heads/ci-out/main:refs/remotes/origin/ci-out/main"`). When everything passes, the APK is
  published as pre-release **`v1.0-alpha-N`** (N = highest + 1 and at least 73: alpha-1…72 were deleted on 8 Dec 2026, versionName 1.0.0-alpha.N, `XueCiMandarin-alpha.apk`,
  never latest; the first was plain `v1.0-alpha`). `[no alpha]` in a commit message = checks only (assets, analyze,
  tests), no APK and no alpha: use it for code changes. `[skip ci]` = nothing runs, not even the tests: only for
  changes outside the app code (docs, store text). All workflows pin Flutter **3.47.7**, the same as the cloud SDK.
- `.github/workflows/build-apk.yml`: the official release, triggered manually or with an explicitly authorized `[release final X.Y]` commit on main (APK + Play bundle,
  release `vX.Y`, notes from `CHANGELOG.md`; since v1.4 the release carries the APK only: the Play bundle is
  encrypted for `.github/aab-public.pem` (AES-256 + RSA-OAEP key), cut into 90 MB parts `XueCiMandarin.aab.enc.00`, `.01`… (GitHub's 100 MB file limit; `cat` them in order before `openssl enc -d`) and force-pushed alone to branch `aab-out`; the
  session that made the key pair decrypts it and sends it to Josh in chat (a new session: new key pair, commit the
  new public key); refuses an existing tag; inputs `version` + `replace` rebuild a release in
  place, moving its tag, only when Josh asks: v1.0 was rebuilt this way before it reached Play).
- `.github/workflows/play-test.yml` (by hand): a Play bundle for internal/closed testing, upload key only (fails
  without it), `1.0.0-beta.N`, versionCode 1500 + run, artifact only (nothing published on GitHub).
- `.github/workflows/flutter-sdk.yml` (by hand): the `dev-flutter-sdk` pre-release for Claude's cloud sessions; delete
  it after the first release when Josh agrees.
- From Claude's cloud sessions the GitHub proxy refuses deleting releases, tags and branches and API writes to releases
  (HTTP 403), and GraphQL; let CI do it (a one-off workflow on a throwaway branch, only when Josh asks). CI artifact zips
  can't be downloaded here; release assets and branches can.
