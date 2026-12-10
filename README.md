# Vakit

Reklamsız, takipsiz, Diyanet uyumlu namaz vakti uygulaması. Ezanı kaçırmaz; kilit ekranında ve bildirim panelinde her gün bir ayet ve hadis gösterir.

## Spec-Driven Development akışı
1. **Anayasa** — [.specify/memory/constitution.md](.specify/memory/constitution.md): değişmez ilkeler
2. **Araştırma** — [docs/research/rakip-analizi.md](docs/research/rakip-analizi.md): rakipler, kullanıcı şikâyetleri, iOS kısıtları
3. **Spec (NE/NEDEN)** — [specs/001-mvp/spec.md](specs/001-mvp/spec.md): FR/NFR + kabul kriterleri
4. **Plan (NASIL)** — [specs/001-mvp/plan.md](specs/001-mvp/plan.md): mimari, algoritmalar
5. **Görevler** — [specs/001-mvp/tasks.md](specs/001-mvp/tasks.md): FR'ye bağlı, test-önce görevler

Yeni özellik: `specs/00N-<ad>/` altında spec → plan → tasks, sonra kod.

## Yapı
```
Packages/VakitKit   Saf Swift çekirdek: vakit hesabı, bildirim planlayıcı (64 sınırı), içerik seçimi, ayarlar
App/                SwiftUI uygulama
Widgets/            WidgetKit (kilit/ana ekran) + Live Activity
Shared/             App ve widget ortak tipler
project.yml         XcodeGen tanımı (Vakit.xcodeproj üretilir, repoya girmez)
```

## Çalıştırma
```bash
cd Packages/VakitKit && swift test          # çekirdek testler
xcodegen generate && open Vakit.xcodeproj   # uygulama
```

## Yayın öncesi uyarı
`content_tr.json` içindeki ayet/hadis örnekleri geliştirme amaçlıdır. Meal metni ve hadis künyeleri **yayından önce ehil bir kişi tarafından ilmen kontrol edilmeli** ve meal lisansı netleştirilmelidir (Anayasa III, T-041).
