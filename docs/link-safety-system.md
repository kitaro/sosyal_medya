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
**Sonuç:** `PostMedium.flagged_suspicious = true` + reason eklenir (`suspicious_reasons` JSONB array)

### 5 Kontrol

| # | Kontrol | Metod | Koşul | Reason |
|---|---------|-------|-------|--------|
| 1 | Şüpheli TLD | `suspicious_tld?` | `.tk .ml .ga .cf .gq .xyz .top .buzz .club .icu .cam .monster .rest` | `suspicious_tld` |
| 2 | URL Kısaltıcı | `url_shortener?` | `bit.ly tinyurl.com t.co goo.gl ow.ly is.gd buff.ly cutt.ly rebrand.ly short.io v.gd tiny.cc clck.ru` | `url_shortener` |
| 3 | Homograph Saldırısı | `homograph_attack?` | Domain'de non-ASCII karakter veya `xn--` (punycode) | `homograph_attack` |
| 4 | IP Adresi Domain | `ip_address_domain?` | IPv4 (`192.168.1.1`) veya IPv6 domain | `ip_address_domain` |
| 5 | Aşırı Subdomain | `excessive_subdomains?` | Domain 4'ten fazla parçadan oluşuyor (`a.b.c.d.e.com`) | `excessive_subdomains` |

**Yeni TLD eklemek:** `SuspiciousDomainDetector::SUSPICIOUS_TLDS` array'ine ekle.
**Yeni URL kısaltıcı eklemek:** `SuspiciousDomainDetector::URL_SHORTENERS` array'ine ekle.
**Yeni kontrol eklemek:** `SuspiciousDomainDetector`'a yeni bir `kontrol_adi?` metodu ekle, `detect` metodunda çağır, reason string'ini döndür.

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
BlacklistedDomain.blocked?(url)
    │
    ├─ Domain çıkar: URI.parse(url).host.sub(/www\./, '')
    │
    ├─ BlacklistedDomain.exists?(domain) → false?
    │   └─ Link preview normal gösterilir
    │
    └─ exists? → true?
        └─ Link preview engellenir, "Removed link" uyarısı gösterilir
```

### Admin İşlemleri

| Endpoint | İşlev | Yan Etki |
|----------|-------|----------|
| `POST blacklist` | Domain'i kara listeye ekle | Domain'deki **tüm aktif linkler** `removed_at = now` olarak işaretlenir |
| `DELETE remove_blacklist` | Domain'i kara listeden çıkar | Mevcut removed linkler geri gelmez (ayrıca restore gerekir) |
| `GET blacklist` | Kara liste listesi (paginated, search) | — |

### Model Detayları

```ruby
BlacklistedDomain
  belongs_to :admin_user, class_name: 'User'
  validates :domain, presence: true, uniqueness: true

  # Class method'lar:
  .blocked?(url)         # URL'nin domain'i kara listede mi? → boolean
  .extract_domain(url)   # URL → domain string (www. kaldırır, hata → nil)
```

`extract_domain` metodu `LinkReport` model'inde de kullanılır — rapor oluşturulurken domain otomatik çıkarılır.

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
LinkReportModal açılır → sebep seç (+ opsiyonel açıklama) → gönder
    │
    ▼
POST /api/v1/link_reports { url, reason, description? }
    │
    ├─ LinkReport kaydı oluştur (domain otomatik çıkarılır: before_validation)
    │
    ▼
LinkReportThresholdChecker.check!(report)
    │
    ├─ Domain kara listede mi? → Evet: kontrol atla (zaten engellenmiş)
    │
    ├─ Domain eşiği kontrolü
    │   └─ 3+ benzersiz olgun raporlayan → domain linklerini suspicious yap + admin bildirim
    │
    └─ URL eşiği kontrolü
        └─ 10+ benzersiz olgun raporlayan → URL otomatik kaldır + admin bildirim
```

### Eşik Değerleri

| Sabit | Değer | Konum | Açıklama |
|-------|-------|-------|----------|
| `DOMAIN_THRESHOLD` | **3** | `LinkReportThresholdChecker` | Benzersiz olgun raporlayan → domain suspicious |
| `URL_AUTO_REMOVE_THRESHOLD` | **10** | `LinkReportThresholdChecker` | Benzersiz olgun raporlayan → URL otomatik kaldır |
| `MIN_ACCOUNT_AGE` | **30 gün** | `LinkReportThresholdChecker` | Sadece 30+ günlük hesaplar eşik hesabında sayılır |

**Eşik değerlerini değiştirmek:** `LinkReportThresholdChecker` sabitlerini güncelle.

### Güvenlik Önlemleri

- **Hesap yaşı filtresi:** Sadece **30 günden eski** hesaplar eşik hesaplamasında sayılır. Bot hesapları elenir.
- **Uniqueness:** Aynı kullanıcı aynı URL'yi sadece 1 kez raporlayabilir (`[reporter_id, url]` unique index).
- **Kara liste bypass:** Domain zaten kara listedeyse eşik kontrolü çalışmaz.
- **Geri alınabilirlik:** Otomatik kaldırma geri alınabilir — admin `restore_link` ile geri yükleyebilir.

### Rapor Sebepleri

| Sabit | Reason | Açıklama | Açıklama Alanı |
|-------|--------|----------|----------------|
| `REASONS` | `phishing` | Oltalama | Opsiyonel |
| | `malware` | Zararlı yazılım | Opsiyonel |
| | `scam` | Dolandırıcılık | Opsiyonel |
| | `spam` | Spam | Opsiyonel |
| | `inappropriate` | Uygunsuz içerik | Opsiyonel |
| | `other` | Diğer | Zorunlu (max 500 karakter) |

**Yeni rapor sebebi eklemek:**
1. `LinkReport::REASONS` array'ine ekle
2. Frontend: `LinkReportModal.tsx` → reason listesine ekle
3. i18n: `linkReport.yeni_sebep` anahtarını TR/EN json'lara ekle

### Rapor Durumları

| Durum | Açıklama | Kim Değiştirir |
|-------|----------|----------------|
| `pending` | Beklemede — henüz işlem yapılmadı | Otomatik (oluşturulunca) |
| `resolved` | Çözüldü — admin onayladı | Admin (resolve_link_reports) |
| `dismissed` | Reddedildi — admin gereksiz buldu | Admin (dismiss_link_reports) |

**Admin "Onayla" akışı (frontend):** Admin → "Kara Listeye Ekle" butonu → client-side iki API çağrısı: `addToBlacklist(domain)` + `resolveLinkReports(domain)`.

### Model Detayları

```ruby
LinkReport
  belongs_to :reporter, class_name: 'User'
  belongs_to :resolved_by, class_name: 'User', optional: true

  REASONS  = %w[phishing malware scam spam inappropriate other]
  STATUSES = %w[pending resolved dismissed]

  validates :reporter_id, uniqueness: { scope: :url }  # Aynı user aynı URL'yi 1 kez

  before_validation :extract_domain, on: :create  # domain alanını URL'den otomatik doldurur
  # BlacklistedDomain.extract_domain(url) kullanır

  scope :pending   → status='pending'
  scope :resolved  → status='resolved'
  scope :dismissed → status='dismissed'
```

### Kullanıcı Endpoint'leri

| Method | Endpoint | İşlev | Body |
|--------|----------|-------|------|
| `POST` | `/api/v1/link_reports` | Rapor oluştur | `{ url, reason, description? }` |
| `GET` | `/api/v1/link_reports/check?url=` | Kullanıcı bu URL'yi daha önce raporlamış mı? | — |

---

## Katman 4: Sağlık Bazlı Pasif Tespit

**Model:** `LinkHealthCheck`
**Tablo:** `link_health_checks` (url, status_code, healthy, error_message, redirect_count, check_count)
**Job:** `LinkHealthCheckJob`
**Servis:** `HealthBasedFlagService`

### Tetiklenme: Link Tıklama

```
Kullanıcı link preview'a tıkladı (PostCard veya LinkPreviewCard)
    │
    ▼
Frontend: postsAPI.trackLinkClick(postId, url)
    │
    ▼
POST /api/v1/link_clicks { post_id, url }
    │
    ├─ 24 saat dedup kontrolü (aynı user + post + url)
    │   └─ Tekrar → 200 OK (kayıt oluşturulmaz)
    │
    ├─ LinkClick kaydı oluştur
    │
    └─ LinkHealthCheck.needs_check?(url) → true? (24 saatten eski veya hiç kontrol edilmemiş)
        └─ LinkHealthCheckJob.perform_later(url)
```

### HTTP Sağlık Kontrolü (LinkHealthCheckJob)

```
LinkHealthCheckJob.perform(url)
    │
    ▼
HTTP HEAD isteği gönder
    │
    ├─ 405 Method Not Allowed → HTTP GET ile tekrar dene
    │
    ├─ 301/302/303/307/308 → Redirect takip et (max 3)
    │   └─ Göreceli redirect'ler orijinal URI ile birleştirilir
    │
    ├─ 200-399 → healthy: true
    ├─ 400-599 → healthy: false, status_code kaydedilir
    ├─ Timeout → healthy: false, error: "Connection timeout"
    ├─ SSL hata → healthy: false, error: "SSL error: ..."
    ├─ DNS/Socket hata → healthy: false, error: "Connection failed: ..."
    └─ >3 redirect → healthy: false, error: "Too many redirects", redirect_count: 4
    │
    ▼
LinkHealthCheck kaydı güncellenir (find_or_initialize_by url)
    │
    ▼
HealthBasedFlagService.check!(record)
```

### Sabit Değerler (LinkHealthCheckJob)

| Sabit | Değer | Açıklama |
|-------|-------|----------|
| `OPEN_TIMEOUT` | 3 saniye | TCP bağlantı timeout'u |
| `READ_TIMEOUT` | 5 saniye | HTTP okuma timeout'u |
| `MAX_REDIRECTS` | 3 | Maksimum redirect zinciri (4. redirect'te durur) |

### Pasif Tespit (HealthBasedFlagService)

| # | Kontrol | Seviye | Koşul | Reason | Sabit |
|---|---------|--------|-------|--------|-------|
| 1 | Aşırı Redirect | URL | `redirect_count > MAX_REDIRECTS` (4+) | `excessive_redirects` | `LinkHealthCheckJob::MAX_REDIRECTS` |
| 2 | Sağlıksız Domain | Domain | Aynı domain'den **3+ farklı broken URL** | `unhealthy_domain` | `UNHEALTHY_DOMAIN_THRESHOLD = 3` |

**Kontrol 1 — Aşırı Redirect:** URL'ye ait tüm PostMedium kayıtları `flagged_suspicious: true` olarak işaretlenir.
**Kontrol 2 — Sağlıksız Domain:** Domain'deki tüm linkler `flagged_suspicious: true` olarak işaretlenir.

### Kontrol Sıklığı

Her URL en fazla **24 saatte 1 kez** kontrol edilir (`LinkHealthCheck.needs_check?`). Kontrol, kullanıcı linke tıkladığında tetiklenir — aktif tarama yapılmaz.

### Model Detayları

```ruby
LinkHealthCheck
  validates :url, presence: true, uniqueness: true

  scope :broken       → healthy: false
  scope :healthy_links → healthy: true
  scope :stale        → last_checked_at < 24.hours.ago

  .needs_check?(url)  # Kontrol gerekiyor mu? (kayıt yok veya 24 saatten eski)
```

---

## Link Tıklama Takibi

**Model:** `LinkClick`
**Tablo:** `link_clicks` (user_id, post_id, url, created_at)
**Endpoint:** `POST /api/v1/link_clicks`

### Frontend Tetikleme Noktaları

| Component | Dosya | Nasıl |
|-----------|-------|-------|
| `PostCard` | `src/components/Post/PostCard.tsx` | Link preview'a tıklandığında |
| `LinkPreviewCard` | `src/components/Post/LinkPreviewCard.tsx` | Kart tıklandığında (postId varsa) |

Her iki component de `postsAPI.trackLinkClick(postId, url)` çağırır. Hata sessizce yutulur (`.catch(() => {})`).

### Dedup Mekanizması

24 saat penceresi: Aynı kullanıcının aynı post'taki aynı linke 24 saat içinde tekrar tıklaması sayılmaz.
Backend kontrolü: `LinkClick.where(user_id:, post_id:, url:).where('created_at > ?', 24.hours.ago).exists?`
DB Index: `[user_id, post_id, url, created_at]` (index_link_clicks_dedup)

### Model Detayları

```ruby
LinkClick
  belongs_to :user
  belongs_to :post
  validates :url, presence: true
```

---

## Suspicious Reasons Özeti

Tüm katmanlardan gelen reason'lar `PostMedium.suspicious_reasons` (JSONB array) içinde birikir. Bir link birden fazla reason'a sahip olabilir.

| Reason | Kaynak | Açıklama |
|--------|--------|----------|
| `suspicious_tld` | Katman 1 | Şüpheli TLD (.tk, .xyz vb.) |
| `url_shortener` | Katman 1 | Bilinen URL kısaltıcı |
| `homograph_attack` | Katman 1 | Non-ASCII/punycode domain |
| `ip_address_domain` | Katman 1 | IP adresi domain |
| `excessive_subdomains` | Katman 1 | 4+ alt domain |
| `user_reported` | Katman 3 | 3+ benzersiz kullanıcı raporu (domain seviyesi) |
| `auto_removed_by_reports` | Katman 3 | 10+ benzersiz kullanıcı raporu (URL seviyesi) — otomatik kaldırılır |
| `excessive_redirects` | Katman 4 | 4+ redirect zinciri |
| `unhealthy_domain` | Katman 4 | Domain'de 3+ broken URL |

**Yeni reason eklemek:**
1. İlgili servis'te reason string'ini döndür
2. Frontend: `src/admin/i18n/tr.json` ve `en.json` → `linkPreviews.reason_yeni_reason` anahtarı ekle
3. Frontend zaten `t(`admin.linkPreviews.reason_${reason}`)` ile dinamik render ediyor — component değişikliği gerekmez

---

## Bildirim Tipleri

| Tip | Alıcı | Tetiklenme | Servis |
|-----|--------|------------|--------|
| `domain_report_threshold` | Tüm admin'ler | Bir domain 3+ benzersiz kullanıcı tarafından raporlandığında | `LinkReportThresholdChecker` |
| `link_auto_removed` | Tüm admin'ler | Bir URL 10+ benzersiz rapor ile otomatik kaldırıldığında | `LinkReportThresholdChecker` |

Her iki bildirim tipi `Notification` model'indeki `notification_type` validasyonunda tanımlıdır. Tüm admin'lere gönderilir.

**Yeni bildirim tipi eklemek:**
1. `Notification` model'indeki `notification_type` inclusion listesine ekle
2. İlgili servis'te bildirim oluşturma kodunu ekle
3. Frontend: bildirim component'ında yeni tipi handle et

---

## CSV Dışa Aktarma

**Endpoint:** `GET /admin/link_previews/export_csv?type=<tip>`

6 farklı export tipi desteklenir. Tüm CSV'ler UTF-8 BOM (`\xEF\xBB\xBF`) ile başlar (Excel uyumluluğu). Her export `AdminActionLog`'a kaydedilir.

| Tip | Dosya Adı | Kolonlar | Limit |
|-----|-----------|----------|-------|
| `domains` (varsayılan) | `link_domains_YYYY-MM-DD.csv` | Domain, Posts, Clicks, Blacklisted, First Seen, Last Seen | Limitsiz |
| `links` | `link_previews_YYYY-MM-DD.csv` | URL, Domain, Title, Shares, Clicks, Removed, Suspicious, Healthy, Status Code, Last Shared | 5000 |
| `blacklist` | `blacklisted_domains_YYYY-MM-DD.csv` | Domain, Reason, Added By, Added At | Limitsiz |
| `reports` | `link_reports_YYYY-MM-DD.csv` | URL, Domain, Reason, Description, Status, Reporter, Resolved By, Created At, Resolved At | 5000 |
| `suspicious` | `suspicious_links_YYYY-MM-DD.csv` | URL, Domain, Title, Shares, Reasons | Limitsiz |
| `broken` | `broken_links_YYYY-MM-DD.csv` | URL, Status Code, Error, Redirect Count, Check Count, Last Checked | Limitsiz |

**Yeni export tipi eklemek:**
1. `link_previews_controller.rb` → `export_csv` action'ındaki case'e yeni tip ekle
2. Private method olarak `export_yeni_tip_csv` yaz (CSV.generate bloğu)
3. Frontend: `ExportDropdown` component'ına yeni seçenek ekle
4. i18n: `linkPreviews.exportYeniTip` anahtarı ekle

---

## Admin Paneli

### İstatistik Kartları (`/admin/link-previews`)

| Kart | Component | Veri Kaynağı (stats endpoint) | Tıklama Hedefi | Özel Stil |
|------|-----------|-------------------------------|----------------|-----------|
| Toplam Link | `TotalLinksCard` | `stats.total` | — | — |
| Benzersiz Domain | `UniqueDomainsCard` | `stats.unique_domains` | — | — |
| Son 7 Gün | `RecentLinksCard` | `stats.recent_count` | — | — |
| Toplam Tıklama | `TotalClicksCard` | `stats.total_clicks` | — | — |
| En Popüler Domain | `TopDomainCard` | `stats.top_domain` | `/admin/link-previews/${domain}` | — |
| En Popüler Link | `TopLinkCard` | `stats.top_link` | `/admin/link-previews/${domain}` (URL'den domain çıkarılır) | — |
| Kaldırılmış | `RemovedLinksCard` | `stats.removed_count` | `/admin/link-previews/all?status=removed` | — |
| Kara Listeli | `BlacklistedCard` | `stats.blacklisted_count` | `/admin/link-previews/blacklist` | — |
| Kırık Link | `BrokenLinksCard` | `stats.broken_links_count` | `/admin/link-previews/broken` | `ring-red` (value > 0) |
| Şüpheli | `SuspiciousLinksCard` | `stats.suspicious_count` | `/admin/link-previews/suspicious` | `ring-amber` (value > 0) |
| Raporlanan Domain | `ReportedDomainsCard` | `stats.reported_domains_count` | `/admin/link-previews/reports` | `ring-orange` (value > 0) |

Her kart bağımsız bir React component'tır (`src/admin/components/linkPreviewStats/`). Barrel export: `index.ts`.

**Kart prop'ları:**
- Basit kartlar: `value: number` (zorunlu)
- TopDomainCard: `topDomain: { domain, posts_count } | null`, `linkTo?: boolean` (default: true)
- TopLinkCard: `topLink: { url, title, share_count } | null`, `linkTo?: boolean` (default: true)
- Tıklanabilir kartlar: `linkTo?: string | null` — `string` = özel hedef, `null` = tıklama kapalı, `undefined` = varsayılan hedef
- Domain detay kartları: `DomainTotalPostsCard`, `DomainUniqueLinksCard` — sadece `value: number`

**Yeni kart eklemek:**
1. `src/admin/components/linkPreviewStats/YeniKart.tsx` oluştur (AdminStatCard wrap)
2. `index.ts` barrel export'a ekle
3. İlgili sayfada import edip kullan
4. Stats endpoint'ine yeni metrik ekle (gerekirse)

### Alt Sayfalar

| Sayfa | Route (Frontend) | Component | Backend Endpoint | Özellikler |
|-------|------------------|-----------|------------------|------------|
| Ana Sayfa | `/admin/link-previews` | `LinkPreviews` | `index` + `stats` | Domain listesi, 11 istatistik kartı, CSV export |
| Tüm Linkler | `/admin/link-previews/all` | `LinkPreviewAllLinks` | `all_links` + `stats` | URL bazlı, 5 status filtre, toplu kaldırma, URL'den başlatma (`?status=removed`) |
| Domain Detay | `/admin/link-previews/:domain` | `LinkPreviewDomain` | `domain_stats` + `domain_links` | Domain'e özel linkler ve istatistikler, kara listeye ekleme/çıkarma |
| Kırık Linkler | `/admin/link-previews/broken` | `BrokenLinks` | `broken_links` + `stats` | Status code, hata mesajı, kontrol sayısı, post sayısı |
| Şüpheli Linkler | `/admin/link-previews/suspicious` | `SuspiciousLinks` | `suspicious_links` + `stats` | Reason badge'leri, toplu kaldırma |
| Kara Liste | `/admin/link-previews/blacklist` | `LinkPreviewBlacklist` | `blacklist` | Domain ekleme/çıkarma, reason |
| Link Raporları | `/admin/link-previews/reports` | `LinkReports` | `link_reports` + `stats` | Domain bazlı gruplu, onay/red, kara listeye ekleme |

**UYARI:** `:domain` route'u en sonda tanımlı olmalı (catch-all pattern). `broken`, `suspicious`, `blacklist`, `reports`, `all` route'ları önce gelmelidir.

### Filtreleme Sistemi (`LinkPreviewFilters` Component)

Tüm Linkler sayfası (`all_links` endpoint) 5 status filtresi destekler:

| Status | SQL Koşulu | Subquery |
|--------|------------|----------|
| (boş) | Filtre yok — tümü | — |
| `active` | `removed_at IS NULL` | — |
| `removed` | `removed_at IS NOT NULL` | — |
| `suspicious` | `flagged_suspicious = true` | — |
| `blacklisted` | `DOMAIN_EXPR IN (SELECT domain FROM blacklisted_domains)` | SQL subquery |
| `broken` | `media_url IN (SELECT url FROM link_health_checks WHERE healthy = false)` | AR subquery |

Ek filtreler (tüm sayfalarda):
- **Arama:** URL veya title ILIKE
- **Tarih aralığı:** `date_from` / `date_to` (datetime-local, `apply_date_filters` helper)
- **Sıralama:** Paylaşım sayısı (varsayılan), en yeni, en eski, isim

**Yeni filtre eklemek:**
1. Backend: `build_grouped_links` → `case params[:status]` bloğuna yeni when ekle
2. Frontend: `LinkPreviewFilters.tsx` → status select'e yeni option ekle
3. i18n: `linkPreviews.filterYeniFiltre` anahtarı ekle

---

## API Endpoint'leri

### Kullanıcı Endpoint'leri

| Method | Endpoint | İşlev | Body / Params | Dönüş |
|--------|----------|-------|---------------|-------|
| `POST` | `/api/v1/link_clicks` | Link tıklama kaydı | `{ post_id, url }` | `{ message }` |
| `POST` | `/api/v1/link_reports` | Link raporu oluştur | `{ url, reason, description? }` | `{ report }` veya `422` hata |
| `GET` | `/api/v1/link_reports/check?url=` | Rapor durumu kontrol | `?url=` | `{ reported: boolean }` |

### Admin Endpoint'leri (`/api/v1/admin/link_previews/`)

**Listeleme (GET):**

| Endpoint | İşlev | Params | Pagination |
|----------|-------|--------|------------|
| `stats` | 11 istatistik metriği | — | Yok |
| (index) | Domain bazlı liste | `search`, `date_from`, `date_to`, `sort_by`, `page` | 20/sayfa |
| `all_links` | URL bazlı liste | `status`, `search`, `date_from`, `date_to`, `sort_by`, `page` | 20/sayfa |
| `domain_stats?domain=` | Tek domain istatistikleri | `domain` | Yok |
| `domain_links?domain=` | Tek domain linkleri | `domain`, `status`, `search`, `date_from`, `date_to`, `sort_by`, `page` | 20/sayfa |
| `suspicious_links` | Şüpheli linkler + post detayları | `search`, `sort_by`, `page` | 20/sayfa |
| `broken_links` | Kırık linkler + post sayıları | `search`, `page` | 20/sayfa |
| `blacklist` | Kara liste | `search`, `page` | 20/sayfa |
| `link_reports` | Raporlar (domain gruplu) | `search`, `status`, `page` | 20/sayfa |
| `export_csv?type=` | CSV dışa aktarma (6 tip) | `type` | Yok (blob) |

**Yazma İşlemleri:**

| Method | Endpoint | İşlev | Body |
|--------|----------|-------|------|
| `POST` | `blacklist` | Kara listeye ekle | `{ domain, reason? }` |
| `DELETE` | `remove_blacklist` | Kara listeden çıkar | `{ domain }` |
| `DELETE` | `remove_link` | Tek URL kaldır (soft-delete) | `{ url }` |
| `DELETE` | `bulk_remove_links` | Toplu URL kaldır | `{ urls: [] }` |
| `POST` | `restore_link` | Kaldırılmış linki geri yükle | `{ url }` |
| `POST` | `resolve_link_reports` | Raporları "resolved" yap | `{ domain }` |
| `POST` | `dismiss_link_reports` | Raporları "dismissed" yap | `{ domain }` |

### Rails Route Tanımları

```ruby
# Kullanıcı
resources :link_clicks, only: [:create]
resources :link_reports, only: [:create] do
  collection { get 'check' }
end

# Admin
namespace :admin do
  resources :link_previews, only: [] do
    collection do
      get  'stats'
      get  'domain_stats'
      get  'domain_links'
      get  'all_links'
      delete 'remove_link'
      delete 'bulk_remove_links'
      post 'restore_link'
      get  'blacklist'
      post 'blacklist', action: :add_blacklist
      delete 'remove_blacklist'
      get  'broken_links'
      get  'suspicious_links'
      get  'link_reports'
      post 'resolve_link_reports'
      post 'dismiss_link_reports'
      get  'export_csv'
      get  '/', action: :index
    end
  end
end
```

---

## Veritabanı Tabloları

### `post_media` (link ile ilgili kolonlar)

| Kolon | Tip | Default | Açıklama |
|-------|-----|---------|----------|
| `media_type` | string | — | `link` / `video` / `poll` / `document` |
| `media_url` | string | — | Link URL'si |
| `media_data` | jsonb | `{}` | `{ title, description, image_url }` (link preview metadata) |
| `removed_at` | datetime | `nil` | Kaldırılma zamanı (NULL = aktif) |
| `flagged_suspicious` | boolean | `false` | Şüpheli flag'i |
| `suspicious_reasons` | jsonb | `[]` | Sebep array'i (birden fazla sebep birikebilir) |
| `position` | integer | — | Sıralama (default scope: position ASC) |

**Scope'lar:**
- `links` → `media_type = 'link' AND removed_at IS NULL` (aktif linkler)
- `links_with_removed` → `media_type = 'link'` (kaldırılmış dahil — admin sayfalarında kullanılır)
- `suspicious` → `flagged_suspicious = true`

### `link_clicks`

| Kolon | Tip | Null | Açıklama |
|-------|-----|------|----------|
| `user_id` | FK (users) | NOT NULL | Tıklayan kullanıcı |
| `post_id` | FK (posts) | NOT NULL | Tıklanan post |
| `url` | string | NOT NULL | Tıklanan URL |
| `created_at` | datetime | NOT NULL | Tıklama zamanı |

**Index'ler:** `[url, created_at]`, `[user_id, post_id, url, created_at]` (dedup)

### `link_health_checks`

| Kolon | Tip | Default | Açıklama |
|-------|-----|---------|----------|
| `url` | string (unique) | — | Kontrol edilen URL |
| `status_code` | integer | `nil` | HTTP durum kodu (200, 404, 500...) |
| `healthy` | boolean | `true` | 2xx/3xx = true, diğer = false |
| `error_message` | string | `nil` | Hata mesajı (timeout, SSL, DNS...) |
| `redirect_count` | integer | `0` | Redirect zinciri sayısı |
| `check_count` | integer | `0` | Toplam kontrol sayısı |
| `last_checked_at` | datetime | — | Son kontrol zamanı |

### `link_reports`

| Kolon | Tip | Default | Açıklama |
|-------|-----|---------|----------|
| `reporter_id` | FK (users) | NOT NULL | Raporlayan kullanıcı |
| `url` | string | NOT NULL | Raporlanan URL |
| `domain` | string | NOT NULL | URL'den çıkarılan domain (before_validation callback) |
| `reason` | string | NOT NULL | phishing/malware/scam/spam/inappropriate/other |
| `description` | text | `nil` | Opsiyonel açıklama (max 500) |
| `status` | string | `'pending'` | pending/resolved/dismissed |
| `resolved_by_id` | FK (users) | `nil` | Çözen admin |
| `resolved_at` | datetime | `nil` | Çözüm zamanı |

**Index'ler:** `[reporter_id, url]` unique, `[domain]`, `[status]`

### `blacklisted_domains`

| Kolon | Tip | Açıklama |
|-------|-----|----------|
| `domain` | string (unique, NOT NULL) | Engellenen domain |
| `reason` | string | Engelleme sebebi (opsiyonel) |
| `admin_user_id` | FK (users, NOT NULL) | Ekleyen admin |

---

## Teknik Notlar

### Domain Çıkarma — İki Yöntem

Projede domain çıkarma iki farklı yöntemle yapılır:

| Yöntem | Kullanım Yeri | Nasıl |
|--------|---------------|-------|
| **Ruby** | `BlacklistedDomain.extract_domain(url)` | `URI.parse(url).host.sub(/\Awww\./, '')` |
| **SQL** | `DOMAIN_EXPR` (controller sabiti) | `regexp_replace(regexp_replace(regexp_replace(media_url, '^https?://', ''), '/.*', ''), '^www\\.', '')` |

Ruby yöntemi: Model'lerde ve servis'lerde (tek URL ile çalışırken).
SQL yöntemi: Controller sorgularında (toplu GROUP BY, filtreleme — performans için DB seviyesinde).

Her iki yöntem de `www.` prefix'ini kaldırır ve aynı sonucu üretir.

### Pagination Pattern

Tüm paginated endpoint'ler **20 kayıt/sayfa** kullanır. Grouped sorgularda (GROUP BY sonrası COUNT) şu pattern uygulanır:

```ruby
count_sql = "SELECT COUNT(*) FROM (#{base.to_sql}) AS subquery"
total_count = ActiveRecord::Base.connection.select_value(count_sql).to_i
```

Bu pattern `index`, `suspicious_links`, `build_grouped_links` ve `link_reports` action'larında kullanılır.

### Controller Private Helper'lar

| Helper | İşlev | Kullanan Action'lar |
|--------|-------|---------------------|
| `apply_date_filters(scope)` | `date_from`/`date_to` params → tarih filtresi | `index`, `build_grouped_links` |
| `update_link_reports(status)` | Rapor durumu güncelle (resolve/dismiss ortak logic) | `resolve_link_reports`, `dismiss_link_reports` |
| `domain_scope(domain)` | Domain adına göre PostMedium scope'u | `domain_stats`, `domain_links` |
| `build_grouped_links(scope)` | URL gruplama, filtreleme, pagination, post detayları | `all_links`, `domain_links` |

### Soft-Delete Pattern

Linkler fiziksel olarak silinmez. `removed_at` kolonu ile soft-delete yapılır:
- `removed_at = nil` → Aktif link
- `removed_at = Time.current` → Kaldırılmış link
- `restore_link` → `removed_at = nil` (geri yükleme)

`links` scope'u sadece aktif linkleri döndürür. `links_with_removed` scope'u tümünü döndürür (admin sayfaları için).

### Performans Kararları

- **Blacklisted filtre:** `DOMAIN_EXPR IN (SELECT domain FROM blacklisted_domains)` — SQL subquery, Ruby'ye veri çekmez
- **Broken filtre:** `media_url IN (LinkHealthCheck.broken.select(:url))` — AR subquery
- **Tıklama count:** Domain bazlı click count'ta `DOMAIN_EXPR` SQL regex'i `link_clicks.url` üzerinde de çalıştırılır (index kullanamaz — büyük veri setlerinde yavaşlayabilir, gerekirse `link_clicks`'e `domain` kolonu eklenebilir)
- **Stats endpoint:** 9 ayrı DB sorgusu (her biri basit COUNT/aggregate) — birleştirmek okunabilirliği bozar, performans kabul edilebilir seviyede

---

## Dosya Haritası

### Backend (Rails)

```
app/
├── models/
│   ├── link_click.rb              # belongs_to :user, :post. validates :url
│   ├── link_health_check.rb       # scopes: broken, healthy_links, stale. needs_check?(url)
│   ├── link_report.rb             # REASONS, STATUSES, scopes: pending/resolved/dismissed
│   ├── blacklisted_domain.rb      # blocked?(url), extract_domain(url)
│   ├── post_medium.rb             # scopes: links, links_with_removed, suspicious
│   └── notification.rb            # notification_type includes domain_report_threshold, link_auto_removed
├── services/
│   ├── suspicious_domain_detector.rb      # Katman 1: 5 heuristik kontrol
│   ├── link_report_threshold_checker.rb   # Katman 3: eşik sistemi (3/10/30gün)
│   └── health_based_flag_service.rb       # Katman 4: redirect + unhealthy domain
├── jobs/
│   └── link_health_check_job.rb           # HTTP HEAD/GET, redirect takip, timeout
└── controllers/api/v1/
    ├── link_clicks_controller.rb          # create: dedup + sağlık tetikleme
    ├── link_reports_controller.rb         # create + check
    └── admin/
        └── link_previews_controller.rb    # 18 action, 4 private helper, 6 CSV builder
```

### Frontend (React/TypeScript)

```
src/
├── services/api.ts                        # trackLinkClick(), linkReportsAPI.create/check
├── components/Post/
│   ├── PostCard.tsx                        # Link tıklama takibi tetikler
│   ├── LinkPreviewCard.tsx                 # Kullanıcı link preview kartı + tıklama takibi
│   └── LinkReportModal.tsx                 # Kullanıcı rapor modalı (6 sebep)
└── admin/
    ├── api.ts                             # 17 admin API fonksiyonu + exportLinksCsv
    ├── types.ts                           # TypeScript interface'leri (aşağıda)
    ├── components/
    │   ├── LinkPreviewCard.tsx             # Admin link kartı (title, URL, health badge, actions)
    │   ├── LinkPreviewFilters.tsx          # Arama, tarih, sıralama, status filtre bar
    │   └── linkPreviewStats/              # 13 yeniden kullanılabilir istatistik kartı
    │       └── index.ts                   # Barrel export
    └── pages/
        ├── LinkPreviews.tsx               # Ana sayfa: domain listesi, 11 istatistik kartı
        ├── LinkPreviewAllLinks.tsx         # Tüm linkler: URL bazlı, 5 status filtre
        ├── LinkPreviewDomain.tsx           # Domain detay sayfası
        ├── LinkPreviewBlacklist.tsx        # Kara liste yönetimi
        ├── SuspiciousLinks.tsx             # Şüpheli linkler, toplu kaldırma
        ├── BrokenLinks.tsx                # Kırık linkler
        └── LinkReports.tsx                # Kullanıcı raporları yönetimi
```

### TypeScript Tipleri (admin/types.ts)

| Interface | Kullanım |
|-----------|----------|
| `AdminLinkPreviewStats` | Stats endpoint dönüşü (11 metrik + top_domain + top_link) |
| `AdminLinkPreviewDomain` | Domain listesi item'ı (domain, posts_count, click_count, is_blacklisted...) |
| `AdminDomainLink` | URL bazlı link detayı (url, title, share_count, health_status, posts...) |
| `AdminDomainLinkPost` | Link'e ait post özeti (id, short_code, content, username) |
| `AdminDomainStats` | Tek domain istatistikleri (total_posts, unique_links, top_link...) |
| `LinkHealthStatus` | Sağlık durumu (healthy, status_code, error_message) |
| `BlacklistedDomain` | Kara liste item'ı (domain, reason, admin_user, created_at) |
| `AdminSuspiciousLink` | Şüpheli link (url, reasons, posts...) |
| `AdminBrokenLink` | Kırık link (url, status_code, error_message, posts_count...) |
| `AdminLinkReportDomain` | Rapor domain grubu (domain, reports_count, pending_count, reasons...) |

### Frontend Route'ları (App.tsx)

```
/admin/link-previews              → LinkPreviews
/admin/link-previews/all          → LinkPreviewAllLinks
/admin/link-previews/blacklist    → LinkPreviewBlacklist
/admin/link-previews/suspicious   → SuspiciousLinks
/admin/link-previews/broken       → BrokenLinks
/admin/link-previews/reports      → LinkReports
/admin/link-previews/:domain      → LinkPreviewDomain  ← catch-all, en sonda olmalı
```

---

## Hızlı Referans: Nasıl Yapılır?

### Yeni bir tespit kuralı (reason) eklemek
1. İlgili servis'e kontrol metodu ekle (Katman 1: `SuspiciousDomainDetector`, Katman 3: `LinkReportThresholdChecker`, Katman 4: `HealthBasedFlagService`)
2. i18n: `admin.linkPreviews.reason_yeni_reason` anahtarını TR/EN json'lara ekle

### Yeni bir status filtresi eklemek
1. `link_previews_controller.rb` → `build_grouped_links` → `case params[:status]` bloğuna when ekle
2. `LinkPreviewFilters.tsx` → status select'e `<option>` ekle
3. i18n: `admin.linkPreviews.filterYeniFiltre` anahtarı ekle

### Yeni bir istatistik kartı eklemek
1. `src/admin/components/linkPreviewStats/YeniKart.tsx` oluştur
2. `index.ts` barrel export'a ekle
3. İlgili sayfada import et ve kullan
4. Gerekirse stats endpoint'ine yeni metrik ekle

### Yeni bir admin sayfası eklemek
1. `src/admin/pages/YeniSayfa.tsx` oluştur
2. `src/App.tsx` → lazy import ekle ve route tanımla (`:domain` route'undan ÖNCE)
3. Backend endpoint gerekirse controller'a action ekle + `routes.rb`'ye route ekle

### Yeni bir CSV export tipi eklemek
1. `link_previews_controller.rb` → `export_csv` case'e yeni when ekle
2. Private `export_yeni_tip_csv` metodu yaz
3. Frontend: export dropdown'a yeni seçenek ekle
4. i18n: `linkPreviews.exportYeniTip` anahtarı ekle

### Yeni bir rapor sebebi eklemek
1. `LinkReport::REASONS` array'ine ekle
2. `LinkReportModal.tsx` → reason listesine ekle
3. i18n: `linkReport.yeni_sebep` anahtarını TR/EN'ye ekle

### Eşik değerlerini değiştirmek
- Rapor domain eşiği: `LinkReportThresholdChecker::DOMAIN_THRESHOLD`
- Rapor URL auto-remove eşiği: `LinkReportThresholdChecker::URL_AUTO_REMOVE_THRESHOLD`
- Rapor hesap yaşı: `LinkReportThresholdChecker::MIN_ACCOUNT_AGE`
- Sağlıksız domain eşiği: `HealthBasedFlagService::UNHEALTHY_DOMAIN_THRESHOLD`
- Redirect limiti: `LinkHealthCheckJob::MAX_REDIRECTS`
- Sağlık kontrol sıklığı: `LinkHealthCheck.needs_check?` (24 saat)

---

*Son güncelleme: 3 Mart 2026*
