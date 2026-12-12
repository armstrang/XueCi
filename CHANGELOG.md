# Changelog

Regular changes to main produce alpha test builds. An explicitly authorized final release publishes the signed APK to GitHub and prepares a Play-signed bundle.

## Unreleased

Carry this into the next version's section, then remove this heading.

- If you installed Huhu Chinese from the APK on GitHub: this version is signed with a new key, so it cannot install over the app you have. Save a backup file first (Backup & Sync), uninstall the old app, install this one and open your backup. You only need to do this once. The app from Google Play updates as usual.

## v2.0.7

- Smoother practice for long-time learners: saving an answer no longer rewrites your whole history each time, so the next card moves in without a stutter. Your saved progress stays exactly the same.
- The app opens a little faster: your answer history and the interface texts are read in the background while the word list loads.
- Less memory: the offline speech model is set aside about a minute and a half after you last spoke, so it no longer stays in memory while you work on cards or lists. The next speaking screen loads it again.
- Kinder to your battery: the smoothest screen refresh is used while you touch the screen and for a moment after, and the phone picks its own rate on a still screen.
- A smaller download: badges and question pictures take less than half the space with exactly the same look, and the APK shared outside Google Play is about 30 MB smaller to download.

## v2.0.6

- Every chapter now practises only the grammar patterns that its own conversations really use, and each conversation was checked so every chapter has at least one. Patterns no conversation uses yet stay in the grammar book. Chapters you already finished stay finished.
- Clearer names: the map is now the Chapter Map, the level test is Change level, and a finished chapter says Done. Each name is explained once, in one line, the first time you see it.
- You are the main character: set up 你 with he or she, an optional Chinese name, your home country and one of four ink looks. The chapter stories follow you from student to intern to your first job, and Wang Dan is now your close friend. A few conversations got clearer titles.
- In HSK 1 role-plays you can pick between two or three right answers, and the other person answers the one you chose.
- Record your own lines in a role-play and play the whole conversation back with your voice in it. Recordings stay on your phone and can be deleted from your profile.
- A hidden review mode lets a Mandarin translator check every chapter line by line (words, conversations, patterns) and send the results back as one text.
- A guided lesson for every HSK 1–6 chapter: nine short steps from the scene to a chapter quiz, one button at a time, picking up where you left off. Come back a few days later to earn the chapter's 好 seal. The old practice stays below as free practice.
- Pictures: Huhu's own drawings for about 300 words (on the back of word cards and in the word peek), a scene for every chapter, and the cast. Google Play fetches them once as a small extra download; the APK outside Play carries them inside. Without them the app shows the hanzi as before.
- Chapter dialogues get their own voices: each character in the story speaks with one steady, natural voice, downloaded once as a separate pack. Until it is there, the phone's voice reads them as before.
- Graded readings: every HSK 4–6 chapter has a short story with the familiar characters, pinyin, a translation and three comprehension questions, each bringing new words of its level. It is part of the guided lesson.
- Sharp Ear has two new modes: Tone Pairs (hear a two-syllable word, pick its tones from the 20 pairs, then say it; your weak pairs come back first) and Dictation (hear a line from a chapter's dialogue, then type its pinyin or put its hanzi in order, marked syllable by syllable).
- BCT speaking practice scores more honestly: a question, a refusal, a plan given up, a hedge or someone else's words no longer count as the right answer, while right answers, also your own wording, still pass.
- Every chapter was checked line by line: each line is said by the person the chapter shows, strangers such as a doctor or a clerk keep their own voices, the story stays the same from HSK 1 to HSK 6, and in Thai every speaker uses the polite words that fit their gender and yours.
- About → Licences now credits the voice model used for the chapter dialogues.
- A lighter install from Google Play: the offline speech model is no longer part of the app download. Google Play fetches it once, the first time you open a speaking screen, and shows how far it is. Until then, and if it can't be fetched, the phone's own recognizer listens.
- The model is now read straight from where it is kept, so it no longer takes a second copy on your phone. The copy older versions unpacked (about 73 MB) is removed after the update.
- Fewer crashes around speaking practice: the speech model now loads only when a speaking screen opens, not when the app starts, and it is never freed while it is still listening or checking a recording.
- The APK shared outside Google Play stays one file with the speech model inside, so it still works fully offline.

## v2.0.5

- A new name: Huhulingo is now **Huhu Chinese**. Huhu the tiger cub and the icon stay, and your progress, backups and settings carry over as they are. Backup files keep the `.huhulingo` ending, so older backups still open.
- Back up to a file: save your progress as a `.huhulingo` file, share it, or open one straight from Files or a chat app. The file now carries your full answer history and your place on the Syllabus Map, so your charts, look backs, finished chapters and the memory model move with you.
- Restore without losing anything: Merge Progress combines this phone with the backup (the newest review of each word wins, study days and rewards add up, a realm never goes down), or Full Replace swaps everything. One tap undoes the last restore. Older backup codes still work.
- Free Google Drive sync, off until you turn it on: your backup goes to a hidden app folder in your own Google Drive, never to a Huhulingo server. It syncs when you open the app, after you study, or when you tap Sync Now, and merges progress from your other phones.
- Backup is one tap away: a cloud at the top of Home shows whether you are synced and opens Backup, and Backup & Sync is now the first section of Settings.
- A path to follow: the Syllabus Map leads from Stage 0 through HSK 1–6 in chapters, and through BCT A and B in modules. Each level is drawn as a hand scroll that unrolls one landscape through the four seasons. Each chapter stands at a place that fits its topic, a finished chapter gets a red seal, and a culture note closes each season.
- Every chapter teaches what its own conversation says: its core words, the grammar patterns its sentences use, a short note on a mistake speakers of your language often make, and the conversation itself as the chapter's mission. A chapter is sealed when most of its core words are strong, every pattern has been practised and the conversation has been played to the end.
- From HSK 3, every chapter has two conversations: the second is another person and another moment of the same topic (a pharmacy, a delayed flight, a shop lease, a job interview, a counsellor and many more). Together they cover far more of each level's words, and the chapter's mission asks for both. A chapter you had already finished stays sealed.
- BCT modules work the same way, each with a business conversation of its own, from a first day at work to closing a deal.
- Home's Today card is now the chapter card: the chapter you are on, its three pillars, and one Start for its words and today's reviews. The full map is one tap away.
- Know a chapter already? A short test lets you skip it, and the progress you already have counts toward the chapters.

## v2.0

Version 2.0: a new name, a new look and much of the app rebuilt since v1.15.

- XueCi Mandarin is now **Huhulingo**. Its mascot is Huhu, a tiger cub with 王 on its forehead, and the new icon shows Huhu in a cream moon on seal red. The opening now shows the name with a red 学词 seal, and your progress, backups and settings carry on unchanged.
- Rewards: a new Collection page (from the Soul Sea) with medals, each one Huhu in a different costume, titles you can wear, five rare streak treasures and a seal for every unit whose words are all solid. Each reward carries a classical Chinese line with its meaning. Rewards are earned by practice only: nothing is drawn by luck or bought.
- A thank-you for donors: the Collection has a 护法 part with one badge and four titles (Pelindung Ajaran, Penyelamat Sekte, Penyelamat Manusia, Penjaga Jalan). Before a donation they show as silhouettes with their names; any donation opens all five. They are for display only and are not counted with the rewards from practice.
- The Soul Sea's word mastery and Path of Cultivation are one compact card: the realms, the stage and its bars, what comes next, and the level's new, growing and solid words.
- Share a look back: each weekly, monthly or yearly look back can be shared as a picture (days, solid words, accuracy, the best simulation, rewards and your realm).
- A date for the real BCT exam: set BCT (A) or (B) and its date in BCT Tests, see the countdown there, and tell the app how it went afterwards. A pass counts for 金榜.
- Streak charms: every 30 days of streak give a charm (two at most); a missed day that would end the streak uses one.
- Look back: on Monday a short look at last week (days, words, accuracy, simulations, rewards and what to do next), on the 1st the month, in January the year. All of them stay in the Soul Sea.
- Sharp Ear: a listening practice for words that sound alike (tones, zh/z, an/ang and more), taken from your own mix-ups and from each level's list. Open it from the quiz settings.
- An exam goal now counts down on the Today card (green on time, red behind), and after the exam date the app asks how it went.
- A kind of question that stays weak in your simulations now adds up to six questions of that kind to the daily session, with the evidence shown in the realm guidance.
- The Soul Sea is simpler: the guidance, trial, days, rest and history cards are gone, and the three journey numbers sit in one short row.
- HSK simulations now follow the new HSK 3.0 paper at every level, from a written question bank: the real parts, counts and minutes per section, questions grouped by page as printed, two voices in the dialogues, pictures drawn in the app's ink style, and pinyin over the Chinese at HSK 1–2.
- New question types: hear a sentence and pick its picture, match dialogues and sentences to pictures, word banks, complete a passage with sentences, put sentences in order, build a sentence from pieces, and essays with words to use and a model to compare.
- At the end, every question is reviewed with the script and its translation.
- The paper looks like the computer-based test: an answer sheet to jump to any question, a star to mark questions to come back to, and the passage and its questions side by side with a handle to resize them.
- Five complete papers for every level, so a new simulation rarely repeats what you saw last time.
- On a tablet held sideways, reading passages sit beside their questions. The answer sheet fills the screen, and large text no longer squeezes the buttons.
- The BCT mock exams now follow the official BCT (A) and BCT (B) papers: picture true/false, forms, emails, text messages, shop pages, timetables, charts, matching four texts, a chart report and a reply to a complaint letter. Three papers for each, scored per part out of 300, with no pass mark, as on the real test.
- HSKK: Dasar gains the photo part, and Menengah and Lanjutan the story told from three pictures.
- Listening in the simulations plays cleanly: a page's recording is played as one piece, so lines no longer cut each other off, and the man and the woman speak with two different voices when the phone has them.
- Flight, train, room and phone numbers are read digit by digit, as a Chinese speaker says them.
- Fairer questions in every simulation. The choices are alike in kind and length, so the longest one no longer gives the answer away. At HSK 4–6 and BCT (B) the right answer is said in other words, and the wrong ones often come from what you hear or read. HSK 5–6 reading passages are longer, as on the real test. Each gap has exactly one right word, no question repeats between papers, and HSK 1 picture questions show pictures that belong to the question.
- Simulation recordings now use your phone's Mandarin voice as it is, so they sound as natural as everywhere else in the app. The man speaks with a second voice only when the phone has one just as clear, and Settings lets you pick his voice or use one voice for both.
- In matching parts, a picture, word or sentence answers only one number: choosing it for another number moves it there.
- Replays follow the real exam in a full simulation (HSK 1–3 twice, HSK 4–6 once). A short simulation is more forgiving: replay freely at HSK 1–3, three times at HSK 4, twice at HSK 5.

## v1.15

- A new look: ink and paper on a painted sky that follows the time of day, with new themes (morning, dusk, night, jade).
- Pages open out of the button you tap and close back into it, smoothly on 60 Hz and 120 Hz screens.
- Gentler haptics with one clear feel per action; Settings › Vibration: full, soft or off.
- HSKK mock tests follow the real paper part by part.
- Tests page: pick HSK simulation, HSKK simulation or breakthrough from one switch.
- Smoother scrolling, and the word orb spins easily under your finger.

## v1.14

- Daily Conversation: 120 everyday scenes for HSK 1–6, spoken turn by turn with an on-device coach.
- Speaking practice works offline: the app's own Mandarin speech recognizer runs on the phone, with the phone's recognizer as a fallback. Shadowing for grammar and BCT, and more Speak BCT client situations.
- Hanzi writing practice in a 田字格 grid with stroke order.
- Soul Sea statistics with interactive charts, and a streak widget for the home screen.
- A newer memory engine (FSRS-6); earlier progress carries over.
- Faster start, smoother scrolling on 120 Hz screens, and a lighter grammar list.

## v1.13.2

- Redesigned the Speak BCT level picker and recording controls. Choose an alternative transcript when your device offers one, and open a dedicated results page.
- Improved study layouts, review statistics, and contrast, and fixed answer effects highlighting the wrong option.
- Removed ambient background audio and its setting. Pronunciation, listening exercises, and voice practice audio remain available.

## v1.13.1

- Improve the contrast of Study tab labels and HSK test markers. Includes the BCT study and conversation changes in v1.13 below.

## v1.13

**Business Mandarin study and conversation practice**

- BCT A and B have full-page vocabulary lists, category filters, and a seven-day review schedule.
- BCT cards show Hanzi first. Some confident answers get a meaning or tone check, and missed words come back during the session.
- Speak BCT lets you replay or record again and inspect the transcript before sending. Each submitted transcript gets a score out of ten, and the client continues without repeating the same line.
- The final conversation report gives a total score and vocabulary feedback. BCT A offers hints during speaking practice, while BCT B uses Hanzi.

## v1.12

**Every grammar pattern now says when to use it, and BCT gets its own study path.**

- **When to use it.** Every pattern in the Grammar book has a short note under its formula: the situation, how it
  sounds (polite, written, casual, annoyed…) and the one thing to watch out for. In Indonesian, English, Thai and
  Vietnamese.
- **Study tab.** The first tab is now called Study and has a small HSK | BCT switch at the top of Home. BCT has its
  own page with a word list, cards and a quiz, for BCT A and BCT B. It is extra practice: it never changes your realm
  or your daily plan. Your progress on these words is kept on the phone and is part of the backup code.
- **BCT A words.** 579 new business words for BCT A (greetings, time and money, office, phone and email, meetings,
  shopping, restaurants, travel, banking, orders and delivery, production, useful phrases), each with pinyin and the
  meaning in four languages. BCT B grows from 351 to 4,000 words: strategy and management, accounting and tax, banking and finance,
  import and export, logistics, contracts and law, marketing and sales, HR, manufacturing and quality, IT and
  e-commerce, real estate, meetings and letters, the economy, idioms and formal written Chinese, with pinyin and the
  meaning in four languages. The app fonts got 35 more characters for them.
- **HSK | BCT switch.** The switch on Home now changes the whole app. In BCT mode the study tab shows business words,
  and the HSKK tab melts away like a drop of water joining the others while Tests stays. Switch back and everything
  returns. Your choice is remembered.
- **BCT rank.** BCT has its own ladder: 实习, 职员, 主管, 经理 and 董事, based on the business words you hold and your
  BCT practice and mock results. It has its own statistics page, separate from your HSK realm.
- **Example sentences for all BCT words.** Each of the 4,579 BCT words now has a short example sentence with pinyin
  and a translation in four languages, on the card and in the word list.
- **Tests tab.** The page is only for exams now. Simulasi HSK starts with a page where you choose HSK 1–6 (your level
  is marked), the confusing "Unit" button is gone there, BCT A and B practice are one card where you choose A or B,
  and the business word list moved to the BCT page.

## v1.8

**Grammar in four books, in the order you learn it.**

- Four buttons on the Grammar page: HSK 3.0, HSK 2.0, BCT (Chinese for work, levels A and B) and YCT (the test for
  children and teens). A pattern found in several books shows in each of them, with its level there, and your
  progress on it is shared. HSK 2.0, BCT and YCT are put together after their syllabuses, not copied from an
  official list.
- The patterns of a level now follow the order you learn them in: sentence basics, numbers and time, 了 过 着,
  adverbs, comparing, verbs and complements, prepositions, special patterns like 把 and 被, joining sentences, then
  tone and expressions.
- 37 new patterns, among them 一边……一边, 刚……就, 直到……才, 每当……就, 不得不, 事实上, 说实话, 特别是, 通过, 难以,
  把……当作, 对于……而言, 针对, 与其……不如 and business patterns like 请您/麻烦您, 由……负责, 如有……请, 截至 and
  以……为准.
- Every formula was checked against its examples: the colours of each part now match the words in the sentence, a
  few formulas were corrected, and examples where the grammar word only hid inside another word (及 in 涉及) were
  replaced. Practice no longer uses such sentences either.
- About 2,350 new example sentences, five for every pattern of HSK 1–6, BCT and YCT. Each one is a real situation:
  two from daily life, one from study and one from work (polite, with 您 and 请), and a fifth that fits the book
  (school life for YCT, office life for BCT). Every part of the formula is marked in the sentence, with the Indonesian,
  English, Thai and Vietnamese translation, and a small label shows which situation it is.
- New in the Tests tab: **BCT A and BCT B practice**. Each is a paper in
  the style of the Business Chinese Test, built fresh each time from our own work sentences (meetings, calls, email,
  guests, meals, payment, trips, orders): listening, reading and sentence building, each section timed, scored out of
  100 with 60 as the pass mark, every question reviewed, and advice at the end. Full, short (a third), or one section
  only. It is practice in that style, not official questions, and says so. Answers are not written into your word
  memory. The banks hold 300 sentences for A and 800 for B.
- A **business word list** for BCT B in the Tests tab: 465 work words with pinyin and a meaning in your study language,
  grouped by topic, with search.
- The BCT book now speaks work: each of its 225 patterns has three more office examples (email, meetings, calls,
  deliveries, payment, business trips), and the BCT book shows only those. HSK and YCT books are unchanged.
- Mixed practice changes from round to round: mostly patterns that are fading, a few new ones and one or two strong
  ones, with sentences you haven't seen lately.
- Going back from a pattern to the list keeps your place instead of jumping to the top.

## v1.7

**A friendlier Grammar page.**

- Every grammar point now has a title in your own language, on the list and on the point page, so you know what you
  are opening.
- The formula shows what each part is (subject, verb, noun…) with its meaning and pinyin, in colours that match the
  example sentences. This works for every level, HSK 1–6.
- Every point has at least three examples. Each one is written word by word, with pinyin and meaning under each word
  and the full translation below, in Indonesian, English, Thai and Vietnamese.
- Short warnings where learners often slip, and the Practise button now sits above the examples.

## v1.6

**A grammar book, a much stricter placement test, and a red seal.**

- New Grammar page (语法) on the HSK tab, beside List, Cards and Quiz: the grammar points of HSK 1–6 after the
  official HSK 3.0 syllabus, grouped by kind. Each point has its formula, a short explanation in your language and
  examples you can listen to, mostly the app's own sentences with the grammar word marked.
- Practise any point: fill the gap with the right grammar word, or put the sentence's pieces in order. Answers are
  checked at once, and each point remembers how well you hold it (strong, growing, due again). "Mixed practice" takes
  the points of a level that need it most. Your grammar progress is part of the backup code.
- The placement test is now a real exam: 60 timed questions, no level labels, and "Don't know" or running out of time
  counts as wrong. From HSK 4 it asks you to type pinyin, pick the meaning of what you hear and build sentences; HSK 5–6
  want the pinyin and the meaning both right. Passing a level needs clearly more right answers than before, so a
  learner between HSK 4 and 5 no longer lands at the top.
- The tribulation has a new strike, 语: five sentences to put in order.
- Tests prefer sentences that show the level's grammar. The HSK simulation's advice names the grammar points behind
  the sentences you missed, and the realm guidance points to grammar that isn't strong yet.
- Sentence building cuts sentences better: names, numbers with their measure words and place words stay whole, and
  commas come with their piece.
- The Soul Sea button is now a red seal with your realm's name written top to bottom. It stamps again when you reach
  a new realm and has a thin gold line while the Soul Sea is open.

## v1.5

**A calmer speaking practice, one place for exams, and a black hole.**

- The tone check is gone. It didn't help enough, so it was removed along with its recording.
- Numbers heard as digits (10) now count as the hanzi you said (十), so a right answer is no longer marked wrong.
- The microphone's "ding" is muted while you speak and the media volume comes back right after.
- Mock exams are in one place, the Tests tab (HSK simulation and HSKK simulation, with your latest results).
  They are no longer a Quiz type or a card on the HSKK tab. Names are the same everywhere.
- The Soul Sea button is now a small black hole seen from the front, in cosmic colours: thick soft clouds of pink, lavender, violet and mint winding in towards a black core, thin streaks of light between them and a glowing ring that breathes. It turns once in about eight seconds and the clouds drift slowly inwards (still with light effects).
- The HSKK mock result shows what you said once, with missed hanzi marked; the triangle chart is gone.
- Home: "Today's Trial" has its name instead of 试, the goal line looks like a button, and the four stage bars
  of your realm now show your progress (they were never drawn).
- The Pinyin switch under a text is a clear pill.

## v1.4

**Speaking practice for the HSKK, a word widget, and a new tab bar.**

- The tab bar now has three tabs, HSK, HSKK and Tests, plus a round Soul Sea button beside them. List, Cards and Quiz
  are on the HSK tab, under today's plan.
- New HSKK tab with three levels: Basic (opens at HSK 1–3), Intermediate (at HSK 4) and Advanced (from HSK 5).
  You practise along the parts of the real test: listen and repeat, or listen and retell; read a text aloud; answer
  a question in your own words. While you read, every word lights up as you say it. Hundreds of sentences, texts and
  questions written for each level's own vocabulary, so the questions don't repeat.
- Tone check: after you repeat a sentence, the app can show the pitch of each syllable next to the right tone. It
  works on the phone, and the recording is dropped right away.
- HSKK mock test for each level, timed like the real one, with a score per part, everything you said and advice on
  what to practise next. The picture part of the real test is replaced by reading aloud.
- New Tests tab: the HSK simulation, the HSKK mock test and the realm tests in one place.
- Listening now asks the phone to work offline first and lasts as long as each question needs, not 15 seconds.
- The speaking quiz type is gone (HSKK replaces it). The microphone next to sentences in the List stays.
- Scores come from your phone's speech recognizer: a guide, not an examiner's mark.
- New home-screen widget for memorising: one word at a time from your realm's HSK level, with the hanzi, pinyin in
  tone colours and the meaning (the example sentence too when the widget is tall). Arrows move between words and
  units, and your place is kept. Paper look by day, night look in dark mode. Tap the hanzi to open the word in the
  List. Resize it to 2×3, 2×4, 3×2 or 4×2.
- If your phone has no Mandarin voice, the app now asks once whether to open the voice settings (at the start, and
  at the first speaker tap after each start). Settings has a Mandarin voice row too.

## v1.3

**Nature instead of music.**

- Music was still tiring to listen to while studying. Now each realm has a place instead: soft wind in the grass, a
  bamboo grove, a small stream, fine rain on a temple roof, a far waterfall, thin mountain wind, steady rain, and a
  clear morning in the mountains. No tune to follow, nothing sharp, very quiet.
- Still in Settings › Background sound: Off, Soft, Medium or Loud.

## v1.2

**The music, made again: gentler on the ear.**

- The first music could be tiring to listen to. Every piece is new, after the calm music of the guqin and the xiao:
  one low, warm plucked zither and one low, breathy flute, never more than two voices, no beat, long silences
  between the phrases, nothing sharp or high, no bells, no glass, no big echo.
- Each piece is now 2 minutes 40 seconds long, so it no longer feels like a loop.
- Quieter: Soft, Medium and Loud are all lower than before. Off is still in Settings › Background music.

## v1.1

**Calm music for each realm, and a quiet living background.**

### Music
- Each realm has its own quiet piece, played on recorded instruments: a zither, a bamboo-like flute, bells, a soft
  gong and low strings. One short theme belongs to you; at each realm it goes a little further, and only at the top
  does it come home. Very slow, no drums, no build-ups: music to sit with, not to rush.
- On and soft by default. Settings › Background music: Off, Soft, Medium or Loud.
- The music steps back while a word is spoken, is silent while the app listens to you and during the HSK mock exam,
  and stays out of the way when another app is already playing music.

### A living background
- Slow motes of light and a thin mist drift behind every screen; your realm's orb breathes, one calm breath every six
  seconds.
- A right answer opens a soft golden glow; a wrong one leaves a thin ripple, like a drop on still water. Screens change
  with a light wash of ink.
- The tribulation no longer flashes lightning: each strike's sign rises softly and fades.
- With light visual effects, or with animations turned off on your phone, everything stands still.

## v1.0

**XueCi starts again at 1.0 as a native app (Flutter) instead of a web page inside the app: the same app and the
same progress, every screen drawn natively, with a new look that is easier to read.**

### Your progress comes with you
- Install it over the previous version (up to 1.17) as usual. On the first start the app moves
  everything by itself: word progress, memory model, goal, realm and its history, tests, mock exams, meditation
  days, reminder, theme and language.
- To be extra safe, make a backup code in the previous version first (Settings › Backup › Back up) and keep it
  somewhere. Its codes restore in this version, and this version's codes work the same way.

### Speaking practice
- A microphone next to each example sentence in the List, and a new quiz type, Speak: say the word or sentence and
  every hanzi turns green (right) or red (missed), with what the phone heard. Try again as often as you like.
- Tap the mic to start and tap again to stop (15 seconds at most; a ring counts down). You get a score from 0 to
  100 (Not yet, Getting there, Good, Perfect!), what you said, and each hanzi in green or red; tap a red one to
  hear it. The app listens itself, with no pop-up window. The mic breathes with
  your voice and shows what it hears as you speak. It asks once for the microphone; nothing is recorded or kept,
  only the recognized text is used. Strictness in Settings: Easy (tones may slip), Normal, Hard (only the phone's
  first guess).
- No Mandarin voice for the speaker yet? A short guide shows how to install one.

### A new icon
- Simpler: just 词, drawn as one clean line on seal red. With the phone in dark mode it turns night and gold (if
  your launcher follows the theme), and Android 13's themed icons show 词 alone in your wallpaper's colours.

### A new opening
- The app opens on its own background (no icon): a drop of gold ink, XueCi writing itself in letter by letter over
  a gold line, and Home rising in as the wordmark moves into its corner, in under two seconds. Tap to skip it. It
  plays only when the app starts fresh, follows your theme (light or dark), and is a short fade when the phone is
  set to remove animations.

### Cleaner, calmer screens
- Large titles with the level, unit and quiz type (as an icon) in glass pills under them; a tab bar with a name under every icon.
- Home: a small realm orb beside the realm's name and stages, then one big Today card with a single Start button,
  then word mastery.
- Quiz: the question alone in its card, the answers below where the thumb is (rows, or a 2×2 grid for hanzi and
  tones), a tick or cross on the answer and a light buzz, then one big Next.
- Cards: a bigger card and hanzi, bigger buttons. Swipe the card right for "I know it", left for "Don't know"; it
  tilts with your finger and springs back if you let go early. Sheets can be pulled down to close.
- Scroll a screen and its title moves into a small frosted bar at the top.
- Easier reading: bigger notes and explanations, long paragraphs aligned left, the breakthrough's strikes as clear
  rows with their score, the stats' bands in an even grid, and labels that never get cut off with large text (a
  shorter form appears instead). With visual effects on Low, sheets and bars are solid so nothing shows through.
- A tick or cross now springs onto the answer, with a light buzz when you were right; the Home percentage counts up
  as the app opens.
- Word mastery on Home is one calm line; tap it for the HSK lens and the counts.
- Tablets: Home sits in a centred column (upright) or two columns (landscape), with the HSK lens and the counts open.

### New look
- Glass all through: panels of soft milky glass that let a slow aurora of colour (your level's colour with warm
  and cool light) show through, a gentle glow along their edges and a bright rim where the light falls on them.
  The header buttons, the tab bar, menus and sheets are frosted glass over the page; the chosen tab, level and
  setting sit under a clear glass lens.
- Settings are grouped into one glass panel per section, like the phone's own settings; the realm guidance, the
  numbers on Stats and the answers in Quiz are glass inside glass.
- The space on Home goes above the realm orb; the realm line sits right above today's plan.
- Smoother: a new screen, card or question fades in on its own instead of being drawn on top of the old one; a
  button's spring redraws only the button; the frosted layers share one blur; shadows are drawn the cheap way; hidden
  meanings in the list are a soft bar instead of a blur; the Soul Sea opens several times faster; what the screens
  show from your progress is worked out once and reused until something changes; timers redraw only their clock.
- Little touches: the realm ring and the progress bars grow in, a right answer gives a small pop and a wrong one a
  short shake (with a buzz), and the word grid in Stats is drawn in one go, so it opens about twice as fast.
- Every text is checked for contrast against what is really behind it, on every main screen and sheet, in the
  light, dark and true-black themes (WCAG: 4.5:1, 3:1 for large text). Level, tone and element colours were
  darkened in the light theme where they were too pale to read.

### Changed
- The app's wording was rewritten to sound like a person, not a manual: shorter sentences, plain words, and
  explanations that say what to do (Indonesian and English first).
- Quiz: the Guided type and the Quick exam are gone (the HSK mock exam covers what the Quick exam did). Pick the
  type you want (Recognise is the default); today's session on Home still chooses the words and question types for
  you.
- The HSK mock exam was rebuilt after the new HSK 3.0 paper: the real number of questions per section, a clock for
  each section, and new kinds of question: hear a sentence and pick the word in it, its meaning, or whether a
  written sentence matches it (each sentence plays twice at most); put pieces in order to make a sentence; pick the
  character for the pinyin in brackets. HSK 1–2 show pinyin like the real paper. Choose the full paper or a short
  one (a third as long).
- Sentence gaps help by level: HSK 1–2 show the meaning and pinyin, HSK 3–4 the meaning, HSK 5 and up the sentence
  alone. Once a word is getting strong, the help fades. This help no longer costs the answer its credit; asking
  for the translation yourself still does. The placement test shows the meaning for HSK 1–4 too.
- After several misses in a row, a word you know well comes next, so a hard run doesn't turn into a losing streak.
- A "2′" button next to today's practice: about two minutes, six reviews, for days with little time.
- Thai and Vietnamese text rewritten to sound natural, like the Indonesian and English.
- About has a Licences section: the word list's MIT licence and the fonts' Open Font Licence.
- Terms of service, linked from About and Settings next to the privacy policy.
- 护法: an optional donation through Google Play (the coin next to Settings, and a quiet invitation once per realm after a breakthrough). It unlocks nothing; every feature stays free. Donors get a 护法 seal in the Soul Sea.
- Every screen is drawn natively instead of in a web page: Home, the word list, Cards, Quiz, the daily session, the
  HSK mock exam, Stats, the Soul Sea (its orb and the five-element ring), the realm sheet, the placement test and the
  tribulation with its lightning, Settings and the help guide. They work as before.
- Text follows the phone's text size, from small to very large, without breaking the layout.
- Backup codes are copied and pasted with the phone's own clipboard; sharing a code or the cultivation card uses the
  phone's share sheet.
- The learning engine (memory model, daily plan, question choice, realms, tests) is the same engine, rewritten and
  checked answer by answer against the previous version, so your plan and numbers stay the same.
- The list footer says that progress is saved on this device.

### Under the hood
- The app is now fully native. It still works offline and has no server of its own: speaking practice uses your
  phone's speech recognizer, and only donations talk to Google Play.
