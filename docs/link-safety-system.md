# Link Güvenlik Sistemi

> Domain kara liste, sağlık kontrolü, otomatik moderasyon, kullanıcı raporlama ve pasif tespit

---

## Genel Bakış

Platform, paylaşılan linkleri 4 katmanlı bir güvenlik sistemiyle korur. Her katman bağımsız çalışır ve birbirini tamamlar.

```
Kullanıcı link paylaştı
    │
    ▼
[Katman 1] Yerel Pattern Analizi ─── post oluşturma anında
    │
    ▼
[Katman 2] Kara Liste Kontrolü ──── post oluşturma anında
    │
    ▼
[Katman 3] Kullanıcı Raporlama ──── kullanıcı etkileşimi sonrası
    │
    ▼
[Katman 4] Sağlık Bazlı Tespit ──── link tıklanması sonrası (pasif)
```

---

## Katman 1: Yerel Pattern Analizi (Heuristik)

**Servis:** `SuspiciousDomainDetector`
**Tetiklenme:** Post oluşturulduğunda, link PostMedium olarak kaydedilirken
**Sonuç:** `PostMedium.flagged_suspicious = true` + reason

### 5 Kontrol

| # | Kontrol | Koşul | Reason |
|---|---------|-------|--------|
| 1 | Şüpheli TLD | `.tk .ml .ga .cf .gq .xyz .top .buzz .club .icu .cam .monster .rest` | `suspicious_tld` |
| 2 | URL Kısaltıcı | `bit.ly tinyurl.com t.co goo.gl ow.ly is.gd buff.ly cutt.ly rebrand.ly short.io v.gd tiny.cc clck.ru` | `url_shortener` |
| 3 | Homograph Saldırısı | Domain'de non-ASCII karakter veya `xn--` (punycode) | `homograph_attack` |
| 4 | IP Adresi Domain | IPv4 (`192.168.1.1`) veya IPv6 domain | `ip_address_domain` |
| 5 | Aşırı Subdomain | Domain 4'ten fazla parçadan oluşuyor (`a.b.c.d.e.com`) | `excessive_subdomains` |

**Örnek:** `https://login-facebook.tk/verify` → `suspicious_tld` ile flag'lenir.

---

## Katman 2: Domain Kara Listesi

**Model:** `BlacklistedDomain`
**Tablo:** `blacklisted_domains` (domain, reason, admin_user_id)
**Etki:** Kara listedeki domainlerden link paylaşımı tamamen engellenir

### Nasıl Çalışır

```
Kullanıcı post oluşturdu (link içeren)
    │
    ▼
PostSerializer → link preview oluştur
    │
    ▼
BlacklistedDomain.exists?(domain) → true?
    │                                  │
    │ hayır                            │ evet
    ▼                                  ▼
Link preview göster            Link preview engellenir
                               "Removed link" uyarısı gösterilir
```

### Admin İşlemleri

| Endpoint | İşlev |
|----------|-------|
| `POST /admin/link_previews/add_blacklist` | Domain'i kara listeye ekle (reason opsiyonel) |
| `DELETE /admin/link_previews/remove_blacklist` | Domain'i kara listeden çıkar |
| `GET /admin/link_previews/blacklisted_domains` | Kara liste listesi (paginated) |

**Ek etki:** Kara listeye eklenen domain'in tüm mevcut linkleri `removed_at = Time.current` olarak işaretlenir.

### Toplu Kaldırma

`POST /admin/link_previews/bulk_remove` — Bir domain'e ait tüm linkleri tek seferde kaldırır (`removed_at` set edilir). Kara listeye eklemeden sadece kaldırma yapmak için kullanılır.

---

## Katman 3: Kullanıcı Link Raporlama

**Model:** `LinkReport`
**Tablo:** `link_reports` (reporter_id, url, domain, reason, status)
**Servis:** `LinkReportThresholdChecker`

### Rapor Akışı

```
Kullanıcı → link preview üzerinde hover → bayrak ikonu tıkla
    │
    ▼
LinkReportModal açılır → sebep seç → gönder
    │
    ▼
POST /api/v1/link_reports
    │
    ▼
LinkReportThresholdChecker.check!(report)
    │
    ├─ Domain eşiği kontrolü (3 benzersiz raporlayan)
    │   └─ Eşik aşıldı → domain'deki tüm linkler suspicious + admin bildirim
    │
    └─ URL eşiği kontrolü (10 benzersiz raporlayan)
        └─ Eşik aşıldı → URL otomatik kaldırılır (removed_at) + admin bildirim
```

### Eşik Değerleri

| Eşik | Seviye | Koşul | Otomatik Aksiyon |
|------|--------|-------|------------------|
| **3** benzersiz raporlayan | Domain | Farklı kullanıcılar aynı domain'den link raporladı | Domain'deki tüm linkler `flagged_suspicious: true`, reason: `user_reported` + admin'lere `domain_report_threshold` bildirimi |
| **10** benzersiz raporlayan | URL | Farklı kullanıcılar aynı URL'yi raporladı | URL otomatik kaldırılır (`removed_at`), reason: `auto_removed_by_reports` + admin'lere `link_auto_removed` bildirimi |

### Güvenlik Önlemleri

- **Hesap yaşı filtresi:** Sadece **30 günden eski** hesaplar eşik hesaplamasında sayılır. Yeni açılan bot hesapları elenmiş olur.
- **Uniqueness:** Aynı kullanıcı aynı URL'yi sadece 1 kez raporlayabilir (`[reporter_id, url]` unique index).
- **Geri alınabilirlik:** Otomatik kaldırma geri alınabilir — admin restore edebilir.

### Rapor Sebepleri

| Sebep | Açıklama |
|-------|----------|
| `phishing` | Oltalama |
| `malware` | Zararlı yazılım |
| `scam` | Dolandırıcılık |
| `spam` | Spam |
| `inappropriate` | Uygunsuz içerik |
| `other` | Diğer (açıklama zorunlu, max 500 karakter) |

### Rapor Durumları

| Durum | Açıklama |
|-------|----------|
| `pending` | Beklemede — henüz işlem yapılmadı |
| `resolved` | Çözüldü — admin onayladı (genellikle kara listeye ekleme ile birlikte) |
| `dismissed` | Reddedildi — admin gereksiz buldu |

### Admin İşlemleri

| Endpoint | İşlev |
|----------|-------|
| `GET /admin/link_previews/link_reports` | Domain bazlı gruplu rapor listesi |
| `POST /admin/link_previews/resolve_link_reports` | Domain'in tüm pending raporlarını "resolved" yap |
| `POST /admin/link_previews/dismiss_link_reports` | Domain'in tüm pending raporlarını "dismissed" yap |

**Admin "Onayla" akışı:** Admin → "Kara Listeye Ekle" butonu → `add_blacklist` + `resolve_link_reports` (iki adım, client-side).

---

## Katman 4: Sağlık Bazlı Pasif Tespit

**Model:** `LinkHealthCheck`
**Tablo:** `link_health_checks` (url, status_code, healthy, error_message, redirect_count, check_count)
**Job:** `LinkHealthCheckJob`
**Servis:** `HealthBasedFlagService`

### Link Sağlık Kontrolü Nasıl Çalışır

```
Kullanıcı bir linke tıkladı
    │
    ▼
POST /api/v1/link_clicks
    │
    ▼
LinkHealthCheck.needs_check?(url) → 24 saatten eski veya hiç kontrol edilmemiş?
    │                                     │
    │ hayır (güncel)                       │ evet
    ▼                                     ▼
Tıklama kaydedilir                LinkHealthCheckJob.perform_later(url)
                                      │
                                      ▼
                                  HTTP HEAD isteği (fallback: GET)
                                      │
                                      ├─ 2xx/3xx → healthy: true
                                      ├─ 4xx/5xx → healthy: false
                                      ├─ Timeout → healthy: false, error: "Connection timeout"
                                      ├─ SSL hata → healthy: false, error: "SSL error: ..."
                                      └─ >3 redirect → healthy: false, error: "Too many redirects"
                                      │
                                      ▼
                                  HealthBasedFlagService.check!(record)
```

### Timeout Değerleri

| Parametre | Değer |
|-----------|-------|
| `OPEN_TIMEOUT` | 3 saniye |
| `READ_TIMEOUT` | 5 saniye |
| `MAX_REDIRECTS` | 3 |

### Pasif Tespit Eşikleri

| # | Kontrol | Seviye | Koşul | Reason |
|---|---------|--------|-------|--------|
| 1 | Aşırı Redirect | URL | `redirect_count > 3` (4+ redirect zinciri) | `excessive_redirects` |
| 2 | Sağlıksız Domain | Domain | Aynı domain'den **3+ farklı broken URL** | `unhealthy_domain` |

**Kontrol 1 — Aşırı Redirect:** Bir URL 3'ten fazla redirect zinciri gerektiriyorsa (4+), o URL'ye ait tüm PostMedium kayıtları `flagged_suspicious: true` olarak işaretlenir. Bu genellikle tracking zincirlerini veya şüpheli yönlendirmeleri yakalar.

**Kontrol 2 — Sağlıksız Domain:** Bir domain'e ait 3 veya daha fazla farklı URL broken (4xx/5xx, timeout, DNS hatası vb.) olarak tespit edilmişse, o domain'deki tüm linkler `flagged_suspicious: true` olarak işaretlenir. Bu, tamamen çökmüş veya güvenilmez siteleri yakalar.

### Kontrol Sıklığı

Her URL en fazla **24 saatte 1 kez** kontrol edilir (`LinkHealthCheck.needs_check?`). Kontrol, kullanıcı linke tıkladığında tetiklenir — aktif tarama yapılmaz.

---

## Suspicious Reasons Özeti

Tüm katmanlardan gelen reason'lar `PostMedium.suspicious_reasons` (JSONB array) içinde birikir:

| Reason | Kaynak | Açıklama |
|--------|--------|----------|
| `suspicious_tld` | Katman 1 | Şüpheli TLD (.tk, .xyz vb.) |
| `url_shortener` | Katman 1 | Bilinen URL kısaltıcı |
| `homograph_attack` | Katman 1 | Non-ASCII/punycode domain |
| `ip_address_domain` | Katman 1 | IP adresi domain |
| `excessive_subdomains` | Katman 1 | 4+ alt domain |
| `user_reported` | Katman 3 | 3+ benzersiz kullanıcı raporu (domain) |
| `auto_removed_by_reports` | Katman 3 | 10+ benzersiz kullanıcı raporu (URL) — otomatik kaldırıldı |
| `excessive_redirects` | Katman 4 | 3+ redirect zinciri |
| `unhealthy_domain` | Katman 4 | Domain'de 3+ broken URL |

---

## Bildirim Tipleri

| Tip | Alıcı | Tetiklenme |
|-----|--------|------------|
| `domain_report_threshold` | Tüm admin'ler | Bir domain 3+ benzersiz kullanıcı tarafından raporlandığında |
| `link_auto_removed` | Tüm admin'ler | Bir URL 10+ benzersiz rapor ile otomatik kaldırıldığında |

Her iki bildirim tipi de `ADMIN_TYPES` listesinde — kullanıcı tercih kontrolünü bypass eder, her zaman gönderilir.

---

## Admin Paneli Entegrasyonu

### İstatistik Kartları (`/admin/link-previews`)

| İstatistik | Açıklama |
|------------|----------|
| Toplam Link | Tüm link preview sayısı |
| Benzersiz Domain | Farklı domain sayısı |
| Kaldırılmış | `removed_at` set edilmiş linkler |
| Kara Listeli | `BlacklistedDomain` sayısı |
| Kırık Link | `LinkHealthCheck` healthy: false sayısı |
| Şüpheli | `PostMedium` flagged_suspicious: true sayısı |
| Raporlanan Domain | Pending link raporu olan benzersiz domain sayısı |

### Alt Sayfalar

| Sayfa | Route | İçerik |
|-------|-------|--------|
| Tüm Linkler | `/admin/link-previews/links` | Domain bazlı tüm linkler, filtreleme, kaldırma |
| Domain Detay | `/admin/link-previews/domain/:domain` | Tek domain'in linkleri, istatistikleri |
| Kırık Linkler | `/admin/link-previews/broken` | Sağlık kontrolü başarısız linkler |
| Şüpheli Linkler | `/admin/link-previews/suspicious` | flagged_suspicious linkler, reason badge'leri |
| Kara Liste | `/admin/link-previews/blacklist` | Engellenen domainler, ekleme/çıkarma |
| Link Raporları | `/admin/link-previews/reports` | Kullanıcı raporları, domain bazlı, onay/red |

---

## Veritabanı Tabloları

### `link_health_checks`
| Kolon | Tip | Açıklama |
|-------|-----|----------|
| `url` | string (unique) | Kontrol edilen URL |
| `status_code` | integer | HTTP durum kodu (200, 404, 500...) |
| `healthy` | boolean | 2xx/3xx = true, diğer = false |
| `error_message` | string | Hata mesajı (timeout, SSL, DNS...) |
| `redirect_count` | integer | Redirect zinciri sayısı |
| `check_count` | integer | Toplam kontrol sayısı |
| `last_checked_at` | datetime | Son kontrol zamanı |

### `link_reports`
| Kolon | Tip | Açıklama |
|-------|-----|----------|
| `reporter_id` | FK (users) | Raporlayan kullanıcı |
| `url` | string | Raporlanan URL |
| `domain` | string | URL'den çıkarılan domain (denormalize) |
| `reason` | string | phishing/malware/scam/spam/inappropriate/other |
| `description` | text | Opsiyonel açıklama (other için zorunlu, max 500) |
| `status` | string | pending/resolved/dismissed |
| `resolved_by_id` | FK (users) | Çözen admin |
| `resolved_at` | datetime | Çözüm zamanı |

**Index'ler:** `[reporter_id, url]` unique, `domain`, `status`

### `blacklisted_domains`
| Kolon | Tip | Açıklama |
|-------|-----|----------|
| `domain` | string (unique) | Engellenen domain |
| `reason` | string | Engelleme sebebi (opsiyonel) |
| `admin_user_id` | FK (users) | Ekleyen admin |

### `post_media` (link ile ilgili kolonlar)
| Kolon | Tip | Açıklama |
|-------|-----|----------|
| `media_type` | string | `link` (video, poll, document da olabilir) |
| `media_url` | string | Link URL'si |
| `removed_at` | datetime | Kaldırılma zamanı (NULL = aktif) |
| `flagged_suspicious` | boolean | Şüpheli flag'i |
| `suspicious_reasons` | jsonb | Sebep array'i (birden fazla sebep birikebilir) |

---

## Dosya Haritası

```
app/
├── models/
│   ├── link_health_check.rb      # Sağlık kontrolü modeli
│   ├── link_report.rb            # Kullanıcı link raporu modeli
│   ├── blacklisted_domain.rb     # Kara liste modeli
│   └── post_medium.rb            # Link medya kaydı (suspicious fields)
├── services/
│   ├── suspicious_domain_detector.rb      # Katman 1: Heuristik analiz
│   ├── link_report_threshold_checker.rb   # Katman 3: Rapor eşik sistemi
│   └── health_based_flag_service.rb       # Katman 4: Sağlık bazlı tespit
├── jobs/
│   └── link_health_check_job.rb           # HTTP sağlık kontrolü
└── controllers/api/v1/
    ├── link_reports_controller.rb         # Kullanıcı rapor endpoint'leri
    └── admin/
        └── link_previews_controller.rb    # Admin yönetim endpoint'leri
```

---

*Son güncelleme: 3 Mart 2026*
