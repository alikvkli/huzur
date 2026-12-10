#!/usr/bin/env python3
"""Günün ayeti havuzu için Elmalılı'nın SADELEŞTİRİLMİŞ mealini çeker ve iki kaynaktan karşılaştırır.

Kullanım: python3 scripts/fetch-ayet.py [--cache DİZİN]
Girdi : scripts/ayet-adaylari.txt, scripts/ayet-elenenler.txt (elle elenenler)
Çıktı : docs/content/ayet-genisletme.json, docs/content/ayet-genisletme-raporu.md
Kaynak 1 (metin) : Tanzil «tr.yazir» (api.alquran.cloud)
Kaynak 2 (kontrol): kuranmeali.com «Elmalılı (sadeleştirilmiş)»
Noktalama, kesme işareti, inceltme (^), büyük/küçük harf ve boşluk farkı yok sayılır; harf farkı eler.
Metin elle yazılmaz ve düzeltilmez. Yalnız kesme işareti ’ yapılır ve boşluklar teklenir.
Yalnızca okur; panele/API'ye hiçbir şey yazmaz. Standart kütüphane.
"""
import argparse, html, json, re, tempfile, time, unicodedata, urllib.parse, urllib.request
from difflib import SequenceMatcher
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "docs/content/ayet-genisletme.json"
LOG = ROOT / "docs/content/ayet-genisletme-raporu.md"
LIVE = "https://cdn.huzur.cloudkit.com.tr/v1"
SOURCE = "Elmalılı Hamdi Yazır, Hak Dini Kur’an Dili (sadeleştirilmiş)"
PRIMARY = "https://api.alquran.cloud/v1/quran/tr.yazir"
MAX_CHARS = 400  # günlük kart/widget için editöryel üst sınır
SURAHS = """Fâtiha|Bakara|Âl-i İmrân|Nisâ|Mâide|En'âm|A'râf|Enfâl|Tevbe|Yûnus|Hûd|Yûsuf|Ra'd|İbrâhîm|Hicr|Nahl|İsrâ|Kehf|Meryem|Tâhâ|Enbiyâ|Hac|Mü'minûn|Nûr|Furkân|Şuarâ|Neml|Kasas|Ankebût|Rûm|Lokmân|Secde|Ahzâb|Sebe'|Fâtır|Yâsîn|Sâffât|Sâd|Zümer|Mü'min|Fussilet|Şûrâ|Zuhruf|Duhân|Câsiye|Ahkâf|Muhammed|Fetih|Hucurât|Kâf|Zâriyât|Tûr|Necm|Kamer|Rahmân|Vâkıa|Hadîd|Mücâdele|Haşr|Mümtehine|Saf|Cuma|Münâfikûn|Tegâbün|Talâk|Tahrîm|Mülk|Kalem|Hâkka|Meâric|Nûh|Cin|Müzzemmil|Müddessir|Kıyâmet|İnsân|Mürselât|Nebe|Naziât|Abese|Tekvîr|İnfitâr|Mutaffifîn|İnşikâk|Burûc|Târık|A'lâ|Gâşiye|Fecr|Beled|Şems|Leyl|Duhâ|İnşirâh|Tîn|Alak|Kadir|Beyyine|Zilzâl|Âdiyât|Kâria|Tekâsür|Asr|Hümeze|Fîl|Kureyş|Maûn|Kevser|Kâfirûn|Nasr|Tebbet|İhlâs|Felak|Nâs""".split("|")
assert len(SURAHS) == 114


def get(url, cache):
    path = cache / (re.sub(r"[^A-Za-z0-9]+", "_", url)[-150:] + ".txt")
    if path.exists():
        return path.read_text(encoding="utf-8")
    req = urllib.request.Request(url, headers={"User-Agent": "huzur-content-script"})
    for attempt in range(8):
        try:
            body = urllib.request.urlopen(req, timeout=60).read().decode("utf-8", "replace")
            break
        except Exception as error:
            if attempt == 7:
                raise
            retry = getattr(error, "headers", None) and error.headers.get("Retry-After")
            time.sleep(int(retry) + 1 if retry and retry.isdigit() else 10 * (attempt + 1))
    path.write_text(body, encoding="utf-8")
    time.sleep(0.6)  # kaynaklara yük bindirme
    return body


def tidy(text):
    return " ".join(unicodedata.normalize("NFC", html.unescape(text)).replace("´", "’").replace("'", "’").split())


def tanzil(cache):
    surahs = json.loads(get(PRIMARY, cache))["data"]["surahs"]
    return {(s["number"], a["numberInSurah"]): tidy(a["text"]) for s in surahs for a in s["ayahs"]}


def kuranmeali(surah, ayah, cache):
    page = get(f"https://www.kuranmeali.com/AyetKarsilastirma.php?sure={surah}&ayet={ayah}", cache)
    m = re.search(r"id='elmalilisade\+\d+'.*?<p[^>]*>(.*?)</p>", page, re.S)
    return tidy(re.sub(r"<[^>]+>", " ", m.group(1))) if m else ""


def letters(text):
    """Karşılaştırma anahtarı: yalnızca harf ve rakamlar."""
    text = text.replace("I", "ı").replace("İ", "i").lower()
    text = "".join(c for c in unicodedata.normalize("NFD", text) if c != "̂")
    return "".join(c for c in unicodedata.normalize("NFC", text) if c.isalnum())


def difference(a, b):
    wa, wb = a.split(), b.split()
    ka, kb = [letters(w) for w in wa], [letters(w) for w in wb]
    ops = [o for o in SequenceMatcher(None, ka, kb, autojunk=False).get_opcodes() if o[0] != "equal"]
    return "; ".join(f"«{' '.join(wa[i1:i2])}» ≠ «{' '.join(wb[j1:j2])}»" for _, i1, i2, j1, j2 in ops[:3])


def broken(text):
    """Kartta tek başına bozuk görünecek metin; düzeltilmez, elenir."""
    if text.count('"') % 2 or text.count("“") != text.count("”") or text.count("(") != text.count(")"):
        return "tırnak ya da parantez eşleşmiyor"
    if "()" in text:
        return "boş parantez"
    if text.endswith((",", ":", ";")):
        return "cümle tamamlanmıyor"
    return None


def spec_list(path):
    """'sure: a,b-c' satırları -> [(sure, ilk, son)]. '#' sonrası açıklamadır."""
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.split("#")[0].strip()
        if not line:
            continue
        surah, rest = line.split(":", 1)
        for part in rest.split(","):
            first, _, last = part.strip().partition("-")
            yield int(surah), int(first), int(last or first)


def label(surah, first, last):
    return f"{SURAHS[surah - 1]} {surah}:{first}" + (f"-{last}" if last != first else "")


def verse_keys(reference):
    m = re.search(r"(\d+):(\d+)(?:-(\d+))?$", reference)
    return [(int(m[1]), v) for v in range(int(m[2]), int(m[3] or m[2]) + 1)]


def live_verses(cache):
    version = json.loads(get(LIVE + "/manifest.json", cache))["bundles"]["content"]["version"]
    items = json.loads(get(f"{LIVE}/bundles/content/{version}.json", cache))["items"]
    ayet = [x for x in items if x["kind"] == "ayet"]
    return version, ayet, {k for x in ayet for k in verse_keys(x["reference"])}


def live_match(ayet, primary):
    """Canlı metinlerin kaynak metinle örtüşmesi: (birebir sayısı, ortalama kelime örtüşmesi %)."""
    equal, cover = 0, []
    for x in ayet:
        a = x["text"].split()
        b = " ".join(primary[k] for k in verse_keys(x["reference"])).split()
        ka, kb = [letters(w) for w in a], [letters(w) for w in b]
        blocks = SequenceMatcher(None, ka, kb, autojunk=False).get_matching_blocks()
        cover.append(sum(m.size for m in blocks) / len(ka))
        equal += letters(x["text"]) == letters(" ".join(b))
    return equal, round(100 * sum(cover) / len(cover))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cache", type=Path, default=Path(tempfile.gettempdir()) / "huzur-ayet-cache")
    cache = ap.parse_args().cache
    cache.mkdir(parents=True, exist_ok=True)

    version, live, used = live_verses(cache)
    live_count = len(live)
    primary = tanzil(cache)
    equal, cover = live_match(live, primary)
    rejected = {}
    for line in (ROOT / "scripts/ayet-elenenler.txt").read_text(encoding="utf-8").splitlines():
        if line.strip() and not line.startswith("#"):
            ref, reason = line.split(None, 1)
            rejected[ref] = reason.strip()

    items, mismatches, dropped = [], [], []
    for surah, first, last in spec_list(ROOT / "scripts/ayet-adaylari.txt"):
        ref = label(surah, first, last)
        keys = [(surah, v) for v in range(first, last + 1)]
        if any(k in used for k in keys):
            dropped.append((ref, "canlı pakette ya da listede zaten var"))
            continue
        texts, problem = [], None
        for _, v in keys:
            a, b = primary.get((surah, v), ""), kuranmeali(surah, v, cache)
            if not a or not b:
                problem = ("dropped", f"{v}. ayet {'Tanzil' if not a else 'kuranmeali.com'} kaynağında yok")
                break
            if letters(a) != letters(b):
                problem = ("mismatch", f"{v}. ayet: {difference(a, b)}")
                break
            texts.append(a)
        if problem:
            (mismatches if problem[0] == "mismatch" else dropped).append((ref, problem[1]))
            continue
        text = " ".join(texts)
        key = f"{surah}:{first}" + (f"-{last}" if last != first else "")
        if key in rejected:
            dropped.append((ref, rejected[key]))
        elif defect := broken(text):
            dropped.append((ref, defect))
        elif len(text) > MAX_CHARS:
            dropped.append((ref, f"uzun ({len(text)} karakter > {MAX_CHARS})"))
        else:
            used.update(keys)
            items.append({"id": f"a{101 + len(items)}", "kind": "ayet", "text": text, "reference": ref,
                          "source": SOURCE, "reviewed": False})

    OUT.write_text(json.dumps({"items": items}, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    header = f"""# Ayet havuzu genişletme raporu (#20)

`scripts/fetch-ayet.py` üretir; elle düzenlenmez. İçe aktarma dosyası: `docs/content/ayet-genisletme.json`.

## Sayılar

| | Adet |
|---|---|
| Canlı content paketi v{version} içindeki ayet | {live_count} |
| Yeni ayet (iki kaynakta aynı) | **{len(items)}** |
| Toplam (içe aktarma sonrası) | **{live_count + len(items)}** |
| Kaynak uyuşmazlığı nedeniyle alınmayan | {len(mismatches)} |
| Diğer nedenlerle elenen | {len(dropped)} |

## Kaynaklar

- Metin: [Tanzil `tr.yazir`]({PRIMARY}) (Elmalılı, sadeleştirilmiş).
- Kontrol: [kuranmeali.com, «Elmalılı (sadeleştirilmiş)»](https://www.kuranmeali.com/AyetKarsilastirma.php?sure=1&ayet=1).
- quran.com meali no. 52 de aynı metin (6236 ayetin tamamı Tanzil ile aynı).
- `source` alanı: «{SOURCE}».
- Karşılaştırmada noktalama, kesme işareti, inceltme (^), büyük/küçük harf ve boşluk yok sayılır; harf farkı eler.

## Yayından önce bilinmesi gerekenler

1. **Canlıdaki üslupla aynı değil.** Canlıdaki {live_count} ayet yayımlanmış bir sadeleştirmeden alınmamış; kaynak
   etiketleri «Huzur tarafından günümüz Türkçesine uyarlanmıştır» ya da «Kur'ân-ı Kerîm». Tanzil metniyle birebir aynı
   olan yalnız **{equal}/{live_count}**, ortalama kelime örtüşmesi **%{cover}**. Bu dosya en yakın yayımlanmış sadeleştirmeyi
   kullanır; uygulamada iki metin yine biraz farklı okunacak (örn. «ilâh», «Onun için», parantezli açıklamalar).
2. **İki kaynak bağımsız dizgi değil.** Metinleri aynı; ortak dizgi hatalarını bu kontrol yakalamaz. Dosyada görülen
   bozuk ya da bağlama muhtaç metinler elle elendi (`scripts/ayet-elenenler.txt`).
3. **İlmi kontrol yapılmadı.** Dosyada tümü `reviewed: false`. Ayet seçimi (bağlamsız okunabilirlik) editöryel bir tercihtir.

## Panele aktarma

```bash
export HUZUR_ADMIN_API=...        # yönetim API'sinin kök adresi
export HUZUR_ADMIN_USER=...
export HUZUR_ADMIN_PASSWORD=...
python3 scripts/import-ayet.py            # deneme: yalnız listeler, yazmaz
python3 scripts/import-ayet.py --apply    # kaydeder
```

Panelde zaten bulunan ayetler (sure:ayet) atlanır; betik yeniden çalıştırılabilir.

**Dikkat:** API'ye kaydetmek öğeyi doğrudan onaylı sayar ve otomatik yayını sıraya alır
(`ContentItemService.create` → `Approvals.saved`). Taslak olarak bekletme yok: içerik kontrolü `--apply`
**öncesinde** bitmeli.
"""
    lines = [header, f"## Uyuşmayanlar (Tanzil ≠ kuranmeali.com)", ""]
    lines += [f"- {r}: {why}" for r, why in mismatches]
    lines += ["", "## Diğer elenenler", ""] + [f"- {r}: {why}" for r, why in dropped]
    LOG.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"yeni={len(items)} toplam={live_count + len(items)} uyuşmaz={len(mismatches)} elenen={len(dropped)}")


if __name__ == "__main__":
    main()
