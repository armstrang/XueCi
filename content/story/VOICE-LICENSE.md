# Chapter dialogue voices: where they come from

| what | source | licence | note |
|---|---|---|---|
| model Kokoro-82M v1.1-zh (weights `model.onnx`, fp32, sha256 `99db0bc8fd0c5033…`; voices `voices.bin`, sha256 `e64a5a581d8c2a35…`) | sherpa-onnx GitHub release `tts-models/kokoro-multi-lang-v1_1.tar.bz2` (k2-fsa/sherpa-onnx); original model by hexgrad | Apache License 2.0, read from the package's `LICENSE` (sha256 `cfc7749b96f63bd3…`) | Model card of Kokoro-82M-v1.1-zh re-checked 12 Dec 2026: licence apache-2.0; the Mandarin data was "freely and permissively granted" by LongMaoData; no other restriction stated |
| runtime sherpa-onnx (Python, for making the clips only) | PyPI `sherpa-onnx` 2.0.4 | Apache License 2.0 | not shipped in the clips |
| read-back check: sherpa-onnx-streaming-zipformer-multi-zh-hans-2023-12-12 | sherpa-onnx GitHub release `asr-models/…` | Apache License 2.0 | only used to check the clips, not shipped by this pack |
| the clips (`voice-pack-v1.zip`, Play pack `:voice_pack`) | made by `mobile/tool/make_voice.py` from `content/speak/daily_talk.json` | ours | the dialogue texts are ours; the app's licence screen lists Kokoro (`mobile/assets/legal/licenses.txt`) |

Voices (Josh, 11 Dec 2026): Kokoro speaker id @ speed — 王丹 76 @0.95, 刘晓露 8 @0.95, 苏海蜜 85 @1.0, 郑西莫 68 @0.9,
艾娜 23 @1.0. Who speaks which dialogue: `voices.tsv` (PENDING-JOSH).

Credits shown in the app (About → Licences, `mobile/assets/legal/licenses.txt`) and in `NOTICE` at the repo root: Kokoro-82M v1.1-zh by hexgrad
(Apache 2.0, Mandarin training data provided by LongMaoData) and sherpa-onnx (Apache 2.0). Every voice used (cast, 室友 and
role voices in `make_voice.py`) is a Mandarin speaker of the package (ids 3–102); ids 0–2, the English speakers, are never used.
