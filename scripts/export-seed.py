#!/usr/bin/env python3
"""Uygulamanın bugünkü verisinden docs/platform/seed/*.json üretir (sözleşme §8.2, §8.3).

Kullanım: python3 scripts/export-seed.py            # dosyaları yazar
          python3 scripts/export-seed.py --check    # üretilenle diskteki aynı mı (CI)
Yalnızca standart kütüphane. Kaynaklar VakitKit/Resources, App/Widgets String Catalog'ları ve
CalculationMethod/Kerahat/UserSettings kaynak kodudur.
"""
import json, re, subprocess, sys, tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
KIT = ROOT / "Packages/VakitKit/Sources/VakitKit"
OUT = ROOT / "docs/platform/seed"
CATALOG_ROOT = ROOT
REVIEWED_AT = "2026-12-09T00:00:00Z"


def load(p):
    return json.loads(Path(p).read_text(encoding="utf-8"))


def content():
    items = []
    for x in load(KIT / "Resources/content_tr.json"):
        source = "Kur'ân-ı Kerîm" if x["kind"] == "ayet" else x["reference"].split(",")[0].split(";")[0].strip()
        items.append({"id": x["id"], "kind": x["kind"], "text": x["text"], "reference": x["reference"],
                      "source": source, "reviewed": True, "reviewedAt": REVIEWED_AT})
    return {"items": items}


def dhikr():
    items = []
    for i, x in enumerate(load(KIT / "Resources/dhikr_tr.json")):
        items.append({"key": x["key"], "name": x["name"], "target": x["target"] or 0,
                      "source": x.get("source") or "", "sortOrder": i})
    return {"items": items}


def add_days(iso, n):
    from datetime import date, timedelta
    return (date.fromisoformat(iso) + timedelta(days=n)).isoformat()


def ramadan():
    years = []
    for x in load(KIT / "Resources/ramadan_tr.json"):
        # Paket sözleşmesinde end = Ramazan'dan sonraki ilk gün (Bayram); kaynakta son Ramazan günü.
        last = x["end"]
        years.append({"hijriYear": x["hijriYear"], "start": x["start"], "end": add_days(last, 1),
                      "specialDays": [{"date": add_days(x["start"], 26), "key": "kadir"},
                                      {"date": last, "key": "arife"},
                                      {"date": add_days(last, 1), "key": "bayram"}],
                      "source": x["source"], "reviewed": x["reviewed"]})
    return {"years": years}


def cities():
    src = (ROOT / "App/Sources/Services/TurkishCities.swift")
    if not src.exists():  # PV-T44 sonrası kaynak kaldırılır; tohum dosyası kaynak olur.
        return load(OUT / "cities.json")
    pat = re.compile(r'TurkishCity\(plateCode: (\d+), name: "([^"]+)", latitude: ([\d.]+), longitude: ([\d.]+), isFeatured: (true|false)\)')
    items = [{"plateCode": int(p), "name": n, "latitude": float(la), "longitude": float(lo),
              "elevation": 0, "featured": f == "true"} for p, n, la, lo, f in pat.findall(src.read_text(encoding="utf-8"))]
    return {"items": sorted(items, key=lambda c: c["plateCode"])}


def calc():
    text = (KIT / "PrayerTimes/CalculationMethod.swift").read_text(encoding="utf-8")
    names = dict(re.findall(r'case \.(\w+): String\(localized: "([^"]+)"\)', text.split("var displayName")[2]))
    body = text.split("public var parameters")[1]
    prayers = ["imsak", "gunes", "ogle", "ikindi", "aksam", "yatsi"]
    methods = []
    for mid in ["diyanet", "muslimWorldLeague", "isna", "ummAlQura", "egypt"]:
        m = re.search(r"case \.%s:(.*?)(?=\n        case \.|\n        \}\n    \})" % mid, body, re.S).group(1)
        fajr = float(re.search(r"fajrAngle: ([\d.]+)", m).group(1))
        isha = re.search(r"ishaAngle: ([\d.]+)", m)
        interval = re.search(r"ishaInterval: (\d+)", m)
        temkin = {p: 0 for p in prayers}
        t = re.search(r"temkin: \[([^\]]*)\]", m)
        if t:
            for p, v in re.findall(r"\.(\w+): (-?\d+)", t.group(1)):
                temkin[p] = int(v)
        e = {"id": mid, "name": names[mid], "fajrAngle": fajr}
        if interval:
            e["ishaInterval"] = int(interval.group(1))
        else:
            e["ishaAngle"] = float(isha.group(1))
        e["temkin"] = temkin
        methods.append(e)
    ker = (KIT / "Kerahat/Kerahat.swift").read_text(encoding="utf-8")
    kv = {k: int(v) for k, v in re.findall(r"(afterSunrise|beforeNoon|beforeSunset)Minutes: Int = (\d+)", ker)}
    us = (KIT / "Settings/UserSettings.swift").read_text(encoding="utf-8")
    vt = re.search(r"verseTime = TimeOfDay\(hour: (\d+), minute: (\d+)\)", us)
    ht = re.search(r"hadithTime = TimeOfDay\(hour: (\d+), minute: (\d+)\)", us)
    hhmm = lambda m: "%02d:%02d" % (int(m.group(1)), int(m.group(2)))
    ints = lambda pat: [int(v) for v in re.search(pat, us).group(1).split(",")]
    return {"methods": methods,
            "kerahat": {"afterSunrise": kv["afterSunrise"], "beforeNoon": kv["beforeNoon"], "beforeSunset": kv["beforeSunset"]},
            "defaults": {"method": "diyanet", "asr": "standard", "verseTime": hhmm(vt), "hadithTime": hhmm(ht)},
            "reminderOptions": ints(r"reminderOptions = \[([^\]]*)\]"),
            "sahurReminderOptions": ints(r"sahurReminderOptions = \[([^\]]*)\]")}


GROUPS = [  # (yol parçası, grup adı); ilk eşleşen kazanır
    ("Views/Home", "Ana ekran"), ("Views/Settings", "Ayarlar"), ("Views/Ramadan", "Ramazan"),
    ("Views/Dhikr", "Zikirmatik"), ("Views/Qibla", "Kıble"), ("Views/Tracking", "Namaz takibi"),
    ("Views/Onboarding", "Karşılama"), ("Widgets/", "Widget"), ("Ramadan/", "Ramazan"),
    ("Dhikr/", "Zikirmatik"), ("Kerahat/", "Kerahat"), ("Qibla/", "Kıble"), ("Tracking/", "Namaz takibi"),
    ("Notifications/", "Bildirimler"), ("Content/", "Günün içeriği"), ("PrayerTimes/", "Vakitler"),
    ("Settings/", "Ayarlar"), ("Services/", "Bildirimler"), ("Views/", "Ana ekran"),
]


def copy():
    files = [(str(p.relative_to(ROOT)), p.read_text(encoding="utf-8"))
             for base in ("App/Sources", "Widgets/Sources", "Packages/VakitKit/Sources")
             for p in sorted((ROOT / base).rglob("*.swift"))]
    strings = {}
    for cat in ("App/Resources/Localizable.xcstrings", "Widgets/Resources/Localizable.xcstrings"):
        for key, v in load(CATALOG_ROOT / cat)["strings"].items():
            loc = v.get("localizations", {}).get("tr", {}).get("stringUnit", {}).get("value", key)
            needle = key.split("%")[0].split("\n")[0]
            group = "Genel"
            if needle:
                hit = next((p for p, t in files if needle in t), None)
                if hit:
                    group = next((g for part, g in GROUPS if part in hit), "Genel")
            elif cat.startswith("Widgets"):
                group = "Widget"
            if key in {"Günün Duası", "Kerahat vakti"}:
                group = "Günün içeriği" if key == "Günün Duası" else "Kerahat"
            if key not in strings:
                strings[key] = {"tr": loc, "group": group}
    return {"strings": dict(sorted(strings.items()))}


def config():
    c = load(KIT / "Resources/remote_defaults/remote_default_config.json")
    flags = c["flags"]
    for k in ("tracking", "kerahat", "dailyContent", "favorites", "widgets", "announcements", "dhikr"):
        flags.setdefault(k, True)
    flags["kerahat"] = False
    c["flags"] = flags
    return c


def main():
    global ROOT, KIT
    if (KIT / "Resources/content_tr.json").exists():
        write_seed()
        return
    # v2 builds consume the seed. Re-export the one-time migration from its original source.
    with tempfile.TemporaryDirectory() as directory:
        archive = subprocess.check_output(["git", "archive", "09fe386"], cwd=ROOT)
        subprocess.run(["tar", "-xf", "-", "-C", directory], input=archive, check=True)
        ROOT = Path(directory)
        KIT = ROOT / "Packages/VakitKit/Sources/VakitKit"
        write_seed()


def write_seed():
    check = "--check" in sys.argv
    OUT.mkdir(parents=True, exist_ok=True)
    bad = []
    for name, fn in [("content", content), ("dhikr", dhikr), ("ramadan", ramadan), ("cities", cities),
                     ("calc", calc), ("copy", copy), ("config", config)]:
        text = json.dumps(fn(), ensure_ascii=False, indent=2) + "\n"
        path = OUT / f"{name}.json"
        if check:
            if not path.exists() or path.read_text(encoding="utf-8") != text:
                bad.append(name)
        else:
            path.write_text(text, encoding="utf-8")
    if bad:
        sys.exit("Tohum güncel değil: " + ", ".join(bad))


if __name__ == "__main__":
    main()
