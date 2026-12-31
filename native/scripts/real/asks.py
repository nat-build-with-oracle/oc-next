# Stands in for the model behind a real Claude Code, so that it shows the questions we want to see (scripts/asks.sh):
#   python3 -I scripts/real/asks.py PORT LOG      then: ANTHROPIC_BASE_URL=http://127.0.0.1:PORT ANTHROPIC_AUTH_TOKEN=none claude
# ASK-ONE, ASK-MANY, ASK-TWO, ASK-MIX, ASK-RUN, ASK-CLOCK, ASK-NUMBERS or ASK-NUMBOX in a message says which. What Claude Code sends back for an answer goes into LOG, and so does what
# comes with a message that has pictures. SLOW in a message: the answer takes six seconds. What comes by a channel (channel/check-real.sh) is answered with the channel's own tool.
import http.server, itertools, json, re, socketserver, sys, time

ids = itertools.count(1)
def question(text, name, several, *options): return {"question": text, "header": name, "multiSelect": several, "options": [{"label": a, "description": b} for a, b in options]}
COLOUR = ("Which colour do you like?", "Colour", False, ("Red", "like a tomato"), ("Green", "like a leaf"), ("Blue", "like the sky"))
FRUIT = ("Which fruits do you like?", "Fruits", True, ("Apple", "crisp"), ("Mango", "sweet"), ("Durian", "strong"))
ONE_FRUIT = ("Which fruit do you like?", "Fruit", False, *FRUIT[3:])
SHOWN = {
    "ASK-ONE": ("AskUserQuestion", {"questions": [question(*COLOUR)]}),
    "ASK-MANY": ("AskUserQuestion", {"questions": [question(*FRUIT)]}),
    "ASK-TWO": ("AskUserQuestion", {"questions": [question(*COLOUR), question(*ONE_FRUIT)]}),
    "ASK-MIX": ("AskUserQuestion", {"questions": [question(*FRUIT), question(*COLOUR)]}),
    # (words that look like choices and like the keys under them)
    "ASK-NUMBERS": ("AskUserQuestion", {"questions": [question("Two plans:\n1. the short one\n2. the long one\nWhich do you want to confirm?", "Plans", False, ("1. short", "enter to confirm is what you press\n2. and this is a second line"), ("2. long", "easy to navigate"), ("None", "esc to cancel, they say"))]}),
    "ASK-NUMBOX": ("AskUserQuestion", {"questions": [question("Two lists:\n1. the short one\n2. the long one", "Lists", True, ("1. few", "2. a line that looks like a choice"), ("2. many", "esc to cancel, they say"), ("Neither", ""))]}),
    # (Claude Code cannot tell what this one does, asks in every mode, and counts down to a no)
    "ASK-CLOCK": ("Bash", {"command": 'F=$(echo counted); for f in ${(f)F}; do echo "=== $f" | cut -c1-230 | head -70; done; ' + "; ".join(f"echo a line that makes this command long enough to be opened first {i}" for i in range(8)), "description": "Count something"}),
    "ASK-RUN": ("Bash", {"command": "touch asked-first.txt", "description": "Make a file"}),
}

def note(line):
    with open(sys.argv[2], "a") as f: f.write(line.replace("\n", " ") + "\n")

def answer(messages):
    """the newest words of the person decide; else a result has come, and it is said again"""
    words, heard, pictures = "", None, []
    # (reminders follow as messages of their own, and a question that was closed lies before the next words)
    for m in reversed(messages[-40:]):
        if m.get("role") == "assistant": break
        c = m.get("content")
        for x in reversed(c if isinstance(c, list) else [{"type": "text", "text": c or ""}]):
            if x.get("type") == "tool_result" and heard is None and "ASK-" not in words:
                r = x.get("content")
                heard = r if isinstance(r, str) else " ".join(y.get("text", "") for y in r or [])
            # (what Claude Code tells of its own accord is not for a log)
            if x.get("type") == "text" and not x.get("text", "").startswith("<system-reminder>"): words = x.get("text", "") + " " + words
            if x.get("type") == "image": pictures.insert(0, x["source"]["media_type"])
    if "SLOW" in words: time.sleep(6)
    if pictures and heard is None:
        note(f"SAW {len(pictures)} {' '.join(pictures)} {words}")
        return f"I see {len(pictures)}", None
    # (by a channel: who asks there does not see this terminal)
    came = re.findall(r'<channel source="plugin:(\w+):(\w+)"([^>]*)>', words)
    if came and "ASK-" not in words:
        ids, chat = [i for _, _, a in came for i in re.findall(r'\bmessage_id="(\w+)"', a)], re.search(r'\bchat_id="(\w+)"', came[-1][2])
        note("CHANNEL " + " ".join(ids))
        return None, (f"mcp__plugin_{came[-1][0]}_{came[-1][1]}__reply", {"chat_id": chat[1] if chat else "", "text": "I heard " + " ".join(ids)})
    if heard is not None:
        note("HEARD " + heard)
        return "HEARD " + heard[:300], None
    return next(((None, tool) for word, tool in SHOWN.items() if word in words), ("ok", None))

class Model(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    def log_message(self, *a): pass
    def say(self, value):
        body = json.dumps(value).encode()
        self.send_response(200); self.send_header("Content-Type", "application/json"); self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body)
    def do_GET(self): self.say({"data": [], "has_more": False})
    def do_HEAD(self): self.send_response(200); self.send_header("Content-Length", "0"); self.end_headers()
    def do_POST(self):
        body = self.rfile.read(int(self.headers.get("Content-Length") or 0))
        if "count_tokens" in self.path: return self.say({"input_tokens": 10})
        if "/v1/messages" not in self.path: return self.say({})
        asked = json.loads(body)
        text, tool = answer(asked.get("messages") or [])
        block = {"type": "text", "text": text} if tool is None else {"type": "tool_use", "id": f"toolu_ask{next(ids):06d}", "name": tool[0], "input": tool[1]}
        why = "end_turn" if tool is None else "tool_use"
        head = {"id": f"msg_ask{next(ids):06d}", "type": "message", "role": "assistant", "model": asked.get("model", "none"), "content": [], "stop_reason": None, "stop_sequence": None, "usage": {"input_tokens": 10, "output_tokens": 1}}
        if not asked.get("stream"): return self.say({**head, "content": [block], "stop_reason": why})
        self.send_response(200); self.send_header("Content-Type", "text/event-stream"); self.send_header("Connection", "close"); self.end_headers()
        self.close_connection = True
        def event(kind, **more): self.wfile.write(f"event: {kind}\ndata: {json.dumps({'type': kind, **more})}\n\n".encode()); self.wfile.flush()
        event("message_start", message=head)
        event("content_block_start", index=0, content_block={"type": "text", "text": ""} if tool is None else {**block, "input": {}})
        event("content_block_delta", index=0, delta={"type": "text_delta", "text": text} if tool is None else {"type": "input_json_delta", "partial_json": json.dumps(block["input"])})
        event("content_block_stop", index=0)
        event("message_delta", delta={"stop_reason": why, "stop_sequence": None}, usage={"output_tokens": 20})
        event("message_stop")

class Server(socketserver.ThreadingMixIn, http.server.HTTPServer): daemon_threads = True; allow_reuse_address = True
Server(("127.0.0.1", int(sys.argv[1])), Model).serve_forever()
