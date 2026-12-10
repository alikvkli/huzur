# Huzur — Ajan Çalışma Kuralları

## İş akışı (issue-driven + spec-driven)
- Roadmap: GitHub Project "Huzur Roadmap 3" → https://github.com/users/alikvkli/projects/4 (eski panolar: projects/3, projects/2) (Todo → In Progress → Done)
- Repo: https://github.com/alikvkli/huzur (private)
- Her iş bir issue'dan başlar. Başlarken kartı **In Progress**'e çek, `issue/<no>-<kısa-ad>` dalı aç.
- Yeni özellik ise önce `specs/00N-<ad>/` altında spec → plan → tasks yaz (bkz. `.specify/memory/constitution.md`).
- Commit/PR mesajına `Closes #<no>` ekle; issue kapanınca kart otomatik **Done** olur. Kapanmazsa `gh project item-edit` ile Done'a çek.
- `specs/001-mvp/tasks.md` ve issue durumu senkron tutulur.

## Orkestrasyon
- Orkestratör: Claude Opus 5.5. Uygulama işleri Antigravity `gemini-4-carbon` (thought_level high) alt görevlerine devredilir; paralel görevler ayrık dosya kümelerinde çalışır.
- Devredilen iş, orkestratör tarafından `swift test` + `xcodebuild` ile doğrulanmadan Done'a çekilmez.

## Doğrulama komutları
```bash
cd Packages/HuzurKit && swift test
xcodegen generate && xcodebuild -project Huzur.xcodeproj -scheme Huzur -destination 'generic/platform=iOS Simulator' build CODE_SIGNING_ALLOWED=NO
```

## Kurallar
- Reklam/analitik SDK yok, konum cihazdan çıkmaz (Anayasa I). Ağ yalnızca docs/platform/contract.md kapsamında (imzalı paket + anonim metrik).
- `HuzurKit` public API'si değişirse App ve Widgets derlemesi de doğrulanır.
- Dini içerik `reviewed: true` olmadan yayına girmez.

## Platform (admin)
- Repolar: `alikvkli/huzur-admin-api` (Spring Boot), `alikvkli/huzur-admin-web` (React + Ant Design). İşler aynı "Huzur Roadmap 3" panosunda.
- Ortak sözleşme: `docs/platform/contract.md`. Değişiklik önce burada yapılır.
- Gizli bilgiler yalnızca Dokploy ortam değişkenlerinde; repoya, spec'e, alt ajan talimatına yazılmaz.

## Token tasarrufu (her ajan için)
- Dosyayı bütün olarak `cat` etme. Önce `grep -n` ile yerini bul, sonra `sed -n 'a,bp'` / `Read offset+limit` ile yalnızca o aralığı oku. Spec'lerde yalnızca ilgili görev bölümünü oku.
- Ekran görüntüsü, PNG ve HTML önizleme yalnızca görsel doğrulama istenmişse okunur, işte bir kez.
- Uzun çıktıyı kırp: `swift test 2>&1 | tail -40`, `xcodebuild ... -quiet 2>&1 | tail -40`, CI'da `gh run view --log-failed | tail -120`. `git log` için `--oneline -15`.
- Aynı dosyayı tekrar okuma; değiştirdiğini doğrulamak için yeniden okumaya gerek yok.
- Talimatta yazan bağlamı yeniden keşfetme; görev dışına çıkma.
