# Huhu Chinese 2.1 "Bab Hidup": shared contract for the work on branch `bab-hidup`

The full plan is Josh's Ultra Prompt doc (Claude Doc "Huhu Chinese: Ultra Prompt perbaikan konten"). This file is the
part every workstream must agree on: file formats, ids, interfaces. CLAUDE.md rules all apply (progress keys never
change, the secret, human app text, our own look, no other app named anywhere, files under 600 lines for new code).

## The guided lesson (pelajaran berpandu): 9 steps + a revisit

| # | seal | step | what happens |
|---|---|---|---|
| 0 | 景 | Scene, try first | scene picture + Huhu's 1–2 line narration + one small task; the learner tries (speak or type). Not graded; stored and replayed in step 8 |
| 1 | 识 | Find the words | tap people/objects in the scene: hanzi, pinyin, sound, meaning, example from the chapter dialogue; only "new for you" words, 5–7 (4 when recall is weak) |
| 2 | 仿 | Listen and shadow | the chapter dialogue line by line, the learner repeats, scored offline per character (fallback: read when no Mandarin TTS) |
| 3 | 法 | Pattern from the story | one grammar point taken from the dialogue: formula as slots, when to use it, the trap, then 2 own sentences from a picture situation |
| 4 | 演 | Role-play | the learner plays one character; help fades with word strength: full sentence → first character → meaning only |
| 5 | 写 | Reply to a message | a chat screen: a cast member writes, the learner types a reply in Mandarin; checked for keywords/pattern; then a more natural version is shown |
| 6 | 用 | New situation | another moment at the same place with chapter words + old due words (hidden review); speak or type |
| 7 | 验 | Chapter quiz | 8 questions built only from this chapter (see "Chapter quiz") |
| 8 | 结 | Close | quiz result per element (sound, character, word, pattern), words used/grown, when they come back, try-first vs now |
| – | 回 | Revisit | 2–4 days later, ±4 min: one scene without help, one role, one reply, a 5-question quiz; seal 好 needs ≥80 % here |

Seal 好 (chapter mastered) = quiz ≥ 80 % on first tries (missed questions come back once to learn from, they add nothing) **and** revisit quiz ≥ 80 % **and** the
other rules of the doc's 5.1A (words, patterns used on 2 days, speaking ≥ 70 once without help). The next chapter
opens after step 8 (never blocked). Old marks `note['sy']` keep working; the old three pillars stay as "Latihan bebas".

Grades (all through `LM.answer`, never Easy): shadow score ≥85 Good / 60–84 Hard / <60 Again on skill `s`; role-play
without help and passed = Good on `f` and `s`; with first-character help = Hard on `f`; full-sentence help = `s` only;
reply with the word used right = Good `f` (Hard if "Bantu" was pressed); tapping a word to see its meaning when its
level ≥ 7 = Again `m`; seeing a new word card = exposure only; quiz choice right = Good `m` (`s` for listening),
typed/spoken right = Good `f`/`s`, wrong = Again on that skill.

### Local progress (inside the existing `note` map, no new progress key)

- `note['sl']` = `{chapterId: {"st": step 0..8 (9 = finished), "d": lessonDay, "rv": revisitDay|null, "sp": speakAvg,
  "q": quizPct, "rq": revisitQuizPct, "try": "the learner's try-first text", "ok": 1 when sealed 好}}` (days = the
  app's day numbers). Goes into backups next to `sy` and merges on restore (max of steps/scores, newest try).
- `note['sp']` = `{grammarPointId: [day1, day2]}` days on which the pattern was used correctly (2 distinct days needed).

## Content files

### `content/story/cast.txt` (fixed cast, names and genders by Josh)

```
# id | hanzi | pinyin | gender m/f | role id | role en | role th | role vi | look (for the art)
huhu | 虎虎 | Hǔhu | - | narator, anak harimau | narrator, a tiger cub | ผู้เล่าเรื่อง ลูกเสือ | người kể chuyện, hổ con | tiger cub, 王 on forehead
ni | 你 | nǐ | - | tokoh utama = pengguna | ... | faceless ink figure, four looks per gender (art ni-m0…ni-f3)
wangdan | 王丹 | Wáng Dān | m | ... | ... | ... | ... | side-parted hair, round glasses
liuxiaolu | 刘晓露 | Liú Xiǎolù | f | ... | low ponytail, purple cardigan
suhaimi | 苏海蜜 | Sū Hǎimì | m | ... | curly hair, orange hoodie
zhengximo | 郑西莫 | Zhèng Xīmò | m | ... | greying temples, square glasses, dark suit, tie
aina | 艾娜 | Ài Nà | f | ... | bob with a yellow headband, jade shirt, tote bag
```
Main character: 你, the learner (profile: gender 他/她, optional Chinese name, home country, ink look; mobile/lib/app/me.dart).
Lines and narration use tokens filled at load: `{ME}` name (blank → 小明 for a male 你, 小美 for a female 你, set by Josh), `{TA}` 他/她, `{GUO}` country.
你 has no voice in the pack: the learner says those lines (and may record them). Each block's `cast:` starts with `ni`.
Roles (proposal, pending Josh): 王丹 the close friend 你 meets first in class and who appears most, 刘晓露 classmate then teammate,
苏海蜜 a senior from the campus food club who welcomes 你 on day one, later a travel buddy and business partner
(Josh: not 你's roommate), 郑西莫 manager (HSK 4–6, BCT), 艾娜 student from Indonesia (makes typical Indonesian-speaker mistakes).
Arc: HSK 1–2 arrival + class, HSK 3 study + part-time job, HSK 4 internship at 郑西莫's office, HSK 5 work + travel,
HSK 6 leads a project (you, 你; 王丹 moves to Jakarta at the end). Other roles stay unnamed (teacher, waiter…):
voices.tsv gives a stranger's dialogue the speaker `role:<hanzi>:<m|f>` (e.g. `role:医生:m`), voiced outside the cast
and shown as that hanzi, never as a cast member.
你's flatmate is 室友 (cast id `shiyou`): unnamed and always the same gender as 你, so it fits a male and a female 你.
The app draws them as `shiyou-m`/`shiyou-f` and the voice pack has both a male and a female clip of each line
(`<clip>-m`, `<clip>-f`; voices.tsv says `shiyou`); scenes leave the flatmate out of the picture.

### `content/lesson/<level>.txt` (one file per level, one block per chapter)

Lines are `key: value`; multi-language values are `zh | pinyin | id | en | th | vi` or `id | en | th | vi` as noted.
`#` starts a comment. Every hanzi must be in the font subset; no word above the chapter's level except names in
cast.txt and `allow:` words; no secret word.

```
## h3-05                                    chapter id (= SyllabusChapter.id)
scene: h3-05                                scene art id (content/art/scenes/<id>.svg); default = chapter id
cast: ni wangdan liuxiaolu                  who appears (first is always ni, the learner; the role-play partner is the
                                            dialogue's counterpart voice in content/story/voices.tsv)
narr: id | en | th | vi                     Huhu's setup, 1–2 short sentences, learner's language
task: id | en | th | vi                     step 0 task ("Printer macet. Minta tolong 刘晓露.")
try: 汉字 | pinyin | id | en | th | vi        a natural model answer for the task (shown in step 8)
kw: 麻烦 帮 打印                              words a good try/answer contains (space separated; 2–5)
spot: 打印机 | 0.62 0.40                      step 1: a word at a point of the scene (x y as 0..1); 4–8 lines
pat: 3-054                                  the grammar point id (`i:` in content/grammar) taught in step 3; must
                                            appear in one of the chapter's two dialogues
make: id | en | th | vi | 门打不开 ; 打不开门   step 3 own sentence: a situation + accepted answers (`;`), 2 lines
trap: avoid | 我不能打开文件 | 我打不开文件 | id | en | th | vi    kind (avoid order overgen omit choice) | wrong |
                                            right | why, one short line per language
msg: liuxiaolu | 汉字 | pinyin | id | en | th | vi    step 5 message from a cast member
reply: 汉字 | pinyin | id | en | th | vi       a natural reply (shown after the learner's own)
pick: turn | 汉字 | pinyin | id | en | th | vi | 汉字 | pinyin | id | en | th | vi
                                            step 4: another right answer for 你's turn (0–3) of the first dialogue and
                                            how the other person answers it (voiced as <talk>-<turn>-re<k>); at most
                                            2 per turn, so 2–3 choices. PENDING-JOSH: written for HSK 1 only so far
rkw: 好 谢谢 帮                               keywords the reply must use (2–4)
new: 汉字 situation line | pinyin | id | en | th | vi   step 6 new situation said by a cast member
nkw: 词 词                                    keywords for the new-situation answer
pair: 遇到 见到                              confusable pair(s) for the quiz (one line each, space separated, 2–3)
story: 汉字 question | pinyin | id | en | th | vi | A=… | B=… | C=… | ans  quiz item 7 (story understanding),
                                            options are short hanzi phrases, `ans` = A/B/C
allow: 词                                    words above the level allowed in this block (rare)
```
Chapters without a block still get a lesson built from what exists (dialogue, words, grammar), with neutral defaults.
`mobile/tool/make_lesson.py` checks every block and writes `mobile/assets/data/lesson.json` (run by make_assets).

### `content/story/h<level>.txt` (HSK 4–6 graded reading, "cerita pendek bab")

```
## h4-01                                    chapter id
cast: wangdan zhengximo
zh: 120–250 hanzi text, one paragraph, words up to the level only
py: pinyin of the text
id: translation / en: / th: / vi:
new: 词 词 词 …                               15–25 level words used here that no other chapter's dialogue uses
q: 汉字 question | A=… | B=… | C=… | ans | id | en | th | vi    3 lines: comprehension questions (+ the question
                                            translated)
```
`mobile/tool/make_story.py` checks level, font subset, secret words, coverage and writes
`mobile/assets/data/story.json`; `--report` prints core-word coverage per level (targets HSK 4 ≥ 70 %, 5–6 ≥ 60 %).
In the lesson, a chapter with a story gets a short reading inside step 6 (用) before the new situation, and its 3
questions may feed the quiz's story item.

## Interfaces between workstreams (stubs are on the branch; replace the inside, keep the signature)

- `lib/ui/art_img.dart`: `ArtImg.word(Word w, {double size})`, `ArtImg.scene(String sceneId, {double? width,
  double? height})`, `ArtImg.person(String castId, {double size})`, `static bool hasWord(Word w)`. Falls back to a
  big hanzi / nothing while the art pack is missing. The art workstream fills it.
- `lib/app/voice_pack.dart`: `VoicePack.instance.play(String talkId, int turn, {String part = 'zh'})` →
  `Future<bool>`; false = not available, the caller speaks with the phone's TTS as now. `has(talkId, turn)`.
  The voice workstream fills it. Clip names: `<talkId>-<turn>-zh|ex` (turn 4 = the closing line); a line with a
  `{slot}` has one clip per variant, so pass `variant:` (`DailySession.variantIx`), else `play` answers false. Also
  `prepare()` (ask once when a dialogue screen opens), `slow:` (time-stretched, same pitch), and
  `Spk(text, voice: VoiceLine(talkId, turn, part:, variant:))` for a speaker button with the TTS fallback built in.

## Delivery

- Pictures: Play on-demand pack `:art_pack` (like `:asr_pack`), sideload APK keeps them in its own assets.
- Chapter dialogue voices (Kokoro v1.1-zh, "versi 2", Josh 11 Dec 2026): Play on-demand pack `:voice_pack`, release
  asset `voice-pack-v4.zip` (since 你: no `ex` clips, 王丹 voices the friend, `re<k>` clips answer the role-play picks;
  v3, syllabus audit: each dialogue in the voice of the person its chapter shows; `voice-pack-v1.zip` belongs to
  bab-hidup and `voice-pack-v2.zip` is the older voicing, neither to be used with this branch).
- Nothing here is built, merged or released until Josh says so.

## Pending Josh (defaults used, marked in code/content with `PENDING-JOSH`)

Cast roles, the 10 art style samples, HSK 1 text review (review mode), device test of asr-play-pack, the blind
comparison test before 2.1.
