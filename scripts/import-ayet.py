#!/usr/bin/env python3
"""docs/content/ayet-genisletme.json içindeki ayetleri yönetim API'sine aktarır (#20).

Kullanım: python3 scripts/import-ayet.py [--dry-run | --apply] [--file YOL]
Ortam   : HUZUR_ADMIN_API (kök adres, https), HUZUR_ADMIN_USER, HUZUR_ADMIN_PASSWORD

Varsayılan --dry-run hiçbir öğe yazmaz. Ortam değişkenleri tanımlıysa giriş yapıp paneldeki ayetlerle
karşılaştırır, tanımlı değilse yalnız dosyayı sayar. --apply öğeleri kaydeder: API kaydı doğrudan onaylı
sayar ve otomatik yayını sıraya alır, bu yüzden içerik kontrolü önceden bitmiş olmalı.
Panelde zaten bulunan ayet (sure:ayet) atlanır; betik yeniden çalıştırılabilir. Standart kütüphane.
"""
import argparse, json, os, re, sys, time, urllib.error, urllib.request
from http.cookiejar import CookieJar
from pathlib import Path

FILE = Path(__file__).resolve().parent.parent / "docs/content/ayet-genisletme.json"
ENV = ("HUZUR_ADMIN_API", "HUZUR_ADMIN_USER", "HUZUR_ADMIN_PASSWORD")


def keys(reference):
    """«Bakara 2:5-7» -> {(2,5),(2,6),(2,7)}; sure:ayet okunamazsa künyenin kendisi."""
    m = re.search(r"(\d+)\s*:\s*(\d+)(?:\s*-\s*(\d+))?\s*$", reference)
    if not m:
        return {reference.strip()}
    return {(int(m[1]), v) for v in range(int(m[2]), int(m[3] or m[2]) + 1)}


class Api:
    def __init__(self, base, user, password):
        if not base.startswith("https://"):
            sys.exit("HUZUR_ADMIN_API https:// ile başlamalı.")
        self.base = base.rstrip("/") + "/admin/v1"
        self.credentials = {"username": user, "password": password}
        self.opener = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(CookieJar()))

    def send(self, method, path, body=None, headers=None):
        data = None if body is None else json.dumps(body, ensure_ascii=False).encode("utf-8")
        headers = {"Accept": "application/json", "User-Agent": "huzur-content-script", **(headers or {})}
        if data is not None:
            headers["Content-Type"] = "application/json"
        request = urllib.request.Request(self.base + path, data=data, headers=headers, method=method)
        with self.opener.open(request, timeout=60) as response:
            raw = response.read()
        return json.loads(raw) if raw else None

    def csrf(self):
        """Panelin yaptığı gibi: token gövdeden alınır, headerName başlığıyla gönderilir."""
        token = self.send("GET", "/auth/csrf")
        return {token["headerName"]: token["token"]}

    def login(self):
        self.send("POST", "/auth/login", self.credentials, self.csrf())

    def logout(self):
        self.send("POST", "/auth/logout", headers=self.csrf())

    def call(self, method, path, body=None):
        """401'de bir kez yeniden giriş (erişim çerezi 15 dk), 429'da bekleyip yeniden dene."""
        relogged = False
        for attempt in range(6):
            try:
                return self.send(method, path, body, None if method == "GET" else self.csrf())
            except urllib.error.HTTPError as error:
                if error.code == 401 and not relogged:
                    relogged = True
                    self.login()
                elif error.code == 429 and attempt < 5:
                    wait = error.headers.get("Retry-After", "")
                    time.sleep(int(wait) if wait.isdigit() else 30)
                else:
                    raise
        raise RuntimeError("İstek yinelenen denemelere rağmen tamamlanamadı.")

    def items(self):
        page, found = 0, []
        while True:
            result = self.call("GET", f"/content-items?page={page}&size=100")
            found += result["content"]
            page += 1
            if not result["content"] or len(found) >= result["totalElements"]:
                return found


def problem(error):
    try:
        body = json.loads(error.read())
        return f"HTTP {error.code}: {body.get('detail') or body.get('title')}"
    except Exception:
        return f"HTTP {error.code}"


def main():
    ap = argparse.ArgumentParser(description="Ayetleri yönetim API'sine aktarır.")
    mode = ap.add_mutually_exclusive_group()
    mode.add_argument("--dry-run", action="store_true", help="yazmadan raporla (varsayılan)")
    mode.add_argument("--apply", action="store_true", help="öğeleri kaydet (yayını tetikler)")
    ap.add_argument("--file", type=Path, default=FILE)
    args = ap.parse_args()

    items = json.loads(args.file.read_text(encoding="utf-8"))["items"]
    missing = [name for name in ENV if not os.environ.get(name)]
    if missing:
        if args.apply:
            sys.exit("Eksik ortam değişkeni: " + ", ".join(missing))
        print(f"Deneme: dosyada {len(items)} öğe. Eksik ortam değişkeni ({', '.join(missing)}), "
              "panelle karşılaştırılmadı.")
        return

    api = Api(*(os.environ[name] for name in ENV))
    try:
        api.login()
        used = set()
        for item in api.items():
            if item["kind"] == "ayet":
                used |= keys(item["reference"])
        new = []
        for item in items:
            if not keys(item["reference"]) & used:
                new.append(item)
                used |= keys(item["reference"])
        print(f"Dosyada {len(items)}, panelde zaten olan {len(items) - len(new)}, eklenecek {len(new)}.")
        if not args.apply:
            print("Deneme: hiçbir şey yazılmadı. Kaydetmek için --apply.")
        else:
            for number, item in enumerate(new, 1):
                try:
                    api.call("POST", "/content-items", {k: item[k] for k in ("kind", "text", "reference", "source")})
                except urllib.error.HTTPError as error:
                    sys.exit(f"{item['reference']} kaydedilemedi ({problem(error)}). {number - 1} öğe kaydedildi; "
                             "sorunu giderip yeniden çalıştırın.")
                print(f"{number}/{len(new)} {item['reference']}")
        api.logout()
    except urllib.error.HTTPError as error:
        sys.exit(f"API isteği başarısız ({problem(error)}).")
    except urllib.error.URLError as error:
        sys.exit(f"API'ye ulaşılamadı: {error.reason}")


if __name__ == "__main__":
    main()
