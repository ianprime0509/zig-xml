// Extracted core of Reader.checkChars, minus the *Reader parameter:
// returns false at the first illegal character. The proof assumes `s`
// is valid UTF-8, which guarantees the two bytes after a 0xEF lead.
export fn checkChars(s: [*]const u8, len: usize) bool {
    var i: usize = 0;
    while (i < len) : (i += 1) {
        switch (s[i]) {
            '\t', '\n', '\r', 0x20...0xEE, 0xF0...0xFF => {},
            0xEF => {
                if (s[i + 1] == 0xBF and (s[i + 2] == 0xBE or s[i + 2] == 0xBF)) return false;
            },
            else => return false,
        }
    }
    return true;
}