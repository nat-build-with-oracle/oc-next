"""Stands between a device and the door of a Mac (scripts/battery.sh), hands everything on and counts it.
line.py LISTEN TO LOG        a line for each piece: time, direction (> to the Mac, < from it), bytes, what was asked for
line.py sum LOG FROM TO      between two moments: how often a minute the line wakes, requests a minute, kB a minute"""
import asyncio, re, sys, time


async def count(listen, to, log):
    async def serve(r, w):
        try:
            r2, w2 = await asyncio.open_connection("127.0.0.1", to)
        except OSError:
            return w.close()
        what = "?"

        async def go(a, b, way):
            nonlocal what
            try:
                while x := await a.read(1 << 20):
                    asked = re.findall(rb"(?:GET|POST) (/one/[a-z]+)", x) if way == ">" else []
                    what = asked[-1].decode() if asked else what
                    log.write(f"{time.time():.3f} {way} {len(x)} {what} {len(asked)}\n")
                    b.write(x)
                    await b.drain()
            except OSError:
                pass
            b.close()

        await asyncio.gather(go(r, w2, ">"), go(r2, w, "<"))

    async with await asyncio.start_server(serve, "127.0.0.1", listen) as s:
        await s.serve_forever()


if sys.argv[1] == "sum":
    a, b = float(sys.argv[3]), float(sys.argv[4])
    rows = [l.split() for l in open(sys.argv[2])]
    rows = [(float(r[0]), int(r[2]), int(r[4])) for r in rows if a <= float(r[0]) < b]
    # (what comes within half a second is one time for a phone's radio)
    wakes = sum(1 for x, y in zip([(0, 0, 0)] + rows, rows) if y[0] - x[0] > 0.5)
    m = (b - a) / 60
    print(f"{wakes / m:.1f} {sum(r[2] for r in rows) / m:.1f} {sum(r[1] for r in rows) / m / 1000:.0f}")
else:
    asyncio.run(count(int(sys.argv[1]), int(sys.argv[2]), open(sys.argv[3], "w", buffering=1)))
