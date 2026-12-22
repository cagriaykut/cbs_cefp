"""Draws the four design diagrams as SVG and saves each one as PNG too.

Run from the project folder:  python diagrams/draw.py            (all four)
                              python diagrams/draw.py er-diagram (just one)
Needs Python 3.8 or later and Google Chrome or Microsoft Edge. Nothing to install.
"""
import math
import shutil
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from xml.sax.saxutils import escape

HERE = Path(__file__).resolve().parent
INK, SOFT = "#1f2933", "#5b6673"
REAL, MADE = "#cfe3fb", "#e9ebee"          # fill for real data, fill for artificial data
BROWSERS = [
    r"C:\Program Files\Google\Chrome\Application\chrome.exe",
    r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
    r"C:\Program Files\Microsoft\Edge\Application\msedge.exe",
    "/usr/bin/google-chrome", "/usr/bin/chromium",
]


GLYPHS = {0.222: "ijl'|", 0.278: "ft.,:;/!I[]() ", 0.333: "r-", 0.5: "ckvxyzsJ", 0.667: "ABEKPSVXY&", 0.611: "FTZ",
          0.722: "CDHNRUw", 0.778: "GOQ", 0.833: "mM", 0.944: "W"}
WIDTH = {ch: w for w, chars in GLYPHS.items() for ch in chars}


def width(s, size):
    """Width of a string in Arial, in pixels."""
    return sum(WIDTH.get(ch, 0.556) for ch in s) * size


class Canvas:
    """A white SVG page with the few shapes the diagrams need."""

    def __init__(self, width, height):
        self.w, self.h, self.items = width, height, []

    def add(self, item):
        self.items.append(item)

    def rect(self, x, y, w, h, fill="#ffffff", stroke=INK, sw=1.4, rx=0, dash=""):
        self.add(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{fill}" '
                 f'stroke="{stroke}" stroke-width="{sw}" stroke-dasharray="{dash}"/>')

    def ellipse(self, x, y, rx, ry, fill="#ffffff", sw=1.4):
        self.add(f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{fill}" '
                 f'stroke="{INK}" stroke-width="{sw}"/>')

    def polygon(self, points, fill="#ffffff", sw=1.4, dash=""):
        p = " ".join(f"{x:.1f},{y:.1f}" for x, y in points)
        self.add(f'<polygon points="{p}" fill="{fill}" stroke="{INK}" stroke-width="{sw}" '
                 f'stroke-dasharray="{dash}"/>')

    def path(self, points, dash="", sw=1.4, head=None):
        """A line through the points. head: None, 'solid', 'open' or 'triangle'."""
        p = " ".join(f"{x:.1f},{y:.1f}" for x, y in points)
        self.add(f'<polyline points="{p}" fill="none" stroke="{INK}" stroke-width="{sw}" '
                 f'stroke-dasharray="{dash}"/>')
        if not head:
            return
        (x0, y0), (x1, y1) = points[-2], points[-1]
        a = math.atan2(y1 - y0, x1 - x0)
        size, spread = (15, 0.5) if head == "triangle" else (11, 0.42)
        wing = [(x1 - size * math.cos(a + s), y1 - size * math.sin(a + s)) for s in (spread, -spread)]
        if head == "open":
            self.path([wing[0], (x1, y1), wing[1]], sw=sw)
        else:
            self.polygon([(x1, y1), *wing], fill=INK if head == "solid" else "#ffffff", sw=sw)

    def text(self, x, y, s, size=14, anchor="middle", bold=False, italic=False, color=INK, line="", back=False):
        if back:                                      # white box behind a label that sits on a line
            w = width(s, size) + 6
            left = {"middle": x - w / 2, "start": x - 3, "end": x - w + 3}[anchor]
            self.add(f'<rect x="{left:.1f}" y="{y - size * 0.86:.1f}" width="{w:.1f}" '
                     f'height="{size * 1.15:.1f}" fill="#ffffff"/>')
        self.add(f'<text x="{x}" y="{y}" font-size="{size}" text-anchor="{anchor}" fill="{color}" '
                 f'font-weight="{"bold" if bold else "normal"}" font-style="{"italic" if italic else "normal"}" '
                 f'text-decoration="{line}">{escape(s)}</text>')

    def lines(self, x, y, rows, size=14, gap=1.25, **kw):
        for i, row in enumerate(rows):
            self.text(x, y + i * size * gap, row, size=size, **kw)

    def actor(self, x, y, name, note=""):
        """Stick figure whose head is centred on (x, y)."""
        self.ellipse(x, y, 9, 9)
        self.path([(x, y + 9), (x, y + 35)])
        self.path([(x - 15, y + 18), (x + 15, y + 18)])
        self.path([(x - 12, y + 53), (x, y + 35), (x + 12, y + 53)])
        rows = name.split("\n") + ([note] if note else [])
        self.lines(x, y + 70, rows, size=14)

    def save(self, name):
        svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{self.w}" height="{self.h}" '
               f'viewBox="0 0 {self.w} {self.h}" font-family="Arial, Helvetica, sans-serif">\n'
               f'<rect width="{self.w}" height="{self.h}" fill="#ffffff"/>\n' + "\n".join(self.items) + "\n</svg>\n")
        out = HERE / f"{name}.svg"
        out.write_text(svg, encoding="utf-8")
        return out


# ---------------------------------------------------------------- 1. ER diagram

def er_diagram():
    c = Canvas(1460, 972)
    W, HEAD, ROW = 225, 30, 18

    def entity(x, y, name, attributes, fill, weak=False):
        """Attributes: '*' marks the key, '~' a partial key of a weak entity."""
        h = HEAD + len(attributes) * ROW + 8
        if weak:
            c.rect(x - 4, y - 4, W + 8, h + 8)
        c.rect(x, y, W, h)
        if isinstance(fill, tuple):                   # two colours: part real, part artificial
            c.rect(x, y, W / 2, HEAD, fill=fill[0], stroke="none")
            c.rect(x + W / 2, y, W / 2, HEAD, fill=fill[1], stroke="none")
            fill = "none"
        c.rect(x, y, W, HEAD, fill=fill)
        c.text(x + W / 2, y + 20, name, size=15, bold=True)
        for i, a in enumerate(attributes):
            yy = y + HEAD + 16 + i * ROW
            c.text(x + 12, yy, a.lstrip("*~"), anchor="start", line="underline" if a[0] == "*" else "")
            if a[0] == "~":
                c.path([(x + 12, yy + 4), (x + 12 + width(a[1:], 14), yy + 4)], dash="4 3", sw=1.1)
        return y + h

    def relation(x, y, label, double=False, computed=False, half=56):
        for grow in ((5, 0) if double else (0,)):
            c.polygon([(x - half - grow * 1.6, y), (x, y - 23 - grow), (x + half + grow * 1.6, y), (x, y + 23 + grow)],
                      dash="6 4" if computed else "")
        c.text(x, y + 5, label, size=13)

    def many(x, y, label, anchor="middle"):
        c.text(x, y, label, size=14, anchor=anchor, bold=True)

    x1, x2, x3, x4 = 25, 420, 815, 1210
    y1, y2, y3 = 34, 418, 782

    # lines first, so that the boxes and diamonds cover their ends
    c.path([(x1 + W, 80), (x2, 80)])                                             # population_group - area
    c.path([(x2, 125), (335, 125), (335, 215), (470, 215), (470, 130)])          # area - area
    c.path([(560, 130), (560, y2)])                                              # area - health_facility
    c.path([(x2 + W, 80), (x3, 80)])                                             # area - emergency
    c.path([(x3 + W, 80), (x4, 80)])                                             # emergency - volunteer
    c.path([(x3 + W, 272), (1125, 272), (1125, 462), (x4, 462)])                 # emergency - drone_mission
    c.path([(927, 300), (927, y2)])                                              # emergency - ambulance_run
    c.path([(x2 + W, 470), (x3, 470)])                                           # health_facility - ambulance_run
    c.path([(x1 + W, 470), (x2, 470)])                                           # drone_base - health_facility
    c.path([(137, 500), (137, 832), (x2, 832)])                                  # drone_base - drone
    c.path([(590, y3), (590, 612), (x4, 612)])                                   # drone - drone_mission
    c.path([(x2 + W, 842), (x3, 842)])                                           # drone - aed
    c.path([(x3 + W, 842), (1125, 842), (1125, 648), (x4, 648)])                 # aed - drone_mission
    c.path([(1322, 690), (1322, y3)], dash="6 4")                                # drone_mission - no_fly_zone

    entity(x1, y1, "population_group", ["~year", "~sex", "~age_from", "residents"], REAL, weak=True)
    entity(x2, y1, "area", ["*area_id", "name", "level", "geom (polygon)"], REAL)
    entity(x3, y1, "emergency", ["*emergency_id", "called_at", "geom (point)", "place", "caller_alone", "patient_age",
                                 "patient_sex", "witnessed", "bystander_cpr", "finding", "shockable",
                                 "outcome", "cause_icd10"], MADE)
    entity(x4, y1, "volunteer", ["*volunteer_id", "certificate_no", "certificate_expires_on", "consent_on", "active",
                                 "geom (point)"], MADE)
    entity(x1, y2, "drone_base", ["*base_id", "status", "opened_on"], MADE)
    entity(x2, y2, "health_facility", ["*facility_id", "name", "kind", "geom (point)"], REAL)
    entity(x3, y2, "ambulance_run", ["*run_id", "vehicle_code", "sent_at", "arrived_at", "hospital_at"], MADE)
    entity(x4, y2, "drone_mission", ["*mission_id", "status", "requested_at", "launched_at", "delivered_at",
                                     "attached_at", "closed_at", "end_reason", "wind_ms", "raining", "altitude_m",
                                     "flight_notice_no", "route (line)"], MADE)
    entity(x2, y3, "drone", ["*drone_id", "registration_no", "status", "battery_pct", "speed_ms", "max_range_m",
                             "max_wind_ms"], MADE)
    entity(x3, y3, "aed", ["*aed_id", "serial_no", "oednet_no", "battery_pct", "pads_expire_on", "last_test_on"], MADE)
    entity(x4, y3, "no_fly_zone", ["*zone_id", "name", "colour", "reason", "valid_from", "valid_to",
                                   "geom (polygon)"], (REAL, MADE))

    relation(335, 80, "has", double=True, half=44)
    relation(335, 215, "is part of")
    relation(560, 300, "lies in")
    relation(730, 80, "happens in")
    relation(1125, 80, "is alerted to", half=60)
    c.path([(1125, 103), (1125, 128)])
    c.rect(1072, 128, 106, 66, rx=10)
    c.lines(1125, 146, ["sent_at", "response", "arrived_at"], size=14, gap=1.3)
    relation(1125, 350, "triggers")
    relation(927, 361, "gets")
    relation(730, 470, "ends at")
    relation(335, 470, "hosts")
    relation(137, 660, "houses")
    relation(870, 612, "flies")
    relation(730, 842, "carries")
    relation(1125, 745, "is dropped on", half=62)
    relation(1322, 737, "must avoid", computed=True)

    many(272, 73, "0..N"); many(410, 73, "1", "end")
    many(412, 118, "0..1", "end"); many(478, 161, "0..N", "start")
    many(568, 161, "1", "start"); many(568, 410, "0..N", "start")
    many(655, 73, "1"); many(793, 73, "0..N")
    many(1046, 73, "0..N", "start"); many(1204, 73, "0..N", "end")
    many(1048, 265, "1", "start"); many(1204, 455, "1..N", "end")
    many(935, 325, "1", "start"); many(935, 410, "1..N", "start")
    many(650, 463, "0..1", "start"); many(809, 463, "0..N", "end")
    many(255, 463, "0..1", "start"); many(412, 463, "1", "end")
    many(145, 527, "1", "start"); many(412, 825, "0..N", "end")
    many(598, 772, "0..1", "start"); many(1204, 605, "0..N", "end")
    many(650, 835, "0..1", "start"); many(809, 835, "0..1", "end")
    many(1046, 835, "0..1", "start"); many(1204, 666, "0..N", "end")
    many(1330, 706, "0..N", "start"); many(1330, 777, "0..N", "start")

    # legend
    c.rect(x1, 862, 24, 15, fill=REAL); c.text(58, 875, "real data", size=13, anchor="start")
    c.rect(135, 862, 24, 15, fill=MADE); c.text(168, 875, "artificial data", size=13, anchor="start")
    c.path([(x1, 893), (x1 + 24, 893)], dash="6 4")
    c.text(58, 898, "found by location (PostGIS), not stored", size=13, anchor="start")
    c.text(x1, 920, "Underlined: key. Double border: weak entity. Two colours: both.", size=13, anchor="start")
    c.text(x1, 941, "Read numbers across: one drone_base houses 0..N drones.", size=13, anchor="start")
    return c.save("er-diagram")


# ---------------------------------------------------------------- 2. Use-case diagram

def use_case():
    c = Canvas(1310, 880)
    RX, RY = 108, 28
    cases = {
        "record": (650, 105, ["Record suspected", "arrest"]), "alert": (650, 190, ["Alert nearby", "volunteers"]),
        "send": (400, 285, ["Send nearest", "drone"]), "path": (895, 285, ["Find clear", "flight path"]),
        "detour": (895, 388, ["Plan detour"]), "cancel": (400, 385, ["Cancel mission"]),
        "fly": (400, 490, ["Fly and lower AED"]), "notice": (400, 590, ["Send flight notice"]),
        "zones": (400, 665, ["Update no-fly zones"]), "ready": (400, 775, ["Keep drones and", "AEDs ready"]),
        "use": (895, 470, ["Fetch and use AED"]), "report": (895, 540, ["Report arrival", "and outcome"]),
        "times": (895, 625, ["Compare arrival", "times"]), "gaps": (895, 692, ["Find coverage gaps"]),
        "rank": (895, 759, ["Rank new base sites"]), "sdg": (895, 826, ["Report share of", "SDG 3.4.1"]),
    }
    actors = {
        "dispatcher": (110, 205, "112 dispatcher"), "pilot": (110, 420, "Drone pilot"),
        "airspace": (110, 595, "İHATTYS", "(external system)"), "technician": (110, 745, "Technician"),
        "caller": (1110, 75, "Caller"), "volunteer": (1110, 200, "Volunteer"), "crew": (1110, 505, "Ambulance crew"),
        "user": (1240, 325, "AED user"), "planner": (1130, 690, "Health planner"),
    }
    c.rect(270, 25, 760, 838, sw=1.8)
    c.text(650, 55, "AED drone dispatch system", size=17, bold=True)

    def rim(name, toward):
        """Point where the line from the oval's centre to 'toward' leaves the oval."""
        x, y, _ = cases[name]
        dx, dy = toward[0] - x, toward[1] - y
        t = 1 / math.hypot(dx / RX, dy / RY)
        return x + dx * t, y + dy * t

    def uses(actor, *names):
        x, y = actors[actor][:2]
        for n in names:
            side = 1 if cases[n][0] > x else -1
            c.path([(x + side * 20, y + 22), (cases[n][0] - side * RX, cases[n][1])])

    def link(a, b, *label, side=1):
        """Dashed arrow from a to b. The label stands above a flat arrow and beside an upright one (side -1: left)."""
        start, end = rim(a, cases[b][:2]), rim(b, cases[a][:2])
        c.path([start, end], dash="6 4", head="open")
        mx, my = (start[0] + end[0]) / 2, (start[1] + end[1]) / 2
        if start[1] == end[1]:
            c.text(mx, my - 8, label[0], size=13)
        else:
            c.lines(mx + 12 * side, my + 5 - (len(label) - 1) * 8, label, size=13, gap=1.2,
                    anchor="start" if side > 0 else "end")

    uses("dispatcher", "record", "alert", "send", "cancel")
    uses("pilot", "cancel", "fly")
    uses("airspace", "notice", "zones")
    uses("technician", "ready")
    uses("caller", "record")
    uses("volunteer", "alert")
    uses("user", "use")
    uses("crew", "report")
    uses("planner", "times", "gaps", "rank", "sdg")
    c.path([(1130, 100), (1222, 318)], head="triangle")
    c.path([(1130, 230), (1217, 340)], head="triangle")
    c.path([(1130, 520), (1226, 408)], head="triangle")
    link("send", "path", "<<include>>")
    link("detour", "path", "<<extend>>", "[straight path blocked]", side=-1)
    link("cancel", "fly", "<<extend>>", "[not an arrest, or unsafe]")
    link("fly", "notice", "<<include>>")
    for x, y, rows in cases.values():
        c.ellipse(x, y, RX, RY)
        c.lines(x, y + 5 - (len(rows) - 1) * 8, rows, size=14, gap=1.18)
    for spec in actors.values():
        c.actor(*spec)
    return c.save("use-case")


# ---------------------------------------------------------------- 3. State machine

def state_machine():
    c = Canvas(1440, 830)

    def state(x, y, w, h, name, *actions):
        c.rect(x, y, w, h, rx=14)
        c.text(x + w / 2, y + (22 if actions else h / 2 + 5), name, size=15, bold=True)
        if actions:
            c.path([(x, y + 32), (x + w, y + 32)], sw=1)
            c.lines(x + 12, y + 51, actions, anchor="start")

    def start(x, y):
        c.ellipse(x, y, 8, 8, fill=INK)

    def end(x, y):
        c.ellipse(x, y, 12, 12)
        c.ellipse(x, y, 7, 7, fill=INK)

    # one drone mission, from request to closing
    start(40, 130)
    c.path([(48, 130), (95, 130)], head="solid")
    state(95, 90, 235, 80, "Requested", "entry / find nearest ready drone")
    c.path([(330, 130), (500, 130)], head="solid")
    c.lines(415, 105, ["drone found", "/ reserve it"])
    state(500, 80, 240, 100, "Waiting for launch", "entry / send flight notice", "do / watch wind and rain")
    c.path([(740, 130), (1000, 130)], head="solid")
    c.lines(870, 88, ["pilot confirms", "[notice accepted, weather ok]", "/ take off"], gap=1.2)

    c.rect(1000, 40, 415, 540, rx=18, sw=1.8)
    c.text(1207, 66, "In flight", size=16, bold=True)
    c.path([(1000, 78), (1415, 78)], sw=1)
    start(1290, 100)
    c.path([(1290, 108), (1290, 135)], head="solid")
    state(1170, 135, 230, 85, "Flying out", "entry / tell dispatcher the", "minutes left")
    c.path([(1290, 220), (1290, 285)], head="solid")
    c.lines(1280, 247, ["over drop spot", "[spot is clear]"], anchor="end")
    state(1170, 285, 230, 100, "Lowering AED", "entry / hover at 30 m", "exit / save delivery time")
    c.path([(1290, 385), (1290, 455)], head="solid")
    c.text(1280, 425, "AED on the ground", anchor="end")
    state(1170, 455, 230, 80, "Returning", "entry / fly back to base")
    c.path([(1170, 180), (1030, 180), (1030, 500), (1170, 500)], head="solid")
    c.lines(1038, 385, ["cancelled, or", "[spot not clear]"], anchor="start", back=True)

    c.path([(212, 170), (212, 640)], head="solid")
    c.lines(222, 420, ["[no drone", "can go]"], anchor="start")
    c.path([(600, 180), (600, 560), (290, 560), (290, 640)], head="solid")
    c.lines(590, 330, ["cancelled,", "technical fault, or", "[weather too bad,", "or notice refused]"], anchor="end")

    c.path([(1000, 335), (890, 335)], head="solid")
    c.lines(945, 312, ["control", "link lost"], gap=1.1)
    state(660, 295, 230, 80, "Recovering", "entry / fly to recovery area")
    c.path([(775, 375), (775, 640)], head="solid")
    c.text(785, 510, "landed", anchor="start")

    c.path([(1290, 535), (1290, 612)], head="solid")
    c.text(1300, 602, "landed at base", anchor="start")
    c.polygon([(1290, 612), (1308, 630), (1290, 648), (1272, 630)])
    c.path([(1290, 648), (1290, 690)], head="solid")
    c.text(1300, 672, "[AED delivered]", anchor="start")
    c.path([(1272, 630), (1030, 630), (1030, 672), (900, 672)], head="solid")
    c.text(1150, 620, "[AED not delivered]")

    state(130, 640, 240, 80, "Not sent", "entry / save the reason")
    state(650, 640, 250, 80, "Aborted", "entry / save reason, file report")
    state(1165, 690, 250, 80, "Completed", "entry / ask for a new AED")
    for x, y in ((250, 720), (775, 720), (1290, 770)):
        c.path([(x, y), (x, y + 27)], head="solid")
        end(x, y + 39)
    return c.save("state-machine")


# ---------------------------------------------------------------- 4. Sequence diagram

def sequence():
    c = Canvas(1400, 1010)
    who = {"caller": (75, "Caller"), "dispatcher": (250, "112 dispatcher"), "system": (440, ":DispatchSystem"),
           "airspace": (625, ":IHATTYS"), "pilot": (795, "Drone pilot"), "drone": (965, ":Drone"),
           "volunteer": (1135, "Volunteer"), "crew": (1320, "Ambulance crew")}
    top, step = 150, 32
    rows = [  # number and text, from, to, kind
        ("1: call112(place)", "caller", "dispatcher"), ("1.1: openEmergency(point)", "dispatcher", "system"),
        ("1.1.1: findNeighbourhood(point)", "system", "system"), ("1.1.2: sendAmbulance(point)", "system", "crew"),
        ("1.1.3: findVolunteers(500 m)", "system", "system"), ("1.1.4: alert(point)", "system", "volunteer"),
        ("accepted", "volunteer", "system", "reply"), ("1.1.5: findNearestDrone(point)", "system", "system"),
        ("ALT", "a ready drone has a route"),
        ("1.1.6: sendNotice(route)", "system", "airspace"), ("accepted", "airspace", "system", "reply"),
        ("1.1.7: askToLaunch(mission)", "system", "pilot"), ("2: confirmLaunch()", "pilot", "system"),
        ("2.1: fly(route)", "system", "drone"), ("2.2: onItsWay(minutes)", "system", "dispatcher"),
        ("2.2.1: keepDoingCPR()", "dispatcher", "caller"), ("3: overDropSpot()", "drone", "pilot"),
        ("3.1: lowerAED()", "pilot", "drone"), ("3.2: delivered(point)", "pilot", "system"),
        ("3.2.1: fetchAED(point)", "system", "volunteer"), ("4: bringAED()", "volunteer", "caller"),
        ("ELSE", "no drone can go"), ("1.1.6: noDrone(reason)", "system", "dispatcher"), ("END",),
        ("5: arrived(time)", "crew", "system"), ("6: closeEmergency(finding, outcome, cause)", "crew", "system"),
    ]
    at = {i: top + i * step for i in range(len(rows))}
    bottom = at[len(rows) - 1] + 40
    for x, name in who.values():
        c.path([(x, 118), (x, bottom)], dash="6 5", sw=1.1)
        if name.startswith(":"):
            c.rect(x - 68, 72, 136, 34)
            c.text(x, 94, name, size=15, line="underline")
        else:
            c.actor(x, 24, name)
    # activation bars: lifeline, first row, last row
    for name, a, b in (("dispatcher", 0, 1), ("dispatcher", 14, 15), ("dispatcher", 22, 22), ("system", 1, 25),
                       ("airspace", 9, 10), ("pilot", 11, 12), ("pilot", 16, 18), ("drone", 13, 17),
                       ("volunteer", 5, 6), ("volunteer", 19, 20), ("crew", 3, 3), ("crew", 24, 25)):
        c.rect(who[name][0] - 6, at[a] - 6, 12, at[b] - at[a] + 16)
    alt, other, close = (next(i for i, r in enumerate(rows) if r[0] == k) for k in ("ALT", "ELSE", "END"))
    c.rect(14, at[alt] - 14, 1372, at[close] - at[alt] + 10, fill="none", sw=1.6)
    c.polygon([(14, at[alt] - 14), (62, at[alt] - 14), (62, at[alt] + 2), (52, at[alt] + 12), (14, at[alt] + 12)])
    c.text(37, at[alt] + 4, "alt", size=15, bold=True)
    c.text(86, at[alt] + 5, f"[{rows[alt][1]}]", anchor="start", bold=True, back=True)
    c.path([(14, at[other] - 12), (1386, at[other] - 12)], dash="8 5")
    c.text(86, at[other] + 7, f"[{rows[other][1]}]", anchor="start", bold=True, back=True)
    for i, r in enumerate(rows):
        if len(r) < 3:
            continue
        label, a, b = r[:3]
        y, xa, xb = at[i], who[a][0], who[b][0]
        if a == b:
            c.text(xa + 43, y + 8, label, anchor="start", back=True)
            c.path([(xa + 6, y - 4), (xa + 36, y - 4), (xa + 36, y + 11), (xa + 6, y + 11)], head="solid")
            continue
        d = 6 if xb > xa else -6
        reply = len(r) > 3
        c.text((xa + xb) / 2, y - 6, label, back=True)
        c.path([(xa + d, y), (xb - d, y)], dash="6 4" if reply else "", head="open" if reply else "solid")
    return c.save("sequence")


# ---------------------------------------------------------------- rendering

def to_png(svg, scale=2):
    """Opens the SVG in a hidden browser and saves a picture of it."""
    width, height = (int(svg.read_text(encoding="utf-8").split(f'{k}="')[1].split('"')[0]) for k in ("width", "height"))
    work = Path(tempfile.mkdtemp(prefix="diagram_"))
    page, shot = work / "page.html", work / "shot.png"
    page.write_text(f'<body style="margin:0"><img src="{svg.as_uri()}" width="{width}" height="{height}" '
                    f'style="display:block"></body>', encoding="utf-8")
    try:
        for browser in filter(lambda b: Path(b).exists(), BROWSERS):
            subprocess.run([browser, "--headless=new", "--disable-gpu", "--no-first-run", "--hide-scrollbars",
                            f"--user-data-dir={work / 'profile'}", f"--force-device-scale-factor={scale}",
                            f"--window-size={width},{height}", f"--screenshot={shot}", page.as_uri()],
                           capture_output=True, timeout=60)
            if shot.exists():                        # some browsers exit quietly without saving anything
                shutil.copyfile(shot, svg.with_suffix(".png"))
                return f"{svg.stem}.png: {width} x {height}, saved at {scale}x"
        return f"{svg.stem}: SVG written, but no browser could save the PNG"
    finally:
        shutil.rmtree(work, ignore_errors=True)


DIAGRAMS = {"er-diagram": er_diagram, "use-case": use_case, "state-machine": state_machine, "sequence": sequence}


def main():
    names = sys.argv[1:] or list(DIAGRAMS)
    with ThreadPoolExecutor(4) as pool:
        for line in pool.map(lambda n: to_png(DIAGRAMS[n]()), names):
            print(line)


if __name__ == "__main__":
    main()
