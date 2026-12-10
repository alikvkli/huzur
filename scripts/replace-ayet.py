#!/usr/bin/env python3
"""Canlıdaki uyarlanmış ayet metinlerini yayımlanmış sadeleştirilmiş Elmalılı mealiyle değiştirir (#20).

Kullanım: python3 scripts/replace-ayet.py [--dry-run | --apply] [--cache DİZİN]
Ortam   : HUZUR_ADMIN_API, HUZUR_ADMIN_USER, HUZUR_ADMIN_PASSWORD (--apply için zorunlu)

Varsayılan --dry-run panele hiçbir şey yazmaz; docs/content/ayet-degistirme-plani.json dosyasını üretir.
Ortam değişkenleri tanımlıysa panel listesinden, değilse uygulamanın okuduğu herkese açık content
paketinden okur. --apply plan dosyasını uygular (yeniden hesaplamaz): yalnız text ve source değişir.
Planlanandan farklı hale gelmiş ya da onayı geri çekilmiş öğe atlanır; betik yeniden çalıştırılabilir.
Metin fetch-ayet.py ile aynı iki kaynaktan gelir, elle yazılmaz; kaynaklar uyuşmazsa öğe değişmez.
"""
import argparse, importlib.util, json, os, sys, tempfile, urllib.error
from pathlib import Path

sys.dont_write_bytecode = True
SCRIPTS = Path(__file__).resolve().parent
PLAN = SCRIPTS.parent / "docs/content/ayet-degistirme-plani.json"


def load(name):
    spec = importlib.util.spec_from_file_location(name.replace("-", "_"), SCRIPTS / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


fetch, admin = load("fetch-ayet"), load("import-ayet")


def build_plan(items, origin, cache):
    primary = fetch.tanzil(cache)
    changes, unchanged, mismatches = [], [], []
    for x in sorted((x for x in items if x["kind"] == "ayet"), key=lambda x: fetch.verse_keys(x["reference"])):
        adapted = "Huzur tarafından günümüz Türkçesine uyarlanmıştır" in x["source"]
        if not adapted and fetch.tidy(x["source"]) != fetch.tidy("Kur'ân-ı Kerîm"):
            continue
        entry = {"id": x["id"], "reference": x["reference"]}
        texts, problem = [], None
        for surah, verse in fetch.verse_keys(x["reference"]):
            a, b = primary.get((surah, verse), ""), fetch.kuranmeali(surah, verse, cache)
            if not a or not b:
                problem = f"{verse}. ayet {'Tanzil' if not a else 'kuranmeali.com'} kaynağında yok"
            elif fetch.letters(a) != fetch.letters(b):
                problem = f"{verse}. ayet: {fetch.difference(a, b)}"
            if problem:
                break
            texts.append(a)
        if problem:
            mismatches.append({**entry, "reason": problem})
            continue
        text = " ".join(texts)
        if x["text"] == text and (not adapted or x["source"] == fetch.SOURCE):
            unchanged.append(entry)
            continue
        warnings = [w for w in (fetch.broken(text),) if w]
        if len(text) > fetch.MAX_CHARS:
            warnings.append(f"uzun ({len(text)} karakter > {fetch.MAX_CHARS})")
        entry.update(oldText=x["text"], newText=text, oldSource=x["source"])
        changes.append({**entry, "warnings": warnings} if warnings else entry)
    return {"origin": origin, "newSource": fetch.SOURCE, "items": changes,
            "unchanged": unchanged, "mismatches": mismatches}


def report(plan):
    warned = [x for x in plan["items"] if "warnings" in x]
    print(f"kaynak: {plan['origin']}")
    print(f"değişecek={len(plan['items'])} aynı={len(plan['unchanged'])} "
          f"uyuşmaz={len(plan['mismatches'])} uyarılı={len(warned)}")
    for x in plan["mismatches"]:
        print(f"  uyuşmaz: {x['reference']}: {x['reason']}")
    for x in warned:
        print(f"  uyarı: {x['reference']}: {'; '.join(x['warnings'])}")


def apply(api, plan):
    current = {x["id"]: x for x in api.items()}
    source, updated, done, skipped = plan["newSource"], 0, 0, []
    for entry in plan["items"]:
        item = current.get(entry["id"])
        if not item:
            skipped.append((entry["reference"], "panelde yok"))
        elif item["text"] == entry["newText"] and item["source"] == source:
            done += 1
        elif (item["text"], item["source"], item["reference"]) != (
                entry["oldText"], entry["oldSource"], entry["reference"]):
            skipped.append((entry["reference"], "plan hazırlandıktan sonra değişmiş"))
        elif not item["reviewed"]:
            skipped.append((entry["reference"], "onaylı değil (kaydetmek onaylı sayardı)"))
        else:
            body = {k: item.get(k) for k in ("kind", "reference", "date", "reviewNote", "version")}
            body.update(text=entry["newText"], source=source)
            try:
                api.call("PUT", f"/content-items/{entry['id']}", body)
            except urllib.error.HTTPError as error:
                sys.exit(f"{entry['reference']} güncellenemedi ({admin.problem(error)}). {updated} öğe güncellendi; "
                         "sorunu giderip yeniden çalıştırın.")
            updated += 1
            print(f"güncellendi: {entry['reference']}")
    print(f"güncellenen={updated} zaten güncel={done} atlanan={len(skipped)}")
    for reference, reason in skipped:
        print(f"  atlandı: {reference}: {reason}")


def main():
    ap = argparse.ArgumentParser(description="Uyarlanmış ayet metinlerini yayımlanmış mealle değiştirir.")
    mode = ap.add_mutually_exclusive_group()
    mode.add_argument("--dry-run", action="store_true", help="yazmadan plan üret (varsayılan)")
    mode.add_argument("--apply", action="store_true", help="plan dosyasını panele uygula (yayını tetikler)")
    ap.add_argument("--cache", type=Path, default=Path(tempfile.gettempdir()) / "huzur-ayet-cache")
    args = ap.parse_args()

    missing = [name for name in admin.ENV if not os.environ.get(name)]
    if args.apply:
        if missing:
            sys.exit("Eksik ortam değişkeni: " + ", ".join(missing))
        if not PLAN.exists():
            sys.exit("Plan dosyası yok; önce --dry-run çalıştırın.")
        plan = json.loads(PLAN.read_text(encoding="utf-8"))
        report(plan)

    api = None if missing else admin.Api(*(os.environ[name] for name in admin.ENV))
    try:
        if api:
            api.login()
        if args.apply:
            apply(api, plan)
        else:
            args.cache.mkdir(parents=True, exist_ok=True)
            if api:
                items, origin = api.items(), "yönetim API'si"
            else:
                with tempfile.TemporaryDirectory() as fresh:  # canlı paket önbellekten okunmaz
                    version, items, _ = fetch.live_verses(Path(fresh))
                origin = f"herkese açık content paketi v{version}"
            plan = build_plan(items, origin, args.cache)
            PLAN.write_text(json.dumps(plan, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
            report(plan)
            print("Deneme: panele hiçbir şey yazılmadı.")
        if api:
            api.logout()
    except urllib.error.HTTPError as error:
        sys.exit(f"API isteği başarısız ({admin.problem(error)}).")
    except urllib.error.URLError as error:
        sys.exit(f"API'ye ulaşılamadı: {error.reason}")


if __name__ == "__main__":
    main()
