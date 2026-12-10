#!/usr/bin/env python3
"""Günün ayeti havuzu için Elmalılı'nın ORİJİNAL mealini çeker ve iki kaynaktan doğrular.

Kullanım: python3 scripts/fetch-ayet.py [--cache DİZİN]
Girdi : scripts/ayet-adaylari.txt, scripts/ayet-elenenler.txt (elle elenenler)
Çıktı : docs/content/ayet-genisletme.json, docs/content/ayet-genisletme-raporu.md
Kaynak 1 (metin) : tr.wikisource.org "Kur'an/<Sure> Suresi" (Elmalılı meali)
Kaynak 2 (kontrol): kuranmeali.com "Elmalılı Meali (Orijinal)"
Karşılaştırma harf harftir; yalnızca noktalama, kesme işareti, inceltme (^), büyük/küçük harf ve
boşluk farkı yok sayılır. Yalnızca okur; panele/API'ye hiçbir şey yazmaz. Standart kütüphane.
"""
import argparse, html, json, re, tempfile, time, unicodedata, urllib.parse, urllib.request
from difflib import SequenceMatcher
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "docs/content/ayet-genisletme.json"
LOG = ROOT / "docs/content/ayet-genisletme-raporu.md"
LIVE = "https://cdn.huzur.cloudkit.com.tr/v1"
SOURCE = "Elmalılı Hamdi Yazır, Hak Dini Kur’an Dili"
MAX_CHARS = 400  # günlük kart/widget için editöryel üst sınır
# İki kaynakta da aynı çıkan bilinen dizgi hataları (örn. «mağfiret» yerine «mağrifet»): eşleşse de elenir.
SHARED_TYPOS = ("mağrifet", "verildği", "şefahat", "ittat", "eşitecek", "ölülerin diriltir", "muhassar",
                "dördürülüp", "ne kazanacağımı", "çoşsun", "Ye o iyman")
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


def wikisource(surah, cache):
    q = urllib.parse.urlencode({"action": "query", "prop": "revisions", "rvprop": "content|ids", "rvslots": "main",
                                "titles": f"Kur'an/{SURAHS[surah - 1]} Suresi", "redirects": 1, "format": "json"})
    page = next(iter(json.loads(get("https://tr.wikisource.org/w/api.php?" + q + f"&_s={surah}", cache))["query"]["pages"].values()))
    rev = page["revisions"][0]
    wiki = re.sub(r"<ref[^>]*/>|<ref.*?</ref>|<!--.*?-->", "", rev["slots"]["main"]["*"], flags=re.S)
    parts = re.split(r"\{\{\s*kısım\s*\|[^|{}]*\|\s*(\d+)\s*\}\}", wiki)
    verses = {}
    for number, body in zip(parts[1::2], parts[2::2]):
        body = re.split(r"\n\s*(?:==|\{\{|\[\[Kategori|----)", body)[0]
        body = re.sub(r"\[\[(?:[^|\]]*\|)?([^\]]*)\]\]", r"\1", body)
        body = re.sub(r"<[^>]+>|'{2,}", " ", body)
        verses[int(number)] = tidy(body)
    return verses, rev["revid"]


def kuranmeali(surah, ayah, cache):
    page = get(f"https://www.kuranmeali.com/AyetKarsilastirma.php?sure={surah}&ayet={ayah}", cache)
    m = re.search(r"id='elmaliliorj\+\d+'.*?<p[^>]*>(.*?)</p>", page, re.S)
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


def live_verses(cache):
    version = json.loads(get(LIVE + "/manifest.json", cache))["bundles"]["content"]["version"]
    items = json.loads(get(f"{LIVE}/bundles/content/{version}.json", cache))["items"]
    used = set()
    ayet = [x for x in items if x["kind"] == "ayet"]
    for x in ayet:
        m = re.search(r"(\d+):(\d+)(?:-(\d+))?$", x["reference"])
        used.update((int(m[1]), v) for v in range(int(m[2]), int(m[3] or m[2]) + 1))
    return version, len(ayet), used


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cache", type=Path, default=Path(tempfile.gettempdir()) / "huzur-ayet-cache")
    cache = ap.parse_args().cache
    cache.mkdir(parents=True, exist_ok=True)

    version, live_count, used = live_verses(cache)
    rejected = {}
    for line in (ROOT / "scripts/ayet-elenenler.txt").read_text(encoding="utf-8").splitlines():
        if line.strip() and not line.startswith("#"):
            ref, reason = line.split(None, 1)
            rejected[ref] = reason.strip()

    items, mismatches, dropped, revisions, pages = [], [], [], {}, {}
    for surah, first, last in spec_list(ROOT / "scripts/ayet-adaylari.txt"):
        ref = label(surah, first, last)
        keys = [(surah, v) for v in range(first, last + 1)]
        if any(k in used for k in keys):
            dropped.append((ref, "canlı pakette ya da listede zaten var"))
            continue
        if surah not in pages:
            pages[surah], revisions[surah] = wikisource(surah, cache)
        texts, problem = [], None
        for _, v in keys:
            a, b = pages[surah].get(v, ""), kuranmeali(surah, v, cache)
            if not a or not b:
                problem = ("dropped", f"{v}. ayet {'Vikikaynak' if not a else 'kuranmeali.com'} kaynağında yok")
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
        elif typo := next((t for t in SHARED_TYPOS if t.lower() in text.lower()), None):
            dropped.append((ref, f"metin şüphesi: iki kaynakta ortak dizgi hatası («{typo}»)"))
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

- Metin: [Vikikaynak, «Kur'an/… Suresi»](https://tr.wikisource.org/wiki/Kur%27an) (Muhammed Hamdi Yazır meali; sayfa sürümleri en altta).
- Kontrol: [kuranmeali.com, «Elmalılı Meali (Orijinal)»](https://www.kuranmeali.com/AyetKarsilastirma.php?sure=1&ayet=1).
- Kullanılmadı: quran.com (52), tanzil / alquran.cloud `tr.yazir`. Bunlar orijinal değil, sadeleştirilmiş metin veriyor.
  Tanzil metni yalnızca bir kez, kesik ayet aramak için uzunluk karşılaştırmasında kullanıldı.
- Arapça metin yok: içerik şemasında böyle bir alan yok. Kısa alıntı alanı da yok.
- Karşılaştırmada noktalama, kesme işareti, inceltme (^), büyük/küçük harf ve boşluk yok sayılır; harf farkı eler.

## Yayından önce bakılması gerekenler

1. **İki kaynak tam bağımsız değil.** Bazı dizgi hatalarını ortak taşıyorlar («mağfiret» yerine «mağrifet», 48:4'ün
   yarıda kesilmesi), yani muhtemelen aynı dijital dizgiden geliyorlar. Görülen hatalılar elendi; görülmeyen kalmış
   olabilir. Yayından önce basılı/eleştirmeli bir nüshadan göz kontrolü yapılmalı.
2. **Dil eski.** «Deki», «halâl», «iyman edib» gibi yazımlar bilerek aynen bırakıldı. Canlıdaki 58 ayet ise günümüz
   Türkçesine uyarlanmış; uygulamada iki üslup yan yana görünecek.
3. **İlmi kontrol yapılmadı.** Dosyada tümü `reviewed: false`. Ayet seçimi (bağlamsız okunabilirlik) editöryel bir tercihtir.

## Panele aktarma

Panelde toplu içe aktarma yok. Her öğe panelden ya da `POST /admin/v1/content-items` ile (oturum + CSRF) girilir;
gövde: `{{"kind", "text", "reference", "source"}}`. `id` ve `reviewed` alanları gönderilmez; kimliği panel verir.

**Dikkat:** API'ye ya da panele kaydetmek öğeyi doğrudan onaylı sayar ve otomatik yayını sıraya alır
(`ContentItemService.create` → `Approvals.saved`). Taslak olarak bekletme yok: içerik kontrolü **kaydetmeden önce** bitmeli.
Aynı dosya ikinci kez aktarılırsa kayıtlar çoğalır.
"""
    lines = [header, f"## Uyuşmayanlar (Vikikaynak ≠ kuranmeali.com)", ""]
    lines += [f"- {r}: {why}" for r, why in mismatches]
    lines += ["", "## Diğer elenenler", ""] + [f"- {r}: {why}" for r, why in dropped]
    lines += ["", "## Vikikaynak sayfa sürümleri (oldid)", "",
              ", ".join(f"{s}: {r}" for s, r in sorted(revisions.items()))]
    LOG.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"yeni={len(items)} toplam={live_count + len(items)} uyuşmaz={len(mismatches)} elenen={len(dropped)}")


if __name__ == "__main__":
    main()
