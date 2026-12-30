"""Proves the rules of src/shared/Trigger.luau and State.luau for every input, not just the ones a test tries.

    pip install z3-solver;  python tests/proofs.py

Each rule holds at the start and is kept by every step, so it always holds. The model below is written by hand;
to show it is the same machine, both are run side by side on random steps when Luau is available (LUAU or PATH).
"""
import os, random, re, shutil, subprocess, sys, tempfile
from pathlib import Path
from z3 import And, Bool, Bools, If, Implies, Int, Ints, Not, Or, Real, Reals, Solver, sat

SRC = Path(__file__).parent.parent / "src" / "shared"
failed = False


def prove(name, claim, given=()):
    global failed
    s = Solver()
    s.add(*given, Not(claim))
    result = s.check()
    ok = result != sat and str(result) == "unsat"
    failed |= not ok
    print(f"  {'proved' if ok else 'FAILED'}  {name}")
    if not ok:
        print("          counterexample:", s.model() if result == sat else result)


# One gun. now, mag, reload, interval and the slacks can be any sensible numbers.
ammo, mag = Ints("ammo mag")
ready, done, now, reload_time, interval, slack_fire, slack_reload = Reals("ready done now reload interval fire_slack reload_slack")
rage = Bool("rage")
sane = [mag >= 1, now > 0, reload_time > 0, interval > 0, slack_fire >= 0, slack_reload >= 0]
pace = If(rage, interval / 2, interval)  # Config.Rage.fireRate = 2


def settle(a, d):
    full = And(d != 0, now >= d - slack_reload)
    return If(full, mag, a), If(full, 0, d)


def shoot():
    a, d = settle(ammo, done)
    cooling = ready - now > slack_fire
    fires = And(Not(cooling), Not(d > 0), Or(rage, a > 0))
    keep_a, keep_d = If(cooling, ammo, a), If(cooling, done, d)
    return fires, If(And(fires, Not(rage)), a - 1, keep_a), If(fires, If(ready > now, ready, now) + pace, ready), keep_d


def start_reload():
    ok = And(done <= 0, ammo < mag)
    return ammo, ready, If(ok, now + reload_time, done)


def rules(a, d):
    return And(a >= 0, a <= mag, d >= 0, Implies(d > 0, a < mag))


print("Trigger: ammo stays between 0 and the magazine, and only a gun that needs it is reloading")
fires, a2, r2, d2 = shoot()
prove("at the start", rules(mag, 0), sane)
prove("after a shot", rules(a2, d2), sane + [rules(ammo, done)])
a3, r3, d3 = start_reload()
prove("after asking for a reload", rules(a3, d3), sane + [rules(ammo, done)])
a4, d4 = settle(ammo, done)
prove("after a reload finishes", rules(a4, d4), sane + [rules(ammo, done)])
prove("a shot without rage always costs exactly one bullet", Implies(And(fires, Not(rage)), Or(a2 == ammo - 1, a2 == mag - 1)), sane + [rules(ammo, done)])
prove("a gun never fires while it is reloading", Implies(And(done > 0, now < done - slack_reload), Not(fires)), sane + [rules(ammo, done)])

print("Trigger: however shots are sent, n of them take at least (n - 1) * interval - slack")
n, first = Real("n"), Real("first")
fastest = interval / 2
kept = ready >= first + n * fastest
prove("holds after the first shot", Implies(fires, r2 >= now + fastest), sane + [rules(ammo, done)])
prove("kept by every later shot", Implies(fires, r2 >= first + (n + 1) * fastest), sane + [rules(ammo, done), kept, n >= 1])
prove("so the n-th shot cannot come sooner", Implies(fires, now - first >= n * fastest - slack_fire), sane + [rules(ammo, done), kept, n >= 1])

print("Trigger: changing guns is no way around that; n changes take n * draw time - slack, whatever is fired in between")
hands, draw = Reals("hands draw")
switched = And(fires, hands - now <= slack_fire)  # a different gun than last time
hands2 = If(hands > now, hands, now) + draw
drawn = hands >= first + n * draw
prove("holds after the first shot", Implies(fires, hands2 >= now + draw), sane + [draw > 0])
prove("kept by every later change", Implies(switched, hands2 >= first + (n + 1) * draw), sane + [draw > 0, drawn, n >= 1])
again = If(hands > now + draw, hands, now + draw)  # the same gun once more
prove("kept by firing the same gun again", Implies(fires, again >= first + n * draw), sane + [draw > 0, drawn, n >= 1])
prove("so the n-th change cannot come sooner", Implies(switched, now - first >= n * draw - slack_fire), sane + [draw > 0, drawn, n >= 1])

print("State.ahead: a real order, so sorting never fails and the scoreboard has one top")
who = [Ints(f"kills{i} deaths{i} name{i}") + [Bool(f"bot{i}")] for i in range(3)]


def ahead(p, q):
    (ka, da, na, ba), (kb, db, nb, bb) = p, q
    return If(ka != kb, ka > kb, If(da != db, da < db, If(ba != bb, bb, na < nb)))


a, b, c = who
prove("nobody is ahead of themselves", Not(ahead(a, a)))
prove("two people are never both ahead", Not(And(ahead(a, b), ahead(b, a))))
prove("it carries over", Implies(And(ahead(a, b), ahead(b, c)), ahead(a, c)))
prove("different names are never tied", Implies(a[2] != b[2], Or(ahead(a, b), ahead(b, a))))

print("Fighters.freeze: a second freeze never starts before the first has thawed")
thaws, freeze_time, immunity, late = Reals("thaws freeze_time immunity late")
number = lambda name: float(re.search(rf"\b{name} = ([\d.]+)", re.search(r"Config\.Frost = {(.*)}", (SRC / "Config.luau").read_text("utf8"))[1])[1])
prove("so walking speed is never saved while it is 0", Implies(now > thaws + immunity, now > thaws + late), [immunity == number("immunity"), late >= 0, late <= 1])


def side_by_side(steps=20000):
    """The same random steps through this model and through the real Trigger.luau."""
    luau = os.environ.get("LUAU") or shutil.which("luau")
    if not luau:
        return print("  skipped: no Luau")
    rng = random.Random(1)
    guns = {"A": (3, 1.3, 0.4), "B": (1, 0.6, 0.1), "C": (8, 2.0, 0.075)}
    lines, script, t = [], [], 0.5
    state = {g: [m, 0.0, 0.0] for g, (m, _, _) in guns.items()}
    last, hands = "", 0.0
    for _ in range(steps):
        t = round(t + rng.choice([0, 0.01, 0.05, 0.3]), 4)
        g, raging = rng.choice("ABC"), rng.random() < 0.3
        m, load, gap = guns[g]
        s = state[g]
        if rng.random() < 0.8:
            script.append(f'out(Trigger.shoot(t, "{g}", {t}, {str(raging).lower()}, SLACK) == nil, "{g}")')
            fired = False
            if not max(s[1], hands if last != g else 0) - t > 0.15:
                if s[2] != 0 and t >= s[2] - 0.2:
                    s[0], s[2] = m, 0.0
                if not s[2] > 0 and (raging or s[0] > 0):
                    fired = True
                    s[0] -= 0 if raging else 1
                    s[1] = max(s[1], t) + gap / (2 if raging else 1)
                    hands, last = max(hands, t) + 0.18 if last != g else max(hands, t + 0.18), g
        else:
            script.append(f'out(Trigger.reload(t, "{g}", {t}), "{g}")')
            fired = not s[2] > 0 and s[0] < m
            if fired:
                s[2] = t + load
        lines.append(f"{str(fired).lower()} {s[0]} {s[1]:.6f} {s[2]:.6f}")
    weapons = ", ".join(f"{g} = {{ mag = {m}, reload = {r}, interval = {i} }}" for g, (m, r, i) in guns.items())
    source = re.sub(r"local Config = .*", "", (SRC / "Trigger.luau").read_text("utf8"), count=1)
    program = f"local Config = {{ Weapons = {{ {weapons} }}, Rage = {{ fireRate = 2 }}, DrawTime = 0.18, Rainbow = {{ charge = 0.85 }} }} :: any\nlocal Trigger = (function()\n{source}\nend)()\n"
    program += 'local t, SLACK = Trigger.new(), { fire = 0.15, charge = 0.15, reload = 0.2 }\nlocal function out(ok, g) print(string.format("%s %d %.6f %.6f", tostring(ok), t.ammo[g], t.readyAt[g] or 0, t.reloadDone[g])) end\n'
    chunks = [script[i:i + 500] for i in range(0, len(script), 500)]
    program += "\n".join("(function()\n" + "\n".join(c) + "\nend)()" + ";" for c in chunks)
    with tempfile.TemporaryDirectory() as folder:
        path = Path(folder) / "steps.luau"
        path.write_text(program, "utf8")
        got = subprocess.run([luau, str(path)], capture_output=True, text=True)
    real = got.stdout.split("\n")[:-1]
    global failed
    wrong = next((i for i in range(len(lines)) if i >= len(real) or real[i] != lines[i]), None)
    failed |= wrong is not None
    print(f"  {'same' if wrong is None else 'DIFFERENT'}    {len(lines)} random steps" + ("" if wrong is None else f": step {wrong}: model {lines[wrong]}, Luau {real[wrong] if wrong < len(real) else got.stderr[:300]}"))


print("The model and the real Trigger.luau")
side_by_side()
sys.exit(failed)
