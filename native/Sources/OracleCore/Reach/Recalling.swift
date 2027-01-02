import Foundation
import NaturalLanguage

// What somebody who sleeps has said about something, without waking it (Nat, 31 Dec 2026: "ask without wake"). Its conversations lie where they lay: the words of the question are looked for in them, on
// its own computer, and what fits best comes back as it was said. No model reads it, so it costs no tokens; whoever wants an answer made for them wakes it.

/// one thing that was said
public struct Passage: Codable, Equatable, Identifiable, Sendable {
  public var id: String
  /// the person said it, not the oracle
  public var isPerson: Bool
  /// ms
  public var at: Double
  public var text: String
  /// in this conversation; else in an earlier one in the same folder
  public var isHere: Bool
  public init(id: String, isPerson: Bool, at: Double, text: String, isHere: Bool) { (self.id, self.isPerson, self.at, self.text, self.isHere) = (id, isPerson, at, text, isHere) }
}
/// what was found, the best first. words: what was looked for; talks: in so many conversations
public struct Recall: Codable, Equatable, Sendable {
  public var found: [Passage], words: [String], talks: Int
  public init(found: [Passage], words: [String], talks: Int) { (self.found, self.words, self.talks) = (found, words, talks) }
}
struct DoorRecall: Codable, Sendable { var id: String, words: String }

public enum Recalling {
  /// words that every sentence has, and that tell nothing about what is asked
  static let empty: Set<String> = Set("""
    the a an of to in on at is are was were be do did does how what why when who where which it that this and or for with we you i me my our can could should would have has had not no yes please about
    ครับ ค่ะ คะ นะ จ้ะ ที่ และ หรือ ใน ของ ให้ ได้ ไหม มั้ย ยังไง อย่างไร อะไร ทำไม เมื่อไหร่ ใคร เรา ผม ฉัน คุณ มัน นี้ นั้น นี่ นั่น เป็น อยู่ คือ มี ไม่ แล้ว ก็ จะ ว่า กับ จาก ถึง หน่อย บ้าง ไป มา ไว้ เคย ตอน กัน อัน ตัว ซึ่ง โดย เพื่อ ขอ ช่วย บอก
    """.split(whereSeparator: \.isWhitespace).map(String.init))
  /// The words of a question that are worth looking for. Thai has no spaces: the system knows where its words end
  public static func words(_ q: String) -> [String] {
    let t = NLTokenizer(unit: .word), q = q.precomposedStringWithCanonicalMapping.lowercased()
    t.string = q
    var all: [String] = []
    t.enumerateTokens(in: q.startIndex..<q.endIndex) { r, _ in
      let w = String(q[r])
      if w.count > 1, !empty.contains(w), !all.contains(w), w.contains(where: { $0.isLetter || $0.isNumber }) { all.append(w) }
      return all.count < 12
    }
    let whole = q.trimmingCharacters(in: .whitespacesAndNewlines)
    return all.isEmpty && !whole.isEmpty ? [String(whole.prefix(60))] : all
  }
  /// the part of a long text where most of the words stand together, and where they stand in it
  public static func part(_ text: String, _ words: [String], _ most: Int = 240) -> (text: String, isCut: Bool) {
    let flat = text.split(whereSeparator: \.isWhitespace).joined(separator: " "), t = flat as NSString
    guard t.length > most else { return (flat, false) }
    var at: [(place: Int, word: Int)] = []
    for (n, w) in words.enumerated() {
      var from = 0
      while from < t.length {
        let r = t.range(of: w, options: [.caseInsensitive, .diacriticInsensitive], range: NSRange(location: from, length: t.length - from))
        guard r.location != NSNotFound, r.length > 0 else { break }
        at.append((r.location, n)); from = r.location + r.length
      }
    }
    at.sort { $0.place < $1.place }
    // (a window goes along all of them once: where the most different ones are in it)
    var inside = [Int](repeating: 0, count: words.count), many = 0, best = (many: 0, from: 0, to: 0), last = 0
    for i in at.indices {
      if inside[at[i].word] == 0 { many += 1 }
      inside[at[i].word] += 1
      while at[i].place - at[last].place > most - 60 { inside[at[last].word] -= 1; if inside[at[last].word] == 0 { many -= 1 }; last += 1 }
      // (as few of those that say the same again as there can be)
      while inside[at[last].word] > 1 { inside[at[last].word] -= 1; last += 1 }
      if many > best.many || many == best.many && at[i].place - at[last].place < best.to - best.from { best = (many, at[last].place, at[i].place) }
    }
    // (they stand in the middle of it, and no letter is cut from the marks over it)
    let start = max(0, min((best.from + best.to) / 2 - most / 2, t.length - most)), r = t.rangeOfComposedCharacterSequences(for: NSRange(location: start, length: most))
    return ((r.location > 0 ? "…" : "") + t.substring(with: r) + (r.location + r.length < t.length ? "…" : ""), true)
  }
}

extension Scripts {
  /// (as it stands in the script, where perl wants it so)
  static let recalls = #"\@\@RECALLED"#
  /// words: in hex, so that nothing in them means anything to a shell
  static func recall(_ talk: String, _ words: [String], most: Int = 24) -> String {
    #"""
    exec perl -e '
      use JSON::PP; alarm 40;
    """# + "\n" + talks + #"""
      my ($s, $most, @w) = @ARGV; @w = map { pack "H*", $_ } @w;
      my ($f, $kind) = talk($s); unless ($f) { print "\@\@NONE\n"; exit } my ($cx, $omp) = ($kind eq "codex", $kind eq "omp");
      # its own conversation first, then the others in that folder, the newest first, as far as it goes in a few seconds
      my ($dir) = $f =~ m{(.*)/}; my @all = ($f, $cx ? () : sort { (stat $b)[9] <=> (stat $a)[9] } grep { $_ ne $f } glob("$dir/*.jsonl"));
      # (an English word begins where a word begins, and a short one ends there, too: "id" does not stand in "did". Before it there may be a \n as it is written in the file. Thai knows no such borders)
      sub looks { my ($w) = @_; $w =~ /^[\x00-\x7f]+$/ ? length $w > 3 ? qr/(?:(?<![A-Za-z0-9])|(?<=\\[nrt]))\Q$w\E/i : qr/(?:(?<![A-Za-z0-9])|(?<=\\[nrt]))\Q$w\E(?![A-Za-z0-9])/i : qr/\Q$w\E/ }
      my @re = map { looks($_) } @w; my $any = join "|", @re; $any = qr/$any/; my ($n, $talks, @hits, @df) = (0, 0); @df = (0) x @w;
      FILE: for my $i (0 .. $#all) {
        last if time - $^T > 12; open my $h, "<", $all[$i] or next; $talks++; my $at = 0;
        while (my $l = <$h>) {
          my $p = $at; $at += length $l; next if length $l > 600_000;
          my $is = $omp ? index($l, "\"type\":\"message\"") >= 0 && index($l, "\"type\":\"text\"") >= 0 && $l =~ /"role":"(?:user|assistant)"/ && $l !~ /"synthetic":true|"attribution":"agent"/
            : $cx ? index($l, "\"type\":\"message\"") >= 0 || index($l, "\"type\":\"agent_message\"") >= 0 || index($l, "\"type\":\"user_message\"") >= 0
            : index($l, "\"type\":\"assistant\"") >= 0 ? index($l, "\"type\":\"text\"") >= 0 : index($l, "\"type\":\"user\"") >= 0 && index($l, "\"tool_use_id\"") < 0;
          next unless $is; $n++; last FILE if !($n % 500) && time - $^T > 20;
          next unless $l =~ $any; next if index($l, "\"isSidechain\":true") >= 0 || index($l, "\"isMeta\":true") >= 0;
          my $m = 0; for (0 .. $#re) { if ($l =~ $re[$_]) { $m |= 1 << $_; $df[$_]++ } }
          push @hits, [$i, $p, $m];
        }
      }
      # (a word that is seldom says more than one that stands everywhere; of two that say the same the newer one)
      my @idf = map { 0.2 + log(($n + 2) / ($_ + 1)) } @df; my $k = 0;
      my $worth = sub { my $v = 0; for (0 .. $#idf) { $v += $idf[$_] if $_[0] & 1 << $_ } $v };
      for (@hits) { $_->[3] = $worth->($_->[2]) + 0.4 * ($_->[0] ? 0 : ++$k / @hits) }
      my @best = sort { $b->[3] <=> $a->[3] } @hits; splice @best, 60 if @best > 60;
      my @wide = map { my $x = $_; utf8::decode($x); looks($x) } @w; my (%seen, @out);
      for (@best) {
        my ($i, $p, undef, $v) = @$_; open my $h, "<", $all[$i] or next; seek $h, $p, 0; my $o = eval { decode_json(scalar <$h>) } or next;
        my $x = $cx ? $o->{payload} : $o->{message}; my $c = ref $x eq "HASH" ? $x->{content} // $x->{message} : undef; my $who = $cx ? ($x->{role} // ($x->{type} eq "user_message" ? "user" : "assistant")) : $omp ? $x->{role} : $o->{type};
        my $t = ref $c eq "ARRAY" ? join "\n", map { $_->{text} // "" } grep { ref $_ eq "HASH" && ($_->{type} // "") =~ /text$/ } @$c : $c // "";
        next if ref $t || $t !~ /\S/ || $t =~ /^\s*(<|Caveat:|\[Request interrupted|This session is being continued|Another Claude session sent a message)/;
        my $m = 0; for (0 .. $#wide) { $m |= 1 << $_ if $t =~ $wide[$_] } next unless $m;
        (my $same = substr $t, 0, 200) =~ s/\s+//g; next if $seen{$same}++ || $seen{$o->{uuid} // ($omp ? $o->{id} : undef) // "-$p"}++;
        # (of a very long one the part around the word that says most)
        if (length $t > 6000) { my ($j) = sort { $idf[$b] <=> $idf[$a] } grep { $m & 1 << $_ } 0 .. $#wide; my $x = $t =~ $wide[$j] ? $-[0] : 0; $t = ($x > 2500 ? "\x{2026}" . substr($t, $x - 2500, 6000) : substr $t, 0, 6000) }
        push @out, [$worth->($m) + $v / 100, { id => $o->{uuid} // ($omp ? $o->{id} : undef) // "$i-$p", role => $who, when => $o->{timestamp} // "", text => $t, here => $i ? 0 : 1 }];
      }
      @out = sort { $b->[0] <=> $a->[0] } @out; splice @out, $most if @out > $most;
      print "\@\@RECALL ", encode_json($_->[1]), "\n" for @out; print "\@\@RECALLED $talks $n\n";
    '
    """# + " \(talk) \(most) \(words.map { $0.utf8.map { String(format: "%02x", $0) }.joined() }.joined(separator: " "))\n"
  }
}
extension Reading {
  /// nil: it is not there, or did not come to its end
  static func recall(_ d: Data, _ words: [String]) -> Recall? {
    struct Row: Decodable { var id: String, role: String, when: String, text: String, here: Int }
    var out: [Passage] = []
    for l in String(decoding: d, as: UTF8.self).split(separator: "\n") {
      if l.hasPrefix("@@RECALLED ") { return Recall(found: Array(out.prefix(8)), words: words, talks: l.split(separator: " ").dropFirst().first.flatMap { Int($0) } ?? 0) }
      guard l.hasPrefix("@@RECALL "), let r = try? JSONDecoder().decode(Row.self, from: Data(l.dropFirst(9).utf8)) else { continue }
      let isPerson = r.role == "user"
      // (much that stands there as the person's was put there by a machine: what other agents write, and what the app tells it)
      guard !isPerson || Self.isPerson(WireMessage(role: "user", uuid: r.id, blocks: [WireBlock(type: "text", text: r.text)])) else { continue }
      out.append(Passage(id: r.id, isPerson: isPerson, at: ms(r.when) ?? 0, text: r.text, isHere: r.here == 1))
    }
    return nil
  }
}
extension Reach {
  /// what was said there about these words. Nobody is woken, and nothing is written
  public func recall(_ s: String, _ question: String) async throws -> Recall {
    guard let b = body(s) else { throw PurrError(status: 404, message: "it is not there any more") }
    let words = Recalling.words(String(question.prefix(400)))
    guard !words.isEmpty, Scripts.isSession(b.session) else { throw PurrError(status: 400, message: "not understood") }
    guard let r = Reading.recall(try await shell.run(Scripts.recall(b.talk, words), in: b.account, wait: 45), words) else { throw PurrError(status: 404, message: "it is not there any more") }
    return r
  }
}
