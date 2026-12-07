#!/usr/bin/env python3
"""Diyanet resmi namaz vakitlerini 81 il merkezi için çekip regresyon fixture'ı üretir. (T-040, NFR-002)

Kaynak: https://namazvakitleri.diyanet.gov.tr — her ilçe sayfasındaki "Yıllık Namaz Vakti" tablosu.
İl → ilçe listesi sitenin kendi açılır menüsünün kullandığı uç noktadan alınır:
  /tr-TR/home/GetRegList?ChangeType=state&CountryId=2&Culture=tr-TR&StateId=<il>

İl merkezi koordinatları uygulamanın App/Sources/Services/TurkishCities.swift listesinden okunur;
böylece test uygulamanın kullanıcıya sunduğu konumlarla birebir aynı girdiyi kullanır.

Kullanım (yalnızca standart kütüphane; ağ yalnızca bu betikte kullanılır, uygulamada değil):
  python3 scripts/fetch_diyanet_reference.py              # örneklem fixture'ını yazar
  python3 scripts/fetch_diyanet_reference.py --full out.json  # ayrıca tüm yılı (analiz için) yazar
"""
from __future__ import annotations

import argparse
import datetime as dt
import html
import json
import pathlib
import re
import sys
import time
import unicodedata
import urllib.parse
import urllib.request

BASE = "https://namazvakitleri.diyanet.gov.tr"
UA = "Mozilla/5.0 (HuzurKit regression fixture script)"
ROOT = pathlib.Path(__file__).resolve().parent.parent
CITIES_SWIFT = ROOT / "App/Sources/Services/TurkishCities.swift"
FIXTURE = ROOT / "Packages/HuzurKit/Tests/HuzurKitTests/Fixtures/diyanet_81_il.json"
PRAYERS = ["imsak", "gunes", "ogle", "ikindi", "aksam", "yatsi"]
MONTHS = {m: i + 1 for i, m in enumerate(
    ["Ocak", "Şubat", "Mart", "Nisan", "Mayıs", "Haziran",
     "Temmuz", "Ağustos", "Eylül", "Ekim", "Kasım", "Aralık"])}

# Diyanet'te il merkezi ilçesinin adı il adından farklı olan iller.
# Önce il adıyla aynı adlı ilçe aranır, sonra bu takma adlar.
CENTER_ALIASES = {
    "hatay": ["antakya"],
    "kocaeli": ["izmit"],
    "sakarya": ["adapazari"],
    "mersin": ["icel"],
    "afyonkarahisar": ["afyon"],
}


def norm(s: str) -> str:
    s = s.replace("İ", "I").replace("ı", "i").lower()
    s = unicodedata.normalize("NFKD", s)
    return "".join(c for c in s if c.isalnum() and not unicodedata.combining(c))


def get(url: str) -> str:
    for attempt in range(4):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": UA})
            with urllib.request.urlopen(req, timeout=60) as r:
                return r.read().decode("utf-8")
        except Exception as e:  # noqa: BLE001
            if attempt == 3:
                raise
            print(f"  tekrar ({e}): {url}", file=sys.stderr)
            time.sleep(2 + attempt * 3)
    raise RuntimeError("unreachable")


def app_cities() -> list[dict]:
    src = CITIES_SWIFT.read_text(encoding="utf-8")
    pat = re.compile(r'plateCode: (\d+), name: "([^"]+)", latitude: ([\d.]+), longitude: ([\d.]+)')
    cities = [dict(plate=int(p), name=n, lat=float(la), lon=float(lo)) for p, n, la, lo in pat.findall(src)]
    assert len(cities) == 81, len(cities)
    return sorted(cities, key=lambda c: c["plate"])


def diyanet_states(sample_html: str) -> dict[str, str]:
    i = sample_html.find('name="state"')
    block = sample_html[i:sample_html.find("</select>", i)]
    return {norm(html.unescape(n)): v for v, n in re.findall(r'<option value="(\d+)">([^<]+)</option>', block)}


def center_district(state_id: str, city_name: str) -> dict:
    q = urllib.parse.urlencode(dict(ChangeType="state", CountryId=2, Culture="tr-TR", StateId=state_id))
    data = json.loads(get(f"{BASE}/tr-TR/home/GetRegList?{q}"))
    districts = data["StateRegionList"]
    want = [norm(city_name)] + CENTER_ALIASES.get(norm(city_name), [])
    for w in want:
        for d in districts:
            if norm(d["IlceAdi"]) == w:
                return d
    raise LookupError(f"{city_name}: merkez ilçe bulunamadı: {[d['IlceAdi'] for d in districts]}")


def yearly_table(page: str) -> dict[str, list[str]]:
    i = page.find('aria-describedby="table-caption-yearly"')
    body = page[page.find("<tbody>", i):page.find("</tbody>", i)]
    rows = {}
    for tr in re.findall(r"<tr>(.*?)</tr>", body, re.S):
        tds = [html.unescape(t).strip() for t in re.findall(r"<td>(.*?)</td>", tr, re.S)]
        d, mon, y = tds[0].split()[:3]
        key = dt.date(int(y), MONTHS[mon], int(d)).isoformat()
        rows[key] = tds[2:8]
    return rows


def sample_dates(year: int) -> list[str]:
    days = {dt.date(year, m, d) for m in range(1, 13) for d in (1, 15)}
    # Ekinoks / gündönümü civarı (en uç deklinasyon ve en hızlı değişim).
    days |= {dt.date(year, 3, 20), dt.date(year, 6, 21), dt.date(year, 9, 23), dt.date(year, 12, 21)}
    return sorted(d.isoformat() for d in days)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--full", help="tüm yılı bu dosyaya da yaz (analiz için, repoya girmez)")
    args = ap.parse_args()

    first = get(f"{BASE}/tr-TR/9541/istanbul-icin-namaz-vakti")
    states = diyanet_states(first)
    assert len(states) == 81, len(states)

    out_cities, full = [], {}
    for c in app_cities():
        sid = states[norm(c["name"])]
        dist = center_district(sid, c["name"])
        url = BASE + dist["IlceUrl"]
        print(f"{c['plate']:02d} {c['name']:<16} → {dist['IlceAdi']} ({dist['IlceID']})", file=sys.stderr)
        table = yearly_table(get(url))
        assert len(table) >= 365, (c["name"], len(table))
        full[c["plate"]] = table
        out_cities.append(dict(plate=c["plate"], name=c["name"], latitude=c["lat"], longitude=c["lon"],
                               diyanetDistrictId=int(dist["IlceID"]), url=url, rows={}))
        time.sleep(0.5)

    year = int(min(next(iter(full.values()))).split("-")[0])
    dates = sample_dates(year)
    for c in out_cities:
        c["rows"] = {d: full[c["plate"]][d] for d in dates}

    fixture = dict(
        source="Diyanet İşleri Başkanlığı — namazvakitleri.diyanet.gov.tr, il merkezi ilçe sayfaları, 'Yıllık Namaz Vakti' tablosu",
        sourceUrl=BASE + "/tr-TR/{diyanetDistrictId}/...",
        fetchedAt=dt.date.today().isoformat(),
        script="scripts/fetch_diyanet_reference.py",
        timeZone="Europe/Istanbul",
        coordinatesSource="App/Sources/Services/TurkishCities.swift",
        columns=PRAYERS,
        dates=dates,
        cities=out_cities,
    )
    FIXTURE.parent.mkdir(parents=True, exist_ok=True)
    FIXTURE.write_text(json.dumps(fixture, ensure_ascii=False, separators=(",", ":"))
                       .replace(',{"plate"', ',\n{"plate"').replace('"cities":[{', '"cities":[\n{') + "\n", encoding="utf-8")
    print(f"yazıldı: {FIXTURE} ({len(out_cities)} il × {len(dates)} gün)", file=sys.stderr)

    if args.full:
        pathlib.Path(args.full).write_text(json.dumps(dict(
            fetchedAt=fixture["fetchedAt"],
            cities=[dict(plate=c["plate"], name=c["name"], latitude=c["latitude"], longitude=c["longitude"],
                         rows=full[c["plate"]]) for c in out_cities]), ensure_ascii=False), encoding="utf-8")


if __name__ == "__main__":
    main()
