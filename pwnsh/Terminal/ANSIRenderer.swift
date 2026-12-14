import SwiftUI

struct ANSIPalette: Identifiable, Equatable {
    let id: String
    let name: String
    var foreground: Color
    var background: Color
    var black: Color
    var red: Color
    var green: Color
    var yellow: Color
    var blue: Color
    var magenta: Color
    var cyan: Color
    var white: Color
    var gray: Color

    static func == (a: ANSIPalette, b: ANSIPalette) -> Bool { a.id == b.id }
}

extension ANSIPalette {
    static let classic = ANSIPalette(
        id: "classic", name: "Classic Green",
        foreground: Color(red: 0.86, green: 0.87, blue: 0.87),
        background: Color(red: 0.07, green: 0.08, blue: 0.09),
        black: Color(white: 0.0),
        red: Color(red: 0.90, green: 0.33, blue: 0.31),
        green: Color(red: 0.42, green: 0.78, blue: 0.42),
        yellow: Color(red: 0.85, green: 0.72, blue: 0.35),
        blue: Color(red: 0.38, green: 0.60, blue: 0.92),
        magenta: Color(red: 0.78, green: 0.47, blue: 0.84),
        cyan: Color(red: 0.36, green: 0.76, blue: 0.80),
        white: Color(white: 0.92),
        gray: Color(white: 0.5))

    static let amber = ANSIPalette(
        id: "amber", name: "Amber CRT",
        foreground: Color(red: 0.95, green: 0.75, blue: 0.30),
        background: Color(red: 0.06, green: 0.05, blue: 0.03),
        black: Color(white: 0.0),
        red: Color(red: 0.92, green: 0.45, blue: 0.25),
        green: Color(red: 0.80, green: 0.74, blue: 0.30),
        yellow: Color(red: 0.96, green: 0.82, blue: 0.40),
        blue: Color(red: 0.70, green: 0.62, blue: 0.35),
        magenta: Color(red: 0.90, green: 0.60, blue: 0.40),
        cyan: Color(red: 0.85, green: 0.70, blue: 0.35),
        white: Color(red: 0.98, green: 0.88, blue: 0.55),
        gray: Color(red: 0.55, green: 0.45, blue: 0.25))

    static let mono = ANSIPalette(
        id: "mono", name: "Mono",
        foreground: Color(white: 0.90),
        background: Color(white: 0.04),
        black: Color(white: 0.0),
        red: Color(white: 0.75),
        green: Color(white: 0.95),
        yellow: Color(white: 0.85),
        blue: Color(white: 0.70),
        magenta: Color(white: 0.80),
        cyan: Color(white: 0.88),
        white: Color(white: 1.0),
        gray: Color(white: 0.5))

    static let ocean = ANSIPalette(
        id: "ocean", name: "Ocean",
        foreground: Color(red: 0.80, green: 0.88, blue: 0.95),
        background: Color(red: 0.05, green: 0.08, blue: 0.12),
        black: Color(white: 0.0),
        red: Color(red: 0.90, green: 0.45, blue: 0.50),
        green: Color(red: 0.45, green: 0.82, blue: 0.70),
        yellow: Color(red: 0.85, green: 0.80, blue: 0.50),
        blue: Color(red: 0.42, green: 0.68, blue: 0.95),
        magenta: Color(red: 0.70, green: 0.60, blue: 0.95),
        cyan: Color(red: 0.40, green: 0.80, blue: 0.90),
        white: Color(white: 0.95),
        gray: Color(red: 0.45, green: 0.55, blue: 0.65))

    static let light = ANSIPalette(
        id: "light", name: "Paper",
        foreground: Color(red: 0.12, green: 0.13, blue: 0.14),
        background: Color(red: 0.96, green: 0.96, blue: 0.94),
        black: Color(white: 0.0),
        red: Color(red: 0.75, green: 0.18, blue: 0.16),
        green: Color(red: 0.16, green: 0.52, blue: 0.22),
        yellow: Color(red: 0.62, green: 0.48, blue: 0.08),
        blue: Color(red: 0.14, green: 0.38, blue: 0.78),
        magenta: Color(red: 0.56, green: 0.24, blue: 0.64),
        cyan: Color(red: 0.10, green: 0.52, blue: 0.56),
        white: Color(white: 0.20),
        gray: Color(white: 0.45))

    static let all: [ANSIPalette] = [classic, amber, mono, ocean, light]

    static func preset(id: String) -> ANSIPalette {
        all.first { $0.id == id } ?? classic
    }
}

enum ANSIRenderer {

    static func render(_ s: String, font: Font, palette: ANSIPalette) -> AttributedString {
        var out = AttributedString()
        var fg: Color = palette.foreground
        var bg: Color? = nil
        var bold = false
        var dim = false
        var italic = false
        var underline = false
        var strikethrough = false
        var inverse = false
        var i = s.startIndex
        var buffer = ""

        func flush() {
            guard !buffer.isEmpty else { return }
            var piece = AttributedString(buffer)
            var fgColor = dim ? palette.gray : fg
            var bgColor = bg
            if inverse {
                let tmp = fgColor
                fgColor = bgColor ?? palette.background
                bgColor = tmp
            }
            piece.foregroundColor = fgColor
            if let bgColor { piece.backgroundColor = bgColor }
            var f = font
            if bold && italic { f = f.weight(.bold).italic() }
            else if bold { f = f.weight(.bold) }
            else if italic { f = f.italic() }
            piece.font = f
            if underline { piece.underlineStyle = .single }
            if strikethrough { piece.strikethroughStyle = .single }
            out += piece
            buffer = ""
        }

        while i < s.endIndex {
            guard s[i] == "\u{001B}" else {
                let ch = s[i]
                if ch != "\u{07}" && ch != "\u{0E}" && ch != "\u{0F}" {
                    buffer.append(ch)
                }
                i = s.index(after: i)
                continue
            }

            let next = s.index(after: i)
            guard next < s.endIndex else { i = next; continue }

            switch s[next] {
            case "[":
                flush()
                var j = s.index(next, offsetBy: 1)
                var codeStr = ""
                while j < s.endIndex && !s[j].isLetter && s[j] != "@" {
                    codeStr.append(s[j])
                    j = s.index(after: j)
                }
                let final = j < s.endIndex ? s[j] : "m"
                if j < s.endIndex { j = s.index(after: j) }
                i = j
                switch final {
                case "m":
                    let codes = codeStr.split(separator: ";").map { Int($0) ?? 0 }
                    applyCodes(codes, palette: palette, fg: &fg, bg: &bg,
                               bold: &bold, dim: &dim, italic: &italic,
                               underline: &underline, strikethrough: &strikethrough,
                               inverse: &inverse)
                case "J", "K":
                    break
                case "H", "f":
                    break
                case "A", "B", "C", "D", "E", "F", "G":
                    break
                case "S", "T", "L", "M", "P", "@", "X":
                    break
                case "s", "u", "r", "h", "l", "n", "t", "c", "d":
                    break
                default:
                    break
                }

            case "]":
                flush()
                var j = s.index(next, offsetBy: 1)
                while j < s.endIndex {
                    if s[j] == "\u{07}" { j = s.index(after: j); break }
                    if s[j] == "\u{001B}" {
                        let k = s.index(after: j)
                        if k < s.endIndex && s[k] == "\\" {
                            j = s.index(after: k); break
                        }
                    }
                    j = s.index(after: j)
                }
                i = j

            case "(", ")", "*", "+":
                i = s.index(next, offsetBy: min(2, s.distance(from: next, to: s.endIndex)))

            default:
                i = s.index(after: next)
            }
        }
        flush()
        return out
    }

    private static let xterm256: [(Double, Double, Double)] = {
        var table = [(Double, Double, Double)]()
        table.append((0, 0, 0))
        table.append((0.67, 0, 0))
        table.append((0, 0.67, 0))
        table.append((0.67, 0.67, 0))
        table.append((0, 0, 0.67))
        table.append((0.67, 0, 0.67))
        table.append((0, 0.67, 0.67))
        table.append((0.67, 0.67, 0.67))
        table.append((0.33, 0.33, 0.33))
        table.append((1, 0.33, 0.33))
        table.append((0.33, 1, 0.33))
        table.append((1, 1, 0.33))
        table.append((0.33, 0.33, 1))
        table.append((1, 0.33, 1))
        table.append((0.33, 1, 1))
        table.append((1, 1, 1))
        let steps: [Double] = [0, 0.37, 0.53, 0.69, 0.84, 1.0]
        for r in 0..<6 { for g in 0..<6 { for b in 0..<6 {
            table.append((steps[r], steps[g], steps[b]))
        }}}
        for i in 0..<24 {
            let v = (Double(i) * 10 + 8) / 255.0
            table.append((v, v, v))
        }
        return table
    }()

    private static func color256(_ n: Int) -> Color {
        let i = max(0, min(255, n))
        let (r, g, b) = xterm256[i]
        return Color(red: r, green: g, blue: b)
    }

    private static func applyCodes(_ codes: [Int], palette: ANSIPalette,
                                   fg: inout Color, bg: inout Color?,
                                   bold: inout Bool, dim: inout Bool,
                                   italic: inout Bool, underline: inout Bool,
                                   strikethrough: inout Bool, inverse: inout Bool) {
        let list = codes.isEmpty ? [0] : codes
        var i = 0
        while i < list.count {
            let code = list[i]
            switch code {
            case 0:
                fg = palette.foreground; bg = nil
                bold = false; dim = false; italic = false
                underline = false; strikethrough = false; inverse = false
            case 1:  bold = true
            case 2:  dim = true
            case 3:  italic = true
            case 4:  underline = true
            case 7:  inverse = true
            case 9:  strikethrough = true
            case 21, 22: bold = false; dim = false
            case 23: italic = false
            case 24: underline = false
            case 27: inverse = false
            case 29: strikethrough = false

            case 30: fg = palette.black
            case 31: fg = palette.red
            case 32: fg = palette.green
            case 33: fg = palette.yellow
            case 34: fg = palette.blue
            case 35: fg = palette.magenta
            case 36: fg = palette.cyan
            case 37: fg = palette.white
            case 38:
                if let c = parseExtended(list, at: &i) { fg = c }
            case 39: fg = palette.foreground

            case 40: bg = palette.black
            case 41: bg = palette.red
            case 42: bg = palette.green
            case 43: bg = palette.yellow
            case 44: bg = palette.blue
            case 45: bg = palette.magenta
            case 46: bg = palette.cyan
            case 47: bg = palette.white
            case 48:
                if let c = parseExtended(list, at: &i) { bg = c }
            case 49: bg = nil

            case 90: fg = palette.gray
            case 91: fg = Color(red: 1, green: 0.33, blue: 0.33)
            case 92: fg = Color(red: 0.33, green: 1, blue: 0.33)
            case 93: fg = Color(red: 1, green: 1, blue: 0.33)
            case 94: fg = Color(red: 0.33, green: 0.33, blue: 1)
            case 95: fg = Color(red: 1, green: 0.33, blue: 1)
            case 96: fg = Color(red: 0.33, green: 1, blue: 1)
            case 97: fg = Color(white: 1)

            case 100: bg = palette.gray
            case 101: bg = Color(red: 1, green: 0.33, blue: 0.33)
            case 102: bg = Color(red: 0.33, green: 1, blue: 0.33)
            case 103: bg = Color(red: 1, green: 1, blue: 0.33)
            case 104: bg = Color(red: 0.33, green: 0.33, blue: 1)
            case 105: bg = Color(red: 1, green: 0.33, blue: 1)
            case 106: bg = Color(red: 0.33, green: 1, blue: 1)
            case 107: bg = Color(white: 1)

            default: break
            }
            i += 1
        }
    }

    private static func parseExtended(_ list: [Int], at i: inout Int) -> Color? {
        guard i + 1 < list.count else { return nil }
        let mode = list[i + 1]
        if mode == 5, i + 2 < list.count {
            let n = list[i + 2]
            i += 2
            return color256(n)
        } else if mode == 2, i + 4 < list.count {
            let r = Double(max(0, min(255, list[i + 2]))) / 255.0
            let g = Double(max(0, min(255, list[i + 3]))) / 255.0
            let b = Double(max(0, min(255, list[i + 4]))) / 255.0
            i += 4
            return Color(red: r, green: g, blue: b)
        }
        return nil
    }
}
