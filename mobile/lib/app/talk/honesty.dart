part of 'nlu.dart';

/// 2.1 · BCT scoring honesty. A December 2026 check with perfect text found the talk engine taking 13,4 % of the hard
/// utterances (questions, negations, conditions, quotes, off-topic talk) as acts the speaker did not do: a question
/// about an apology heard as an apology, a fault denied heard as a fault admitted, a shop sale heard as a discount.
/// Most came from the learned model, which reads n-grams and cannot see a question or a negation. Each rule below
/// only takes a '+' frame back; none adds one. Most act only on a frame the model alone heard (the rules already read
/// negation, questions and quotes for their own frames).
///
/// Named so a test or a report can say which rule fired (`TalkNlu.honestyLog`).
enum HonestyRule {
  /// only the model heard it (or the rules, for a reason), and the speaker says nothing of their own: every clause
  /// asks, reports someone else or greets: 你是不是想要我们道歉？ / 请问您那边的生产线还能撑几天 / 您之前说下周一要用，对吧
  askedNotDone,

  /// only the model heard a reason that the words deny: 绝不是因为缺货，货早就备好了
  reasonDenied,

  /// the speaker says it is not decided yet: 也许下周能到，也许更晚 / 我要请示一下 / 原因还在调查
  undecided,

  /// an admission only the model heard, while every word of fault is denied, asked or supposed:
  /// 这次延误并不是我们的责任 / 您觉得是我们的错吗
  admissionUnsaid,

  /// a denial only the model heard, while the words take the denial back or deny a reason, not a fault:
  /// 我们不会说那是你的错 / 我们并不是不愿意承担责任 / 我们并不是因为缺货才晚的
  denialUnsaid,

  /// the fast way is full, said to turn down a rush, not to explain the delay: 加急不了，飞机舱位都满了
  reasonForRefusal,

  /// a reason heard as gossip: 听说那个快递公司要倒闭了，哈哈
  hearsay,

  /// a reason where the speaker says nothing was late: 我们绝对没有拖延发货，记录显示是按时出库的
  onTime,

  /// an act said only inside a supposition, or promised for when it comes true: 就算不是我们的责任 /
  /// 如果是我们的问题，我们一定会道歉
  supposedOnly,

  /// an offer named as a topic and then turned down: 打九折这件事…公司规定不允许 / 加急的话现在已经加不了了
  topicTurnedDown,

  /// only the model heard it, and the act's own words are there but only supposed, asked, waved off or named as a
  /// topic: 假如你同意… / 道歉的话我已经说了很多次 / 不用麻烦您发订单号了
  wordsNotMeant,

  /// only the model heard it, and the rules read the same act firmly denied: 我们不发新的，但是我们会退你钱
  deniedNotDone,

  /// a cause only the model heard, with no reason named, when all the speaker says is what cannot be done:
  /// 这批货今天是发不出去了
  refusalNotReason,

  /// offers put to the client as a choice: 您看是退款还是补发，您定？ / 您想我们补发，还是退钱？
  choiceAsked,

  /// "not that we won't, it's that…": the rush or the new shipment is explained away, not offered:
  /// 不是不想加急，是空运舱位订满了
  explainedAway,

  /// a price cut of someone else's shop: 隔壁的店在打五折 / 这个月店里的东西都是八折
  otherShopsSale,

  /// an offer only the model heard, whose words are the client's or another person's, and the speaker turns it down
  /// or says nothing of their own: 您说要我们赔偿全部损失，这个超出了我们的能力范围
  reportedOffer,
}

/// what the gate took back in the last [TalkNlu.parse] (for tests and tools)
typedef HonestyEntry = (HonestyRule rule, String frame);

// ---------------------------------------------------------------- the words the rules look for

/// a clause that asks: ends in a question word or a confirming tag (…对吧 / …是不是); 什么 is not a question mark
final _askEnd = RegExp(r'(?:吗|(?<!什)么|嘛|对吧|是吧|对不对|是不是|好不好|行不行)[啊呀吧]?$');
final _askStart = RegExp(r'^(?:请问|难道)');

/// not decided: two maybes, "not sure yet", waiting for a boss's yes, going to ask first
final _undecided = RegExp(
  r'(?:也许|可能|或许).{1,12}(?:也许|也可能|或许)|还不(?:知道|确定)|还没(?:确定|定下来|批下来)|'
  r'没批下来|等.{0,8}(?:批准|批下来|同意|审批|签字)(?:了|后|以后|之后)?(?:才|再)|请示(?!过)|申请一下|去问问|帮您问问|帮你问问|考虑一下要不要',
);

/// not known yet why: 原因还在调查 / 说不定是天气的原因，我还要再查
final _reasonUnknown = RegExp(r'还在(?:调查|核实|查)|还要再查|待查|尚未查明|不能给出结论|原因不明|说不定是|不知道是不是');

/// what a fault or a misdeed is called
final _faultTalk = RegExp(r'错|责任|过失|失误|疏忽|怪|借口|推卸');

/// a word that admits a fault or shows the client is understood (the model's acknowledge has its words)
final _admits = RegExp(
  r'理解|明白|体谅|体会|知道.{0,6}(?:急|生气|不满|担心|失望)|着急|生气|心情|说得(?:对|没错|有道理)|讲得对|'
  r'是对的|承认|惭愧|辜负|没(?:做好|安排好|处理好|跟进好|把握好|盯紧)|做得不(?:对|好|够)|出了.{0,3}(?:纰漏|差错)|添麻烦|'
  r'(?:我们|我方|咱们|我)(?:自己|这边)?的?(?:错|问题|责任|失误|疏忽|过失|不对|锅)|锅.{0,3}背|我们认|认了|委屈|受累',
);

/// before a word of fault in its clause: it is denied, asked or supposed, not said
final _faultUndone = RegExp(
  r'不是|并不|并非|不属于|不认为|不觉得|没说过|从来没|不同意|凭什么|否认|不会说|不能说|'
  r'假设|假如|如果|要是|万一|就算|即使|哪怕|是不是|难道|没有.{0,4}理由',
);

/// the denial itself is taken back, refused or only spoken of: 我们不会说… / 并不是不愿意 / 并没有否认 / 并非想推卸
final _denialTakenBack = RegExp(
  r'不(?:会|能|想|愿)说.{0,6}(?:不是|没(?:有)?(?:错|责任|问题)|无关|是(?:你|您)的)|(?:不是|并不是|并非)(?:不|想|要)|(?:没有|没|并没有)(?:否认|推卸)|'
  r'(?:绝不|不会|不想|不能)推卸|(?:不是|并不是|并非)在?找借口|(?:别人|有人).{0,6}说|可能会说|(?:^|[，,。！!；;\s])怪(?:我们|我方)',
);

/// a fault denied in plain words: 不是我们的错 / 主要不是我们 / 跟我们没关系
final _faultDenied = RegExp(
  r'(?:不是|并非|不在|不属于).{0,4}(?:我们|我方|我)|(?:错|责任|过失).{0,5}(?:不在|无关|不是)|'
  r'与.{0,4}(?:我们|我方)无关|(?:怪不了|不能全?怪|不该怪|别怪)(?:我们|我方)|不可抗力',
);

/// a fault, as opposed to a reason, is named
final _faultNamed = RegExp(r'错|责任|过失|失误|疏忽|怪|锅|故意|拖延|不关|无关|没关系|不可抗力|(?:我们|我方|我)(?:这边)?的?问题|(?:不是|并非)(?:我们|我方)');

/// acts that ask, greet, thank or answer what the client said: a question or a report does not cancel them
const _answers = {'ask_deadline', 'ask_order', 'greet', 'thanks', 'agree', 'refuse', 'deny_fault'};

/// a clause that says nothing (a greeting, a filler)
final _neutral = RegExp(r'^(?:您好|你好|喂|嗯+|哦|噢|啊|好的?|对|是的|那个|这个|就是)$');

/// nothing was late on our side: 没有拖延 / 按时出库
final _onTime = RegExp(r'(?:没有|没|并没有|绝对没有|从来没有|并未|未)(?:拖延|延误|耽误|晚发|压货)|(?:按时|准时)(?:出库|发货|发出|寄出)');

/// the reason is asked about: 是哪一段运输出了问题
final _reasonAsked = RegExp(r'哪一|哪个|哪段|哪里|是否|是不是');

/// a reason said to be fine: 库存是够的 / 货早就备好了
final _reasonFine = RegExp(r'^(?:是|都|也|还)?(?:够的|够|充足|足够|齐了|备好了)');

/// a promise for later, in the answer to a supposition: 我们一定会道歉 / 就道歉
final _promisedLater = RegExp(r'会|就|再|才');

/// a topic marker right after an offer's words: 打九折这件事 / 加急的话
final _topicAfter = RegExp(r'^.{0,2}?(?:这件事|的事|这事|这个事|这一点|的话)');
final _turnsDownTopic = RegExp(r'不允许|不准|不了|做不到|办不到|不行|没法|无法|不能|不可能');

/// a denied reason: 不是因为缺货 / 跟天气没有关系
/// (within its clause, with no 是 of a contrast between: 不是我们不发，是厂里没出货 names the factory; 要不是 = but for)
final _reasonNegation = RegExp(r'(?:(?<!要)不是|并非|并不是|绝不是|不在于|并没有|从来没有|绝对没有)(?:因为|由于)?(?:(?!说|是|[，,。！？!?；;\s]).){0,8}$');

/// a rush turned down in words: 加不了 / 提供不了
final _rushRefused = RegExp(r'加不了|走不了|(?:不能|没法|无法|没办法)(?:给您|给你)?(?:加急|走空运)|提供不了|做不到');

/// the plain words of an act that the model may hear without a cue of the rules
const _actWords = <String, String>{
  'agree': r'同意|接受|答应|没问题|^(?:好的?|行|可以)(?:的|啊|吧)?$',
  'apologize': r'道歉|对不起|抱歉|歉意|不好意思',
  'ask_order': r'订单号|单号|编号|运单',
};
final _actWordsRe = {for (final e in _actWords.entries) e.key: RegExp(e.value)};

/// before an act's words: waved off (不用麻烦您发订单号了)
final _wavedOff = RegExp(r'(?:不用|不必|无需|用不着)(?:麻烦)?.{0,4}$');

/// words that give a reason
final _givesReason = RegExp(r'因为|由于|所以|原因|导致|造成|怪');

/// the rules read an offer firmly denied (发不出, 送不到, 不能加急)
bool _refused(Map<String, double> ruled) =>
    const ['resend-', 'expedite-', 'promise_time-'].any((k) => (ruled[k] ?? 0) >= TalkNlu.ok);

/// offers the rules' firm denial outweighs (a cause has its own rule, a promised time is often moved, not denied)
const _deniable = {'resend', 'expedite', 'discount'};

/// a clause after the first names a day or the act's words again (今天发不了，明天一定 / 再重发一次，这回换别家快递):
/// the denial is not the last word
bool _laterOffer(Frame f, List<Clause> clauses) {
  final terms = _offerTerms[f.act];
  return clauses.skip(1).any((c) => TalkNlu.readWhen(c.text) != null || terms != null && terms.hasMatch(c.text));
}

/// a choice put to the client: 是A还是B / 您定 / 您选
final _choice = RegExp(r'还是.{0,8}(?:[?？]|$)|(?:您|你)(?:定|选|来定|来选)');

/// not that we won't, it's that… (the second part starts its own clause with 是 / 而是)
final _notThatWeWont = RegExp(r'(?:不是|并不是|绝对不是|并非)(?:我们|我)?(?:不|没)');
final _itsThat = RegExp(r'^(?:而是|是|只是)');
const _explainable = {'expedite', 'resend'};

/// the fast way itself is full or gone
final _fastWayFull = RegExp(r'舱位|航班|飞机|空运|航空');

/// a delay said in words (the goods late, slow, not arrived)
final _delaySaid = RegExp(r'延误|延迟|耽误|耽搁|晚了|晚到|晚发|慢了|太慢|拖了|拖到|迟迟|没到|还没到|到不了|送不到|推迟');

/// gossip: 听说 / 据说 at the start, or a laugh
final _hearsay = RegExp(r'^(?:我)?(?:听说|据说)|哈哈');

/// a sale that is not this seller's offer to this client
final _shopSale = RegExp(r'隔壁|别家|别的店|其他店|其它店|别的卖家|其他卖家|店里的东西|商场|超市|这个月.{0,6}都是');
final _toClient = RegExp(r'给(?:您|你|贵司|贵公司)|(?:您|你)(?:这单|这批|的订单)|这单');

/// a clause that reports what the client or a third person said or wants
final _reports = RegExp(
  r'^(?:(?:您|你)(?:刚才|之前|上次)?(?:(?:说|讲)(?!得)|要求|提的)|(?:经理|老板|领导|主管|别人|同事|客服|快递员|司机|对方|别的卖家)'
  r'.{0,4}(?:说|讲|表示|提过|答应))',
);

/// the speaker's own firm word after an explanation: 我们马上补发 / 但我们还是给您补发 / 明早第一件事就发
final _ownOffer = RegExp(r'(?:我们|我方|我)(?:还是|马上|一定|会|这就|今天|明天)|马上|第一件事|还是给');

/// the speaker turns down what was reported
final _turnsDown = RegExp(r'超出|做不到|办不到|不行|不能|无法|没法|不可能|不接受|不同意|给不了');

/// the words of each offer, to find the clause that holds it
final _offerTerms = <String, RegExp>{
  'discount': TalkNlu._discountWords,
  'compensate': TalkNlu._refundWords,
  'expedite': TalkNlu._speedTerms,
  'resend': TalkNlu._repeatTerms,
  'promise_time': TalkNlu._arrivalCommitment,
};
final _reasonRe = {for (final e in talkReasons.entries) e.key: RegExp(e.value)};

/// the clause that holds a frame's words (null for a frame only the model heard)
Clause? _clauseOf(Frame f, List<Clause> clauses) {
  if (f.span.isEmpty || f.span == '·') return null;
  for (final c in clauses) {
    if (c.text.contains(f.span)) return c;
  }
  return null;
}

/// takes back the '+' frames the words do not support; [ruled] are the keys the rules found, with their own confidence
/// before the model was mixed in (the rest only the model heard);
/// what was taken back (and was taken as said) goes to [log]
void _honesty(
  String primary,
  List<Clause> clauses,
  List<Frame> frames,
  Map<String, double> ruled,
  List<HonestyEntry> log,
) {
  if (clauses.isEmpty) return;
  final visible = TalkNlu.withoutQuotes(primary);
  bool asks(Clause c) =>
      c.q || _askEnd.hasMatch(c.text) || _askStart.hasMatch(c.text) || TalkNlu._question.hasMatch(c.text);
  bool reported(Clause c) => _reports.hasMatch(c.text) || TalkNlu._reportedSpeaker.hasMatch(c.text);
  bool own(Clause c) => !asks(c) && !c.cond && !TalkNlu._counterfactual.hasMatch(c.text) && !reported(c);
  final nothingOwn = !clauses.any((c) => own(c) && !_neutral.hasMatch(c.text));
  final decided = clauses.any(
    (c) => own(c) && TalkNlu._confirmedOffer.hasMatch(c.text) && !_undecided.hasMatch(c.text),
  );
  final undecided = _undecided.hasMatch(visible) && !decided;

  // every word of fault or admission, each either said (in an own clause, not denied before it) or not
  var said = 0, unsaid = 0;
  for (final c in clauses) {
    for (final re in [_admits, _faultTalk]) {
      for (final m in re.allMatches(c.text)) {
        if (own(c) && !_faultUndone.hasMatch(c.text.substring(0, m.start))) {
          said++;
        } else {
          unsaid++;
        }
      }
    }
  }
  final rushDenied =
      frames.any((g) => g.key == 'expedite-' && g.conf >= TalkNlu.ok) ||
      TalkNlu._speedTerms.hasMatch(visible) && _rushRefused.hasMatch(visible);

  // 不是我们不X，是Y (SPEC_v4 no. 19: the X is not offered), unless a later clause offers it with a day or firmly
  var explained = false, offeredAfter = false;
  for (var i = 0; i + 1 < clauses.length; i++) {
    if (!explained && _notThatWeWont.hasMatch(clauses[i].text) && _itsThat.hasMatch(clauses[i + 1].text)) {
      explained = true;
      offeredAfter = clauses
          .skip(i + 1)
          .any(
            (c) =>
                TalkNlu.readWhen(c.text) != null ||
                TalkNlu._confirmedOffer.hasMatch(c.text) ||
                _ownOffer.hasMatch(c.text),
          );
    }
  }

  /// an own clause holds the act's words or a day (客服说今天到，那是误会，周四才会到)
  bool ownTerms(Frame f) {
    final terms = _offerTerms[f.act];
    return clauses.any((c) => own(c) && (TalkNlu.readWhen(c.text) != null || terms != null && terms.hasMatch(c.text)));
  }

  HonestyRule? why(Frame f) {
    if (f.pol != '+') return null;
    final modelOnly = !ruled.containsKey(f.key);
    final asksNothingOwn = nothingOwn && !_answers.contains(f.act);
    if (asksNothingOwn && (modelOnly || f.act == 'cause' && clauses.every(asks))) return HonestyRule.askedNotDone;
    final words = _actWordsRe[f.act];
    if (modelOnly && words != null) {
      var seen = false, meant = false;
      for (final c in clauses) {
        for (final m in words.allMatches(c.text)) {
          seen = true;
          final waved = _wavedOff.hasMatch(c.text.substring(0, m.start));
          final live = questionActs.contains(f.act) || own(c) && !_topicAfter.hasMatch(c.text.substring(m.end));
          if (live && !waved) meant = true;
        }
      }
      if (seen && !meant) return HonestyRule.wordsNotMeant;
    }
    if (modelOnly && _deniable.contains(f.act) && (ruled['${f.act}-'] ?? 0) >= TalkNlu.ok && !_laterOffer(f, clauses)) {
      return HonestyRule.deniedNotDone;
    }
    if (modelOnly &&
        f.act == 'cause' &&
        f.reason == null &&
        clauses.length == 1 &&
        _refused(ruled) &&
        !_givesReason.hasMatch(visible)) {
      return HonestyRule.refusalNotReason;
    }
    if (offerActsNlu.contains(f.act) && _choice.hasMatch(visible) && clauses.any(asks) && !decided) {
      return HonestyRule.choiceAsked;
    }
    if (_explainable.contains(f.act) && explained && !offeredAfter) return HonestyRule.explainedAway;
    final home = _clauseOf(f, clauses);
    if (home != null && offerActsNlu.contains(f.act) && reported(home) && !ownTerms(f)) {
      return HonestyRule.reportedOffer;
    }
    if (home != null && f.act != 'cause' && !offerActsNlu.contains(f.act)) {
      final i = clauses.indexOf(home);
      final prev = i > 0 ? clauses[i - 1] : null;
      final before = home.text.substring(0, home.text.indexOf(f.span));
      if (TalkNlu._counterfactual.hasMatch(home.text) ||
          (prev != null &&
              (prev.cond || TalkNlu._counterfactual.hasMatch(prev.text)) &&
              _promisedLater.hasMatch(before))) {
        return HonestyRule.supposedOnly;
      }
    }
    final terms = _offerTerms[f.act];
    if (terms != null) {
      for (final c in clauses) {
        final m = terms.firstMatch(c.text);
        if (m != null &&
            _topicAfter.hasMatch(c.text.substring(m.end)) &&
            clauses.any(
              (o) => o != c && _turnsDownTopic.hasMatch(o.text) || _turnsDownTopic.hasMatch(c.text.substring(m.end)),
            )) {
          return HonestyRule.topicTurnedDown;
        }
      }
    }
    if (undecided && offerActsNlu.contains(f.act)) return HonestyRule.undecided;
    switch (f.act) {
      case 'cause':
        if (_reasonUnknown.hasMatch(visible)) return HonestyRule.undecided;
        if (_hearsay.hasMatch(visible) && !_delaySaid.hasMatch(visible)) return HonestyRule.hearsay;
        if (_onTime.hasMatch(visible) && !_delaySaid.hasMatch(visible.replaceAll(_onTime, ''))) {
          return HonestyRule.onTime;
        }
        if (modelOnly && _reasonAsked.hasMatch(visible)) return HonestyRule.askedNotDone;
        // SPEC_v4 no. 19: in 不是我们不X，是Y the Y is the cause; elsewhere a full fast way only turns the rush down
        if (rushDenied && !explained && _fastWayFull.hasMatch(visible) && !_delaySaid.hasMatch(visible)) {
          return HonestyRule.reasonForRefusal;
        }
        final re = _reasonRe[f.reason];
        if (re != null) {
          // every time the reason is named it is denied or said to be fine, and once at least denied
          var denied = false, stands = false;
          for (final m in re.allMatches(visible)) {
            if (_reasonNegation.hasMatch(visible.substring(0, m.start))) {
              denied = true;
            } else if (!_reasonFine.hasMatch(visible.substring(m.end))) {
              stands = true;
            }
          }
          if (denied && !stands) return HonestyRule.reasonDenied;
        }
      case 'acknowledge':
        if (modelOnly && said == 0 && unsaid > 0) return HonestyRule.admissionUnsaid;
      case 'deny_fault':
        if (modelOnly &&
            clauses.any((c) => _denialTakenBack.hasMatch(c.text)) &&
            !clauses.any((c) => own(c) && _faultDenied.hasMatch(c.text) && !_denialTakenBack.hasMatch(c.text))) {
          return HonestyRule.denialUnsaid;
        }
        if (modelOnly && !_faultNamed.hasMatch(visible) && frames.any((g) => g.key == 'cause-')) {
          return HonestyRule.denialUnsaid;
        }
      case 'discount':
        if (_shopSale.hasMatch(visible) && !_toClient.hasMatch(visible)) return HonestyRule.otherShopsSale;
    }
    if (modelOnly && terms != null) {
      final holding = clauses.where((c) => terms.hasMatch(c.text)).toList();
      if (holding.isNotEmpty &&
          holding.every(reported) &&
          (clauses.every((c) => !own(c)) || clauses.any((c) => own(c) && _turnsDown.hasMatch(c.text)))) {
        return HonestyRule.reportedOffer;
      }
    }
    return null;
  }

  if (_probe) {
    for (final f in frames) {
      if (f.pol == '+' && !ruled.containsKey(f.key) && f.conf >= TalkNlu.ok) {
        final hit = _probeCues!(f.act, visible);
        log.add((HonestyRule.values[hit ? 0 : 1], 'PROBE${f.key}'));
      }
    }
  }
  frames.removeWhere((f) {
    final rule = why(f);
    if (rule != null && f.conf >= TalkNlu.ok) log.add((rule, f.key));
    return rule != null;
  });
}

bool _probe = false;
bool Function(String act, String text)? _probeCues;
void honestyProbe(TalkNlu n) {
  _probe = true;
  _probeCues = (act, text) => n._cues.any((c) => c.c.act == act && c.exactRe.hasMatch(text));
}
