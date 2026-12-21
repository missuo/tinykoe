import Testing
@testable import TinyKoeKit

/// Input and expected output. Every case must also be idempotent.
let spacingCases: [(String, String)] = [
    // basic
    ("在GitHub上开了PR", "在 GitHub 上开了 PR"),
    ("我用Swift写了一个macOS应用", "我用 Swift 写了一个 macOS 应用"),
    ("等CI跑完再合并", "等 CI 跑完再合并"),
    ("第3章", "第 3 章"),
    ("iPhone16发布了", "iPhone16 发布了"),
    ("5G网络", "5G 网络"),
    ("3.5版本", "3.5 版本"),
    ("2026年12月19日", "2026 年 12 月 19 日"),
    // already spaced: no doubles, idempotent
    ("在 GitHub 上", "在 GitHub 上"),
    ("在 GitHub上", "在 GitHub 上"),
    ("在GitHub 上", "在 GitHub 上"),
    ("Sparkle有没有拿到新的 appcast。", "Sparkle 有没有拿到新的 appcast。"),
    ("中  English  中", "中  English  中"),
    ("中\tA", "中\tA"),
    ("中\nA", "中\nA"),
    ("中\u{3000}A", "中\u{3000}A"),
    ("中\u{00A0}A", "中\u{00A0}A"),
    // punctuation never padded
    ("你好，GitHub。", "你好，GitHub。"),
    ("“Hello”世界", "“Hello”世界"),
    ("（macOS）版本", "（macOS）版本"),
    ("(macOS)版本", "(macOS)版本"),
    ("用`git`命令", "用`git`命令"),
    ("见《Swift编程》", "见《Swift 编程》"),
    ("「Hello」です", "「Hello」です"),
    ("中文、English、日本語", "中文、English、日本語"),
    ("中文...English", "中文...English"),
    ("Wi-Fi连接", "Wi-Fi 连接"),
    ("中-English", "中-English"),
    ("don't了", "don't 了"),
    ("我的email是a@b.com吗", "我的 email 是 a@b.com 吗"),
    ("访问https://tiny.koe.li看看", "访问 https://tiny.koe.li 看看"),
    ("路径/usr/local下", "路径/usr/local 下"),
    // token suffixes
    ("C++语言", "C++ 语言"),
    ("C#开发", "C# 开发"),
    ("增长了15%的用户", "增长了 15% 的用户"),
    ("#话题#很好", "#话题#很好"),
    ("+86的号码", "+86 的号码"),
    ("1+1等于2", "1+1 等于 2"),
    ("$100块", "$100 块"),
    ("花了$100", "花了$100"),
    ("25°C的天气", "25°C 的天气"),
    // other scripts
    ("これはTestです", "これは Test です"),
    ("カタカナABC", "カタカナ ABC"),
    ("コーヒーCoffee", "コーヒー Coffee"),
    ("中・A", "中・A"),
    ("한국어English", "한국어English"),
    ("Café很好", "Café 很好"),
    ("Cafe\u{301}很好", "Cafe\u{301} 很好"),
    ("Ελληνικά希腊", "Ελληνικά 希腊"),
    ("Москва莫斯科", "Москва 莫斯科"),
    ("ＡＢＣ中文１２３", "ＡＢＣ中文１２３"),
    ("3×4等于12", "3×4 等于 12"),
    ("𠀀A", "𠀀 A"),
    ("々A", "々 A"),
    ("中\u{FE0F}A", "中\u{FE0F} A"),
    ("😀中文A😀", "😀中文 A😀"),
    // trivial
    ("", ""), ("中", "中"), ("A", "A"), ("Hello world", "Hello world"), ("纯中文没有英文。", "纯中文没有英文。"),
]

/// Input and expected output of `remove`. Every case must also be idempotent.
let removalCases: [(String, String)] = [
    ("在 GitHub 上开了 PR", "在GitHub上开了PR"),
    ("在 GitHub上", "在GitHub上"),
    ("2026 年 12 月 19 日", "2026年12月19日"),
    ("中  English  中", "中English中"),
    ("中\u{00A0}A\u{202F}中\u{2009}1", "中A中1"),
    ("これは Test です", "これはTestです"),
    // token suffixes and combining marks
    ("C++ 语言和 C# 开发", "C++语言和C#开发"),
    ("增长了 15% 的用户", "增长了15%的用户"),
    ("Cafe\u{301} 很好", "Cafe\u{301}很好"),
    // spaces inside English text stay
    ("我用 Visual Studio Code 写代码", "我用Visual Studio Code写代码"),
    ("iPhone 16 发布了", "iPhone 16发布了"),
    ("Hello world", "Hello world"),
    // other spaces and separators stay
    ("你好 世界", "你好 世界"),
    ("你好， GitHub", "你好， GitHub"),
    ("#话题# 很好", "#话题# 很好"),
    ("한국어 English 中", "한국어 English中"),
    ("中\tA", "中\tA"),
    ("中\nA", "中\nA"),
    ("中 \nA", "中 \nA"),
    ("中\u{3000}A", "中\u{3000}A"),
    (" 中A ", " 中A "),
    // trivial
    ("", ""), (" ", " "), ("中 ", "中 "), (" A", " A"),
]

/// Input and expected output of `removeBetweenCJK`. Every case must also be
/// idempotent.
let betweenCJKCases: [(String, String)] = [
    ("今天 天气 很好", "今天天气很好"),
    ("我 觉 得", "我觉得"),
    ("今天  天气", "今天天气"),
    ("今天\u{00A0}天气\u{2009}很好", "今天天气很好"),
    ("今日は 天気が いい", "今日は天気がいい"),
    ("𠀀 中", "𠀀中"),
    ("葛\u{E0100} 城", "葛\u{E0100}城"),
    // spaces next to anything else stay
    ("在 GitHub 上 看看", "在 GitHub 上看看"),
    ("第 3 章", "第 3 章"),
    ("Hello world", "Hello world"),
    ("你好， 世界", "你好， 世界"),
    ("한국어 문장", "한국어 문장"),
    ("今天\n天气", "今天\n天气"),
    ("今天 \n 天气", "今天 \n 天气"),
    ("今天\t天气", "今天\t天气"),
    ("今天\u{3000}天气", "今天\u{3000}天气"),
    // trivial
    ("", ""), (" ", " "), (" 中 ", " 中 "), ("今天天气很好", "今天天气很好"),
]

@Suite struct CJKSpacingTests {
    @Test(arguments: spacingCases)
    func spacing(input: String, expected: String) {
        let once = CJKSpacing.apply(input)
        #expect(once == expected)
        #expect(CJKSpacing.apply(once) == once, "not idempotent")
    }

    @Test(arguments: removalCases)
    func removal(input: String, expected: String) {
        let once = CJKSpacing.remove(input)
        #expect(once == expected)
        #expect(CJKSpacing.remove(once) == once, "not idempotent")
    }

    @Test(arguments: betweenCJKCases)
    func removalBetweenCJK(input: String, expected: String) {
        let once = CJKSpacing.removeBetweenCJK(input)
        #expect(once == expected)
        #expect(CJKSpacing.removeBetweenCJK(once) == once, "not idempotent")
    }

    @Test(arguments: spacingCases)
    func removalUndoesSpacing(input: String, expected: String) {
        #expect(CJKSpacing.remove(expected) == CJKSpacing.remove(input))
    }
}
