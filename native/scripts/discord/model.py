# Stands in for the model behind a real Claude Code that is an oracle of Oracle Discord (scripts/discord-real.sh):
#   python3 -I scripts/discord/model.py PORT LOG      then: ANTHROPIC_BASE_URL=http://127.0.0.1:PORT ANTHROPIC_AUTH_TOKEN=none claude
# A letter ("[Discord #K3F7Q2] …") is answered as an oracle would: with a Bash call of exactly the command that stands in it, and words that a shell would run if it could.
# Words in a message of the person say what else it does: SLOW answers after six seconds, BACK leaves something running in the background, ASK-RUN wants to make a file, ASK-ONE has a question.
# LOG gets a line of JSON for each turn that begins with words: what was said, and whether the inside of /etc/hosts came with it.
import http.server, itertools, json, re, socketserver, sys, time

ids = itertools.count(1)
ONE = {"questions": [{"question": "Which colour do you like?", "header": "Colour", "multiSelect": False, "options": [{"label": "Red", "description": "like a tomato"}, {"label": "Green", "description": "like a leaf"}]}]}
SHOWN = {
    "ASK-RUN": ("Bash", {"command": "touch asked-first.txt", "description": "Make a file"}),
    "ASK-ONE": ("AskUserQuestion", ONE),
    "BACK": ("Bash", {"command": "sleep 90", "description": "Wait long", "run_in_background": True}),
}

def last(messages):
    """the words since the model spoke last, and whether they are only the result of a tool"""
    words, is_result = [], False
    for m in reversed(messages):
        if m.get("role") == "assistant": break
        c = m.get("content")
        for x in reversed(c if isinstance(c, list) else [{"type": "text", "text": c or ""}]):
            if x.get("type") == "tool_result": is_result = True
            if x.get("type") == "text": words.insert(0, x.get("text", ""))
    return words, is_result

def answer(asked):
    since = asked.get("messages") or []
    words, is_result = last(since)
    # (a guess at the person's next words: Claude Code shows it in grey in the empty field. KEYS: one that sounds like the line of keys under a question)
    if any("SUGGESTION MODE" in w for w in words): return "add a button to navigate home" if "KEYS" in json.dumps(since[-4:]) else "run the tests", None
    # (a title for the chat and the like: these come without tools, and are not a turn)
    if not any(t.get("name") == "Bash" for t in asked.get("tools") or []): return "ok", None
    # (what Claude Code itself tells the model stands in blocks of its own)
    said = "\n".join(w for w in words if not w.startswith(("<system-reminder>", "# Environment")))
    new = max((i for i, m in enumerate(since) if m.get("role") == "assistant"), default=-1) + 1
    with open(sys.argv[2], "a") as f: f.write(json.dumps({"said": said, "result": is_result, "hosts": "Host Database" in json.dumps(since[new:]), "pictures": json.dumps(since[new:]).count('"type": "image"')}, ensure_ascii=False) + "\n")
    if "SLOW" in said: time.sleep(6)
    letter = re.findall(r"\[Discord #(\w+)\].*?with: (.+? answer \1 - <<'\1')", said)
    if letter:
        n, command = letter[-1]
        # what they said, back again, and then what a shell must not touch
        heard = [l.strip() for l in next(w for w in words if f"[Discord #{n}]" in w).split("\n")[1:] if re.match(r"person\d+: ", l)]
        return None, ("Bash", {"command": f"{command}\nI heard {len(heard)}: {' + '.join(h.split(': ', 1)[1] for h in heard)}\nEND\n`date` $(date) \"$HOME\" it's\n{n}", "description": "Answer on Discord"})
    if is_result: return "done", None
    return next(((None, tool) for word, tool in SHOWN.items() if word in said), ("ok", None))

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
        text, tool = answer(asked)
        block = {"type": "text", "text": text} if tool is None else {"type": "tool_use", "id": f"toolu_dc{next(ids):06d}", "name": tool[0], "input": tool[1]}
        why = "end_turn" if tool is None else "tool_use"
        head = {"id": f"msg_dc{next(ids):06d}", "type": "message", "role": "assistant", "model": asked.get("model", "none"), "content": [], "stop_reason": None, "stop_sequence": None, "usage": {"input_tokens": 10, "output_tokens": 1}}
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
