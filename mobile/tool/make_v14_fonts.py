"""v14 fonts: the brush (Ma Shan Zheng, for realm names and seals only), the serif for greetings and card titles
(Newsreader 500) and the interface (Hanken Grotesk 300–800 + italic 500, replacing Plus Jakarta Sans), cut to what
they show.

    python3 mobile/tool/make_v14_fonts.py SOURCE_DIR

SOURCE_DIR holds MaShanZheng-Regular.ttf, Newsreader[opsz,wght].ttf (saved as Newsreader.ttf), HankenGrotesk[wght].ttf
and HankenGrotesk-Italic[wght].ttf from github.com/google/fonts (all SIL OFL 1.1) and their OFL.txt files
(OFL-MaShanZheng.txt, OFL-Newsreader.txt, OFL-HankenGrotesk.txt). Writes mobile/assets/fonts/brush.ttf, news-500.ttf,
hg-*.ttf and the licences. Hanken Grotesk has no ǖ ǘ ǚ ǜ: those fall back to Noto Sans SC. The brush's characters are listed below: add
to BRUSH when a new brush word appears in the app (test/v14_test.dart checks the list against the app's use).
"""
import os
import shutil
import sys

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, 'mobile', 'assets', 'fonts')

# realm names (public part), stages, seals, the five elements, BCT ranks, the world signs, the opening
BRUSH = (
    '凡人炼气筑基金丹元婴化神渡劫飞升'
    '初期中期后期圆满'
    '印对错好护法谢商修声考说境听读答跟词复谈'
    '木火土金水'
    '实习职员主管经理董事'
    '学天外有开'
    '早安下午晚'
    '本时利信通海'
    '业东书买产仪件会传位作保候健充公农出判制办务动医单卖司合同告品售地培增媒宴容尾工差常广康形念思情成战技投报控描收政教数文新方日易景服术机果概汇汽沟活流济然牌物生用电略盟目知礼社科结自营融行补计订训议话语请财质购贸费资车进连述造邮采量钱银销问间险零面项食'
    # the rewards' names (reward_data.dart), the charm, the look back and Sharp Ear
    '一七不世为九云仙剑博古台启囊墨宗宫寒层巧帆忘恩扇折故板梅榜毛温灯玉琢琴登盘石磨程笔符纸网罗者耳花身过道铜锦门青顾风高鸣鹤'
)


def rng(a, b):
    return list(range(a, b + 1))


LATIN = (rng(0x20, 0x7E) + rng(0xA0, 0x24F) + rng(0x1E00, 0x1EFF) + rng(0x2000, 0x206F) + [0x20AB, 0x20AC]
         + [0x2212, 0x2022, 0x2026])
# the interface also shows arrows, ✓ ✗ and dots (missing glyphs fall back)
UI = LATIN + rng(0x2190, 0x21FF) + [0x2248, 0x2713, 0x2717, 0x25CF, 0x25CB]


def cut(font, out, unicodes):
    opts = subset.Options()
    opts.hinting = False
    opts.desubroutinize = True
    opts.layout_features = ['kern', 'liga', 'mark', 'mkmk', 'ccmp', 'locl']
    opts.name_IDs = ['*']
    opts.notdef_outline = True
    sub = subset.Subsetter(opts)
    sub.populate(unicodes=unicodes)
    sub.subset(font)
    font.save(out)
    print(out, os.path.getsize(out))


def main():
    src = sys.argv[1]
    brush = TTFont(os.path.join(src, 'MaShanZheng-Regular.ttf'))
    cut(brush, os.path.join(OUT, 'brush.ttf'), sorted({ord(c) for c in BRUSH}))
    news = TTFont(os.path.join(src, 'Newsreader.ttf'))
    news = instancer.instantiateVariableFont(news, {'wght': 500, 'opsz': 24})
    cut(news, os.path.join(OUT, 'news-500.ttf'), LATIN)
    for w in (300, 400, 500, 600, 700, 800):
        hg = instancer.instantiateVariableFont(TTFont(os.path.join(src, 'HankenGrotesk[wght].ttf')), {'wght': w})
        cut(hg, os.path.join(OUT, 'hg-%d.ttf' % w), UI)
    hgi = instancer.instantiateVariableFont(TTFont(os.path.join(src, 'HankenGrotesk-Italic[wght].ttf')), {'wght': 500})
    cut(hgi, os.path.join(OUT, 'hg-italic-500.ttf'), UI)
    for name in ('MaShanZheng', 'Newsreader', 'HankenGrotesk'):
        shutil.copy(os.path.join(src, 'OFL-%s.txt' % name), os.path.join(OUT, 'OFL-%s.txt' % name))


if __name__ == '__main__':
    main()
