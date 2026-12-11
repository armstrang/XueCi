// 你's profile (app/me.dart): tokens filled per field, a broken note cleaned, the name's label.
import 'package:flutter_test/flutter_test.dart';
import 'package:xueci/app/me.dart';

void main() {
  test('tokens are filled as Chinese, pinyin or the interface language', () {
    const me = Me(g: 'f', name: '明月', py: 'Míng Yuè', country: 'th');
    expect(me.fill('我叫{ME}，我是{GUO}人。{TA}很好。'), '我叫明月，我是泰国人。她很好。');
    expect(me.fill('Wǒ jiào {ME}, wǒ shì {GUO} rén.', 'py'), 'Wǒ jiào Míng Yuè, wǒ shì Tàiguó rén.');
    expect(me.fill('I am {ME}, from {GUO}. {TA} smiles.', 'en'), 'I am 明月, from Thailand. she smiles.');
    expect(me.label, '你：明月');
    expect(me.art, 'ni-f0');
  });

  test('no name: the default name is said, the label stays 你', () {
    const me = Me(g: 'm', country: 'id');
    expect(me.fill('我叫{ME}。'), '我叫${meDefaultName['m']!.$1}。');
    expect(me.label, '你');
  });

  test('a json tree is filled by its keys', () {
    const me = Me(g: 'm', name: '大海', py: 'Dà Hǎi', country: 'vn');
    final t = me.fillTree({
      'id': 'h1-01',
      'ex': '我是{GUO}人。',
      'py': 'Wǒ shì {GUO} rén.',
      'exTr': {'id': 'Saya dari {GUO}.', 'vi': 'Tôi đến từ {GUO}.'},
      'opts': ['{ME}', '她'],
    }) as Map;
    expect(t['id'], 'h1-01');
    expect(t['ex'], '我是越南人。');
    expect(t['py'], 'Wǒ shì Yuènán rén.');
    expect((t['exTr'] as Map)['id'], 'Saya dari Vietnam.');
    expect((t['exTr'] as Map)['vi'], 'Tôi đến từ Việt Nam.');
    expect(t['opts'], ['大海', '她']);
  });

  test('Thai words follow 你\'s gender', () {
    const s = '{PHOM}ชื่อ{ME}{KRAP} {NAI}มาจากไหน{KRAPQ}';
    expect(const Me(g: 'f', name: '明月', py: 'Míng Yuè', country: 'th').fill(s, 'th'), 'ฉันชื่อ明月ค่ะ เธอมาจากไหนคะ');
    expect(const Me(g: 'm', name: '大海', py: 'Dà Hǎi', country: 'th').fill(s, 'th'), 'ผมชื่อ大海ครับ นายมาจากไหนครับ');
  });

  test('a broken or foreign note is cleaned', () {
    expect(Me.fromJson(null), isNull);
    expect(Me.fromJson({'g': 'x'}), isNull);
    final m = Me.fromJson({'g': 'f', 'n': '  很长很长的名字啊  ', 'c': 'zz', 'k': 9})!;
    expect(m.name.length, Me.nameMost);
    expect(m.country, meCountries.first.code);
    expect(m.look, meLooks - 1);
    expect(Me.clean({'g': 'm', 'c': 'jp'}), {'g': 'm', 'c': 'jp', 'k': 0});
  });
}
