/// "What is left" is fed by the status line of Claude Code, and by nobody else. This is the line for its script (docs/design-lab.md, "plan-left": the same letters; scripts/plugins.sh compares them).
/// It hands over only what is new, and waits for nothing
public enum PlanLine {
  public static let id = "plan-left"
  public static func who(_ lang: String) -> String { lang == "th" ? "status line ของ Claude Code เป็นคนส่งมา" : "The status line of Claude Code brings it" }
  public static let words = ##"""
  # Oracle Desk, "What is left": put this into the script of your status line, after input="$(cat)"
  l="$(jq -c '.rate_limits // {} | {five_hour, seven_day} | with_entries(select(.value))' <<< "$input")"; f="$TMPDIR/plan-left-$(jq -r '.session_id // "x"' <<< "$input")"; [ "$l" = "{}" ] || [ "$l" = "$(cat "$f" 2> /dev/null)" ] || { echo "$l" > "$f"; { desk plugin call plan-left set "$l" || { sleep 60; : > "$f"; }; } > /dev/null 2>&1 & }

  """##
}
