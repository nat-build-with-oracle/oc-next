import Foundation
@testable import OracleCore

/// What the net takes out of the words that go to a friend, and what it must leave alone. (All of it is made up)
@MainActor func net() {
  part("the net under the words")
  let s = ShareScrub(), h32 = String(repeating: "0a1b2c3d", count: 4), b40 = String(repeating: "aB3/x", count: 8)
  let caught: [(String, String)] = [("sk-ant-" + String(repeating: "x1", count: 12), "x1x1"), ("whsec_" + String(repeating: "aB3", count: 8), "aB3"), ("SG." + String(repeating: "aB3", count: 7) + "." + String(repeating: "cD4", count: 14), "cD4"), ("AC" + h32, "0a1b"), ("SK" + h32, "0a1b"),
    ("AWS Secret Access Key: \(b40)", "aB3"), ("aws_secret_access_key = \(b40)", "aB3"), ("secret access key \(b40) goes there", "aB3"), ("the password is hunter2, try it", "hunter2"), ("Password was \"correct horse\"? no: password is \"correct-horse\"", "correct-horse"), ("My PIN is 4821.", "4821"),
    ("รหัสผ่านคือ hunter2 นะ", "hunter2"), ("รหัสคือ 4821 ลองดู", "4821"), ("รหัสผ่าน: hunter2x", "hunter2x"), ("password: hunter2x", "hunter2x"), ("DB_PASSWORD=correcthorse", "correcthorse"), ("\"token\": \"a1b2c3d4e5\"", "a1b2"), ("password: 482913", "482913"),
    ("it runs on studio.local now", "studio"), ("ssh kim@attic.lan", "attic"), ("http://db.garden.internal:5432/x", "garden"), ("printer.home.arpa.", "printer"), ("at fd12:3456:789a::1 or fe80::1c2:3ff:fe4a:5b6c", "3456"), ("fe80::1", "fe80"), ("fc00:1:2:3:4:5:6:7", "fc00"), ("studio.example.ts.net", "studio"), ("192.168.1.20", "192.168")]
  let missed = caught.filter { s.text($0.0).contains($0.1) }.map(\.0); check("the usual keys, a password in a sentence, private names and addresses are out", missed.isEmpty, "\(caught.count) tried\(missed.isEmpty ? "" : ", still there: \(missed)")")
  let plain = ["The password is wrong, try again.", "Your password is required to go on.", "The password is stored in 1Password.", "A password is 12 characters long here.", "The password is 8 to 16 characters.", "Password: required", "Password: must have a number", "Is the PIN 4 digits or 6?", "My PIN is 4 digits.", "The token is expired, sign in again.", "This token is base64 encoded.",
    "Token: expired yesterday", "Tokens: 1200000 used this week", "We used 48000 tokens today.", "The tokenizer: sentencepiece", "Secretary: Somchai Jaidee", "The secret of good bread is time.", "Read the API key docs: https://docs.example.com/keys", "credentials: 'include' in fetch", "Put it into .env.local and settings.local.json.", "It lies in ~/.local/bin on every Mac.", "The local network is slow, the internal one is fine.",
    "Meet at 10:30, room fd12.", "Facade: ready. Fade: 0.3s", "Our address is 12 Garden Road.", "รหัสผ่านต้องยาวอย่างน้อย 12 ตัวอักษร", "รหัสผ่าน: ต้องมีตัวเลขด้วยอย่างน้อยหนึ่งตัว", "รหัสผ่านคืออะไร ลืมไปแล้ว", "รหัสผ่านคือสิ่งที่ห้ามส่งในแชท", "token หมดอายุแล้ว ขอใหม่ได้เลย", "ใช้ token ไป 1200000 ตัวในสัปดาห์นี้", "ที่อยู่ของร้านคือ 99/1 ถนนสุขุมวิท", "รหัสไปรษณีย์คือ 10110 กรุงเทพ", "PIN คือเลขที่กดหน้าประตู", "The clock says 12:34:56 and the build is v26.12.31."]
  let hurt = plain.filter { s.text($0) != $0 }.map { "\($0) -> \(s.text($0))" }; check("\(plain.count) ordinary sentences about passwords, tokens and addresses lose nothing", hurt.isEmpty, hurt.joined(separator: " | "))
}
