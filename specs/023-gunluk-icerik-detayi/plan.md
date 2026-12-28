# Plan 023

- **API**: `content_items.detail jsonb`; `ContentDetail` kaydı doğrulanır ve pakete aynı biçimde yazılır. `ContentDrafts` iki kaynağı okur; adresler sabittir, yönlendirme izlenmez, süre sınırı 10 sn.
- **Panel**: İçerik formunda "Kaynaktan getir" ve katlanır "Detay" bölümü.
- **VakitKit / :core**: `DailyItem.detail` isteğe bağlıdır; geçersiz detay düşer, öğe kalır. Eski favori kayıtları açılmaya devam eder.
- **App**: `DailyDetailView` ve `DailyDetailSheet`; kartın kendi atmosfer renkleri.
- **Metinler**: "Ayeti oku", "Açıklamayı oku", "Açıklama", "Öğrettikleri", "Kaynak: %@" String Catalog, iki `copy.json` tohumu ve test fikstürüne eklenir.
- **Yayın sırası**: API, panel, uygulamalar. Eski uygulama `detail` alanını yok sayar.
