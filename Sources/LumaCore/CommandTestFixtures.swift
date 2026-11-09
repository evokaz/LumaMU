import Foundation

public enum CommandTestFixtures {
    public static func payload(for kind: String) -> String? {
        switch kind.lowercased() {
        case "ansi":
            return "\r\n\u{1B}[0;1;37;44m ANSI color test \r\n\u{1B}[0;31;40m31 - Red \u{1B}[0;32;40m32 - Green \u{1B}[0;34;40m34 - Blue\r\n\u{1B}[0;38;5;208m256-color orange \u{1B}[0;38;2;40;180;255mtrue-color\r\n\u{1B}[0mResetting back to defaults\r\n"
        case "html":
            return "<font face=\"Cambria\" size=\"16\">Text <b><font color='#FF0000'>red</font></b> <icon information>Info"
        case "emoji":
            return "This is a dog face 🐶, a rocket 🚀, and a smile 🙂.\r\n"
        case "international":
            return "English: I can eat glass and it doesn't hurt me.\r\nChinese: 我能吞下玻璃而不伤身体。\r\nGreek: Μπορώ να φάω σπασμένα γυαλιά χωρίς να πάθω τίποτα.\r\n"
        case "utf8":
            return "Valid 2 Octet Sequence \u{00F1}\r\nInvalid 2 Octet Sequence \u{FFFD}(\r\nValid 3 Octet Sequence ₡\r\nValid 4 Octet Sequence 𐌼\r\n"
        case "osc8":
            return "\r\nOSC 8 links: \u{1B}]8;;https://example.com\u{07}web (BEL)\u{1B}]8;;\u{07} | \u{1B}]8;;ftp://ftp.example.com\u{1B}\\ftp (ST)\u{1B}]8;;\u{1B}\\ | \u{1B}]8;;send:look\u{07}send look\u{1B}]8;;\u{07} | \u{1B}]8;;prompt:look%20north\u{1B}\\prompt input\u{1B}]8;;\u{1B}\\\r\n"
        default: return nil
        }
    }
}
