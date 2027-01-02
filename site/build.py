#!/usr/bin/env python3
"""site/page.html and the words below become site/pub/index.html (English) and site/pub/th/index.html (Thai). Run it after a change: python3 site/build.py"""
import html, json, pathlib
here = pathlib.Path(__file__).parent
HOME = "https://desk.buildwithoracle.com/"
li = lambda *a: "".join(f"<li>{x}</li>" for x in a)
# one step: what to do, how, what to type (if anything), and how one sees that it worked
CLAUDE = "https://claude.com/product/claude-code"
step = lambda t, p, sees, *code: f"<li><div><h3>{t}</h3><p>{p}</p>" + "".join(f"<button type=\"button\" class=\"type\"><code>{html.escape(c)}</code></button>" for c in code) + f"<p class=\"sees\"><span>{sees}</span></p></div></li>"
odd = lambda *a: "".join(f"<div><dt>{q}</dt><dd>{x}</dd></div>" for q, x in a)
film = lambda f, about: f'<figure class="film"><video controls playsinline preload="none" poster="../a/{f}.webp" width="1280" height="720" src="../a/{f}.mp4" aria-label="{about}"></video><figcaption>{about}</figcaption></figure>'
# (herdr's own installer leaves PATH alone, so the second line brings the folder along: a new Terminal would not find herdr. Oracle Desk shows the same two; native/scripts/setup-line.py types them)
HERDR = ("curl -fsSL https://herdr.dev/install.sh | sh", 'PATH="$HOME/.local/bin:/opt/homebrew/bin:$PATH" herdr')
ZIP = "https://github.com/nat-build-with-oracle/oc-next/releases"
# the public release that the buttons fetch. (GitHub's own "latest" leaves out what is marked as a pre-release, and all of ours are: after a release this line is changed)
REL = "v26.12.31-alpha.1808"
FILE = f"{ZIP}/download/{REL}/Oracle-Desk-mac-arm64.zip"
W = {"en": dict(
  root="", path="", other="th/", other_lang="th", other_name="ไทย",
  title="Oracle Desk: see which of your AIs is waiting for you", about="All your AI agents on every Mac, on one page. See who works, who waits for you, and answer. Free and open source.",
  nav_install="Install", h1="One of your AIs is waving. Which one?", lead="Oracle Desk shows every AI agent on all your computers on one page: who is at work, who rests, and who waits for you.",
  download="Download for Mac", bring="Free. For a Mac with Apple silicon and macOS 26 or later. It works with <a href=\"#setup\">herdr and Claude Code</a>; the steps are below.", let_ai="Let your AI install it", crew="Six agents. Press the one that waves", works="at work", rests="asleep", needs="waiting for you",
  stage=dict(names=["Pim", "Mali", "Tide", "Nok", "River", "Solis"], works="at work", rests="asleep", needs="waiting for you", glad="glad", woke="I am up. On to the next thing.",
    does=["Sorting the photos of the garden.", "Writing the shopping list.", "Checking last night's backup.", "Fixing the watering plan.", "Reading 214 pages about ovens.", "Counting the sun for tomorrow."],
    asks=[["The tests pass. Shall I publish it?", "Yes, go on", "Wait a little"], ["I found two ways. The short one?", "The short one", "The careful one"], ["May I delete the old copy?", "Keep it", "Yes"]]),
  f1="Everybody on one page", f1p="Every computer, every team, every session. A ring turns while somebody works. Orange means they need a word from you.", f1a="Oracle Desk on an iPad: 38 sessions on 4 computers, and those at work in a row",
  r="A room for the ones who work together", rp="Agents that sit together in herdr share a room. Read all their chats side by side, and write once to everybody in it. When the day is over, let the whole room sleep and wake it again with one press.", ra="A room with four agents: their chats side by side, and one field under them that goes to all four",
  f2="Hold a face", f2p="What you can do springs up around it: chat, look at its screen, give it work, let it sleep. The computers it is on stand there too.", f2a="Round buttons stand in a ring round the face of Solis",
  f3="Write once, tell both", f3p="Put two of them side by side. The field below goes to each of them, and you watch both answers come in.", f3a="Two chats side by side with one field under both",
  f4="They draw, you choose", f4p="Every agent has a canvas. It lays its drafts on it, you press the one you want, and it carries on with that one.", f4a="Three posters on a canvas with a button under each",
  made_up="The pictures show made-up agents.", two="Two apps, one crew", desk_p="The overview. Who does what, on which computer, and who waits.", one_p="The conversations. Every chat in full, with its terminal beside it, and one message to as many as you like.",
  film1="", film2="",  # (the films speak Thai)
  nav_setup="Set up", set="Set it up, step by step", set_p="Five steps, by hand. If you would rather not, the next part lets your AI do all of it.",
  steps=step("Get herdr", 'Oracle Desk shows the agents that run in <a href="https://herdr.dev">herdr</a>, a window for AI agents. Open the Terminal app, paste the first line and press Return. When it is through, paste the second. That one opens herdr, today and any other day.', "A window with a list at the left opens.", *HERDR)
    + step("Start one agent in it", f'In herdr, start <a href="{CLAUDE}">Claude Code</a> in the folder of something you work on. The first line installs it; leave it out if you have it. In the second, put your own folder. The first time it asks you to sign in. Then say hello to it.', "It answers you there.", "curl -fsSL https://claude.ai/install.sh | bash", "cd ~/my-project", "claude")
    + step("Download Oracle Desk", f'<a href="{FILE}"><b>Download Oracle-Desk-mac-arm64.zip</b></a>. Open the zip and move Oracle Desk into Applications. Oracle One can wait, unless you want your iPad or iPhone in it: then take <a href="{FILE.replace("Oracle-Desk","Oracle-One")}">Oracle-One-mac-arm64.zip</a>, too. Turn on Tailscale on both with the same account, and in Oracle One open Settings, iPad, and turn on the switch: the code to scan and a button that copies the link come up there.', "The kitten that waves is in your Applications.")
    + step("Open it, and allow it once", "Double-click it. The Mac stops it, because Apple has not checked this download. Go to System Settings, Privacy &amp; Security, and press <b>Open Anyway</b> at the bottom.", "Oracle Desk opens, and stays allowed.")
    + step("Say hello from the Desk", "Your agent stands on the page, called after its folder. Press its face, write to it, and send. A ring turns while it works. Orange means it waits for you.", "The answer comes up in Oracle Desk. You are done."),
  odd="If something looks odd", odd_l=odd(("I see Pigment and Petkeeper, whom I do not know", "Those are made up. The app was opened with <code>--demo</code>. Quit it and open it from Applications."), ("It says “asking” and nothing else", "It does not find herdr on this Mac. Do step 1, then open Oracle Desk again."), ("Terminal says “command not found: herdr”", "Use the second line of step 1 as it stands. It tells Terminal where herdr is."), ("The page is empty", "Nobody runs in herdr yet. Do step 2 again and leave herdr open."), ("My agent runs, but not here", "It was started in an ordinary terminal. Start it inside herdr."), ("I have another Mac", "Add it in the settings of Oracle One. It is read over ssh, and nothing is installed there.")),
  ins="You do not have to install it yourself", ins_p="Copy this and give it to Claude Code on your Mac. It reads the code, tells you what the apps do, and asks before each step.", copy="Copy for my AI", copied="Copied",
  prompt="""Please study, build and install Oracle One and Oracle Desk on this Mac for me, and explain it step by step in plain words.
https://github.com/nat-build-with-oracle/oc-next

1. Clone it and read README.md, native/README.md, native/docs/design-one.md and native/docs/design-desk.md. Tell me briefly what the two apps do, what they read on this computer, and what they send anywhere.
2. Check that this Mac is ready: Apple silicon, macOS 26 or later, Xcode 27, herdr (https://herdr.dev), Claude Code. Tell me what is missing, and ask before you install anything.
3. Build from source: cd oc-next/native && scripts/app.sh desk one
4. Try it with made-up data first: "dist/Oracle Desk.app/Contents/MacOS/OracleDesk" --demo
5. If it works, copy both apps from dist to ~/Applications and open them. If older ones are there, ask me before you replace them.
6. Show me the basics: open a chat, hold a face, see who waits for an answer.
7. If something fails, find out why and tell me.""",
  need="What you need", need_l=li("A Mac with Apple silicon and macOS 26 or later", '<a href="https://herdr.dev">herdr</a> with Claude Code in it', "Xcode 27, only if you build it yourself", "Other computers are read over ssh"),
  know="Good to know", know_l=li("It is an alpha, tried on a few computers of one person", "Apple has not checked the download. The first time, allow it in System Settings, Privacy &amp; Security, Open Anyway", "The iPad app has to be built with your own Apple account", "There is no Windows version"),
  download_zip="All files and older versions", foot="Free and open source.", source="Read the code on GitHub"),
"th": dict(
  root="../", path="th/", other="../", other_lang="en", other_name="English",
  title="Oracle Desk: AI ตัวไหนรอคุณอยู่ เห็นในหน้าเดียว", about="รวม AI ทุกตัวจาก Mac ทุกเครื่องไว้หน้าเดียว เห็นว่าใครทำงานอยู่ ใครรอคุณ แล้วตอบได้เลย ฟรีและเปิดโค้ด",
  nav_install="ติดตั้ง", h1="มี AI ตัวหนึ่ง|โบกมือเรียกคุณอยู่", lead="Oracle Desk รวม AI ทุกตัวจากทุกเครื่องของคุณไว้หน้าเดียว ใครทำงานอยู่ ใครพัก ใครรอคุณตอบ มองปุ๊บรู้ปั๊บ",
  download="โหลดสำหรับ Mac", bring="ฟรี ใช้กับ Mac ชิป Apple ที่เป็น macOS 26 ขึ้นไป ต้องมี <a href=\"#setup\">herdr กับ Claude Code</a> ด้วย วิธีลงอยู่ด้านล่าง", let_ai="ให้ AI ติดตั้งให้", crew="AI หกตัว กดตัวที่โบกมือ", works="ทำงานอยู่", rests="หลับ", needs="รอคุณตอบ",
  stage=dict(names=["พิม", "มะลิ", "คลื่น", "นก", "ริเวอร์", "โซลิส"], works="ทำงานอยู่", rests="หลับ", needs="รอคุณตอบ", glad="ดีใจ", woke="ตื่นแล้วครับ ไปทำงานต่อเลย",
    does=["กำลังจัดรูปสวน", "กำลังเขียนรายการซื้อของ", "กำลังเช็กข้อมูลสำรองเมื่อคืน", "กำลังแก้ตารางรดน้ำ", "กำลังอ่านคู่มือเตาอบ 214 หน้า", "กำลังคำนวณแดดของพรุ่งนี้"],
    asks=[["ทดสอบผ่านแล้วครับ ปล่อยขึ้นเลยไหม", "ปล่อยเลย", "รอก่อน"], ["ทำได้สองทาง เอาทางสั้นไหมครับ", "เอาทางสั้น", "เอาทางชัวร์"], ["ลบของเก่าได้ไหมครับ", "เก็บไว้ก่อน", "ลบได้"]]),
  f1="ทุกตัวอยู่|ในหน้าเดียว", f1p="ทุกเครื่อง ทุกทีม ทุกงาน วงแหวนหมุนแปลว่ากำลังทำ สีส้มแปลว่ารอคำตอบจากคุณ", f1a="Oracle Desk บน iPad: 38 session บน 4 เครื่อง และแถวของตัวที่กำลังทำงาน",
  r="ห้องรวม|ของทีมที่ทำงานด้วยกัน", rp="AI ที่นั่งด้วยกันใน herdr จะอยู่ห้องเดียวกัน อ่านแชททุกตัวข้างกันได้ในหน้าเดียว พิมพ์ครั้งเดียวถึงทุกตัวในห้อง เลิกงานก็ให้ทั้งห้องหลับ แล้วปลุกกลับมาได้ในปุ่มเดียว", ra="ห้องที่มี AI สี่ตัว แชททั้งสี่อยู่ข้างกัน มีช่องพิมพ์ช่องเดียวข้างล่างที่ส่งถึงทุกตัว",
  f2="กดค้างที่หน้า", f2p="ปุ่มสั่งงานจะกางออกมารอบตัว แชท ดูหน้าจอ ให้งาน หรือให้หลับ เห็นด้วยว่าตัวนั้นอยู่บนเครื่องไหนบ้าง", f2a="ปุ่มกลมเรียงเป็นวงรอบหน้าของ Solis",
  f3="พิมพ์ครั้งเดียว |ถึงทั้งคู่", f3p="เปิดสองตัวไว้ข้างกัน ช่องล่างสุดส่งถึงทั้งสองตัวพร้อมกัน แล้วดูคำตอบเข้ามาทั้งสองฝั่ง", f3a="สองแชทคู่กัน มีช่องเดียวใต้ทั้งคู่",
  f4="AI วาดให้ |คุณเลือก", f4p="AI ทุกตัวมีกระดานของตัวเอง วางแบบร่างไว้ให้ คุณกดอันที่ชอบ แล้วมันทำอันนั้นต่อ", f4a="โปสเตอร์สามแบบบนกระดาน มีปุ่มเลือกใต้แต่ละแบบ",
  made_up="ภาพทั้งหมดเป็นข้อมูลสมมติ", two="สองแอป |ทีมเดียวกัน", desk_p="หน้ารวม ใครทำอะไร อยู่เครื่องไหน ใครรอคุณ", one_p="ที่คุยงาน อ่านแชทได้เต็มๆ มีเทอร์มินัลอยู่ข้างๆ และส่งข้อความเดียวถึงหลายตัวได้",
  film1=film("waits", "ใครรอเราอยู่ 48 วินาที เล่าโดยสายสมร Oracle ตัวละคร AI ภาพและเสียงทำด้วย AI"),
  film2=film("start", "ดูก่อนลงมือ: เริ่มใช้ยังไง 50 วินาที คลิปทำจากรุ่นก่อน ตอนนี้ไอคอนเป็นแมวแล้ว"),
  nav_setup="วิธีเริ่ม", set="เริ่มใช้|ทีละขั้น", set_p="ทำเองห้าขั้น ถ้าไม่อยากทำเอง ส่วนถัดไปให้ AI ทำให้ทั้งหมดได้",
  steps=step("ลง herdr", 'Oracle Desk แสดง AI ที่เปิดอยู่ใน <a href="https://herdr.dev">herdr</a> ซึ่งเป็นหน้าต่างรวม AI เปิดแอป Terminal วางบรรทัดแรกแล้วกด Return เสร็จแล้ววางบรรทัดที่สอง herdr จะเปิดขึ้นมา วันหลังอยากเปิดอีกก็ใช้บรรทัดที่สองนี้', "มีหน้าต่างที่มีรายชื่ออยู่ทางซ้ายเปิดขึ้นมา", *HERDR)
    + step("เปิด AI หนึ่งตัวในนั้น", f'ใน herdr เปิด <a href="{CLAUDE}">Claude Code</a> ในโฟลเดอร์งานของคุณ บรรทัดแรกคือลง Claude Code ถ้ามีแล้วข้ามได้ บรรทัดที่สองเปลี่ยนเป็นโฟลเดอร์ของคุณเอง ครั้งแรกมันจะให้ลงชื่อเข้าใช้ก่อน เสร็จแล้วลองทักมันดู', "มันตอบคุณกลับมาในหน้าต่างนั้น", "curl -fsSL https://claude.ai/install.sh | bash", "cd ~/my-project", "claude")
    + step("โหลด Oracle Desk", f'<a href="{FILE}"><b>โหลด Oracle-Desk-mac-arm64.zip</b></a> เปิด zip แล้วลาก Oracle Desk ไปไว้ใน Applications ส่วน Oracle One ไว้ทีหลังได้ ยกเว้นอยากต่อ iPad หรือ iPhone ให้โหลด <a href="{FILE.replace("Oracle-Desk","Oracle-One")}">Oracle-One-mac-arm64.zip</a> ด้วย เปิด Tailscale ทั้งสองเครื่องด้วยบัญชีเดียวกัน แล้วใน Oracle One ไปที่ ตั้งค่า, iPad แล้วเปิดสวิตช์ จะมี QR ให้สแกนกับปุ่มคัดลอกลิงก์ขึ้นมาตรงนั้น', "มีไอคอนแมวโบกมืออยู่ใน Applications")
    + step("เปิดแอป แล้วอนุญาตครั้งเดียว", "ดับเบิลคลิก ครั้งแรก Mac จะไม่ให้เปิด เพราะไฟล์นี้ยังไม่ผ่านการตรวจของ Apple ไปที่ System Settings, Privacy &amp; Security เลื่อนลงล่างสุดแล้วกด <b>Open Anyway</b>", "Oracle Desk เปิดขึ้นมา และครั้งต่อไปไม่ถามอีก")
    + step("ทัก AI จาก Oracle Desk", "AI ของคุณจะอยู่บนหน้าจอ ใช้ชื่อตามโฟลเดอร์ กดที่หน้า พิมพ์ แล้วส่ง วงแหวนหมุนแปลว่ากำลังทำ สีส้มแปลว่ารอคุณตอบ", "คำตอบขึ้นใน Oracle Desk เสร็จแล้ว ใช้ได้เลย"),
  odd="ถ้าเจอแบบนี้", odd_l=odd(("เห็น Pigment กับ Petkeeper ที่ไม่รู้จัก", "เป็นตัวละครสมมติ แอปถูกเปิดแบบ <code>--demo</code> ปิดแล้วเปิดใหม่จาก Applications"), ("ขึ้นว่า “กำลังถาม” ค้างอยู่อย่างนั้น", "แอปหา herdr ใน Mac เครื่องนี้ไม่เจอ ทำขั้นที่ 1 แล้วเปิด Oracle Desk ใหม่"), ("Terminal ขึ้นว่า “command not found: herdr”", "ใช้บรรทัดที่สองของขั้นที่ 1 ตามนั้นเลย บรรทัดนั้นบอก Terminal ว่า herdr อยู่ที่ไหน"), ("หน้าว่าง ไม่มีใครเลย", "ยังไม่มี AI เปิดอยู่ใน herdr ทำขั้นที่ 2 อีกครั้ง แล้วเปิด herdr ทิ้งไว้"), ("AI เปิดอยู่ แต่ไม่ขึ้นที่นี่", "เปิดไว้ในเทอร์มินัลธรรมดา ให้เปิดใน herdr แทน"), ("มี Mac อีกเครื่อง", "เพิ่มได้ในตั้งค่าของ Oracle One แอปอ่านผ่าน ssh ไม่ต้องลงอะไรที่เครื่องนั้น")),
  ins="ไม่ต้อง|ติดตั้งเอง", ins_p="ก๊อปข้อความนี้ไปวางใน Claude Code บน Mac ของคุณ AI จะอ่านโค้ด เล่าให้ฟังว่าแอปทำอะไร และถามก่อนทำทุกขั้น", copy="คัดลอกให้ AI", copied="คัดลอกแล้ว",
  prompt="""ช่วยศึกษา สร้าง และติดตั้ง Oracle One กับ Oracle Desk บน Mac เครื่องนี้ให้หน่อย อธิบายง่ายๆ ทีละขั้น
https://github.com/nat-build-with-oracle/oc-next

1. clone แล้วอ่าน README.md, native/README.md, native/docs/design-one.md และ native/docs/design-desk.md สรุปสั้นๆ ว่าสองแอปนี้ทำอะไร อ่านอะไรในเครื่อง และส่งอะไรออกไปข้างนอกบ้าง
2. เช็กว่าเครื่องพร้อมไหม: Mac ชิป Apple, macOS 26 ขึ้นไป, Xcode 27, herdr (https://herdr.dev), Claude Code ขาดอะไรบอกก่อน และถามก่อนลงทุกครั้ง
3. สร้างจากโค้ด: cd oc-next/native && scripts/app.sh desk one
4. ลองกับข้อมูลสมมติก่อน: "dist/Oracle Desk.app/Contents/MacOS/OracleDesk" --demo
5. ถ้าดี ก๊อปสองแอปจาก dist ไปไว้ที่ ~/Applications แล้วเปิดให้ดู ถ้ามีของเดิมอยู่ให้ถามก่อนทับ
6. สอนใช้สั้นๆ: เปิดแชท กดค้างที่หน้า และดูว่าใครรอคำตอบ
7. ติดตรงไหนหาสาเหตุแล้วบอกผม""",
  need="ต้องมีอะไรบ้าง", need_l=li("Mac ชิป Apple และ macOS 26 ขึ้นไป", '<a href="https://herdr.dev">herdr</a> ที่มี Claude Code อยู่ข้างใน', "Xcode 27 เฉพาะเมื่อสร้างจากโค้ดเอง", "เครื่องอื่นอ่านผ่าน ssh"),
  know="ควรรู้ก่อน", know_l=li("ยังเป็นรุ่นทดลอง ใช้จริงอยู่ไม่กี่เครื่องของคนคนเดียว", "ไฟล์ที่โหลดยังไม่ผ่านการตรวจของ Apple ครั้งแรกให้ไปที่ System Settings, Privacy &amp; Security แล้วกด Open Anyway", "แอปบน iPad ต้องสร้างเองด้วยบัญชี Apple ของคุณ", "ยังไม่มีรุ่นสำหรับ Windows"),
  download_zip="ไฟล์ทั้งหมดและรุ่นก่อนๆ", foot="ฟรีและเปิดโค้ดทั้งหมด", source="อ่านโค้ดบน GitHub")}
page = (here / "page.html").read_text()
for lang, w in W.items():
    raw = {"bring", "need_l", "know_l", "steps", "odd_l", "film1", "film2"}
    t = page.replace("{{lang}}", lang).replace("{{home}}", HOME).replace("{{file}}", FILE).replace("{{stage_words}}", html.escape(json.dumps(w.pop("stage"), ensure_ascii=False)))
    # (Thai has no spaces between words: a heading breaks only at its |)
    if lang == "th":
        for k in ("h1", "r", "f1", "f2", "f3", "f4", "two", "ins", "set"): raw.add(k); w[k] = "<wbr>".join(f"<span>{x}</span>" for x in w[k].split("|"))
    for k, v in w.items(): t = t.replace("{{" + k + "}}", v if k in raw else html.escape(v, quote=True))
    assert "{{" not in t, t[t.index("{{"):][:60]
    out = here / "pub" / w["path"] / "index.html"; out.parent.mkdir(exist_ok=True); out.write_text(t); print(out, len(t))
