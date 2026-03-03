# Servisler ve Arka Plan İşleri — Teknik Referans

> Tüm service nesneleri ve background job'ların detaylı açıklaması

---

## 1. Service Nesneleri

### 1.1 BlockService

**Dosya:** `app/services/block_service.rb`
**Amaç:** Kullanıcı engelleme/engel kaldırma işlemleri

**Public API:**
```ruby
BlockService.block(blocker:, blocked:)    # → Result(success?, error)
BlockService.unblock(blocker:, blocked:)  # → Result(success?, error)
```

**Davranış:**
- Engelleme sırasında her iki yöndeki takipleri (follow) otomatik kaldırır
- Transaction içinde atomik işlem — ya hepsi ya hiçbiri
- Cache invalidation transaction dışında yapılır (deadlock önleme)
- Kullanıcı kendini engelleyemez

**Çağıran:** `Api::V1::BlocksController`

---

### 1.2 ContentModerationService

**Dosya:** `app/services/content_moderation_service.rb`
**Amaç:** Çok katmanlı içerik moderasyonu (yerel filtre + OpenAI + Google Vision)

**Public API:**
```ruby
ContentModerationService.quick_check(text)  # → Result(flagged?, reason) — senkron, yerel filtre
ContentModerationService.new(post).check!    # → Result — asenkron, tam kontrol (AI + Vision)
```

**Sabitler:**
- `VISION_FLAGGED_LEVELS = %w[LIKELY VERY_LIKELY]`
- `OPENAI_SCORE_THRESHOLDS` — kategori bazlı skor eşikleri (varsayılan: 0.70):

| Kategori | Eşik | Açıklama |
|----------|-------|----------|
| `sexual/minors` | 0.50 | Çocuk istismarı — en düşük eşik, en hassas |
| `hate/threatening` | 0.60 | Nefret içerikli tehdit |
| `harassment/threatening` | 0.60 | Taciz içerikli tehdit |
| `self-harm/intent` | 0.60 | İntihar niyeti |
| `self-harm/instructions` | 0.60 | Kendine zarar talimatı |
| `sexual` | 0.70 | Cinsel içerik |
| `self-harm` | 0.70 | Kendine zarar |
| `violence/graphic` | 0.70 | Grafik şiddet |
| `hate` | 0.75 | Nefret söylemi |
| `harassment` | 0.75 | Taciz |
| `violence` | 0.75 | Şiddet |

> OpenAI'ın kendi `flagged` değeri kullanılmaz — false positive oranı yüksek olduğu için kendi eşik değerlerimizle kontrol ediyoruz. Tanımsız kategoriler için varsayılan eşik **0.70**.
>
> Eşikleri değiştirmek için: `app/services/content_moderation_service.rb` → `OPENAI_SCORE_THRESHOLDS`

**Yerel Filtre Detayları:**
- `config/moderation/profanity_*.yml` kelime listeleri
- Unicode-aware word boundary matching ("ananı" → "kazananı" false positive engeli)
- Turkic lowercase, rakam kaldırma, tekrarlanan karakter sadeleştirme

**Tam Kontrol Akışı:**
1. OpenAI API → metin kategorilendirme (hate_speech, sexual, violence vb.)
2. Google Cloud Vision → görsel analiz (nudity, violence vb.)
3. Bayraklanan post → soft delete + kullanıcıya bildirim
4. API hatası → SAFE_RESULT (post engellenmez)

**Çağıran:**
- `quick_check`: Post oluşturma/güncelleme controller'ı (senkron)
- `check!`: `ModerationJob` (asenkron)

---

### 1.3 FollowService

**Dosya:** `app/services/follow_service.rb`
**Amaç:** Takip ilişkisi yönetimi (takip et, bırak, istek kabul/red)

**Public API:**
```ruby
FollowService.follow(follower:, followed:)       # → Result(success?, followship, error)
FollowService.unfollow(follower:, followed:)      # → Result
FollowService.accept(followship:, current_user:)  # → Result
FollowService.reject(followship:)                 # → Result
```

**Davranış:**
- Kapalı hesap → status: `pending` (takip isteği)
- Açık hesap → status: `accepted` (anında takip)
- Bildirimler transaction dışında `NotifyJob` ile kuyruklanır
- Bildirim tipleri: `follow`, `follow_request`, `follow_accepted`

**Çağıran:** `Api::V1::FollowshipsController`

---

### 1.4 HashtagService

**Dosya:** `app/services/hashtag_service.rb`
**Amaç:** Post içeriğindeki hashtag'leri çıkar ve senkronize et

**Public API:**
```ruby
HashtagService.sync(post)  # → void
```

**Davranış:**
- `Hashtag.extract_names` ile içerikten hashtag'leri çıkarır
- Mevcut vs yeni karşılaştırması (diff) → ekle/kaldır
- `find_or_create_by_names` ile toplu hashtag oluşturma
- Boş içerik → no-op

**Çağıran:** Post model callback'leri (create/update)

---

### 1.5 NotificationService

**Dosya:** `app/services/notification_service.rb`
**Amaç:** Bildirim oluşturma, tercih kontrolü, mention parse

**Public API:**
```ruby
NotificationService.notify(recipient:, actor:, notifiable:, type:)
NotificationService.notify_reposters(post:, actor:, type:)
NotificationService.notify_mentions(text:, actor:, notifiable:, exclude_user_ids:)
```

**Sabitler:**
- `TEMPLATES` — 19 bildirim tipi için mesaj şablonları
- `ADMIN_TYPES` — tercih/engel kontrolünden muaf tipler: `content_moderated`, `account_suspended`, `content_warned`

**Davranış:**
- recipient == actor → bildirim gönderilmez (admin tipleri hariç)
- Engellenen kullanıcılar arası bildirim engeli
- Kullanıcı bildirim tercihlerine saygı (admin tipleri hariç)
- Mention regex: `/@(\w{3,30})/` — unique kullanıcı adları
- Bildirim sonrası okunmamış cache invalidation

**Çağıran:** Controller'lar, diğer servisler, job'lar

---

### 1.6 LinkPreviewService

**Dosya:** `app/services/link_preview_service.rb`
**Amaç:** URL'lerden Open Graph metadata çekme ve önbellekleme

**Public API:**
```ruby
LinkPreviewService.fetch(url)  # → { title:, description:, image_url:, site_name:, url: } | nil
```

**Sabitler:**
- `TIMEOUT = 5` saniye
- `MAX_BODY = 1.megabyte`
- `CACHE_TTL = 24.hours`

**Davranış:**
- URL format doğrulama + kara liste kontrolü
- SHA256 hash ile cache key
- Open Graph meta tag'leri → fallback: standart meta tag'ler
- Encoding sorunlarını handle eder, büyük yanıtları keser
- Ağ hatalarında → nil döner (sessiz hata)

**Çağıran:** `FetchLinkPreviewJob`

> Link güvenliği servisleri (SuspiciousDomainDetector, LinkReportThresholdChecker, HealthBasedFlagService) için bkz: [link-safety-system.md](link-safety-system.md)

---

### 1.7 Feed::PostInterleaver

**Dosya:** `app/services/feed/post_interleaver.rb`
**Amaç:** Feed'de aynı kullanıcıdan arka arkaya post gelmesini engeller

**Public API:**
```ruby
Feed::PostInterleaver.call(posts)  # → reordered Array
```

**Sabitler:**
- `MAX_CONSECUTIVE = 2` — bir kullanıcıdan ardışık max post sayısı

**Algoritma:**
1. İlk geçiş: Kullanıcı başına max 2 ardışık post al, fazlasını atla
2. İkinci geçiş: Atlanan postları farklı kullanıcılar arasındaki boşluklara yerleştir
3. Kalan atlanan postları sona ekle

**Çağıran:** Feed endpoint'leri (FeedQuery concern)

---

## 2. Arka Plan İşleri (Jobs)

Tüm job'lar **Solid Queue** ile çalışır (Redis gerektirmez, DB-backed).

### 2.1 BroadcastDmPermissionJob

**Dosya:** `app/jobs/broadcast_dm_permission_job.rb`
**Kuyruk:** `:default`

```ruby
BroadcastDmPermissionJob.perform_later(user_id)
```

**Amaç:** DM izin ayarı değiştiğinde tüm konuşma partnerlerine gerçek zamanlı bildirim

**Akış:**
1. Kullanıcının tüm 1-1 konuşmalarını tek sorguda yükle
2. İzin seviyesine göre her partner için `can_reply` hesapla
3. `UserNotificationChannel` üzerinden `dm_permission_changed` broadcast

**İzin Seviyeleri:**
- `everyone` → herkes yanıt verebilir
- `following` → sadece takip ettikleri
- `nobody` → kimse yanıt veremez

**Çağıran:** `Api::V1::PreferencesController` (DM ayarı değişikliğinde)

---

### 2.2 FetchLinkPreviewJob

**Dosya:** `app/jobs/fetch_link_preview_job.rb`
**Kuyruk:** `:default`

```ruby
FetchLinkPreviewJob.perform_later(post_id, url)
```

**Amaç:** Post'taki linkler için arka planda preview metadata çek + şüpheli domain kontrolü

**Akış:**
1. Post'ta zaten link medium varsa → atla
2. `LinkPreviewService.fetch(url)` ile metadata çek
3. `SuspiciousDomainDetector.check(url)` ile domain analizi
4. Şüpheli ise → `flagged_suspicious: true` + `suspicious_reason` kaydet
5. Title varsa → `PostMedium` oluştur

**Çağıran:** Post oluşturma controller'ı (link algılandığında)

---

### 2.3 LinkHealthCheckJob

**Dosya:** `app/jobs/link_health_check_job.rb`
**Kuyruk:** `:default`

```ruby
LinkHealthCheckJob.perform_later(url)
```

**Amaç:** URL sağlık kontrolü — HTTP status, redirect zinciri, erişilebilirlik

**Sabitler:**
- `OPEN_TIMEOUT = 3` saniye
- `READ_TIMEOUT = 5` saniye
- `MAX_REDIRECTS = 3`

**Akış:**
1. Önce HEAD request → 405 ise GET'e fallback
2. Redirect'leri takip et (301, 302, 303, 307, 308) — max 3
3. Relative redirect'leri handle et
4. `LinkHealthCheck` kaydını güncelle (status_code, healthy, redirect_count, check_count)
5. `HealthBasedFlagService.check!` çağır (otomatik bayraklama)

**Hata Yönetimi:** Timeout, SSL, DNS, connection error → ayrı error message'lar

**Çağıran:** Admin panel sağlık kontrolü endpoint'i, zamanlanmış görevler

> Detay: [link-safety-system.md](link-safety-system.md)

---

### 2.4 ModerationJob

**Dosya:** `app/jobs/moderation_job.rb`
**Kuyruk:** `:default`

```ruby
ModerationJob.perform_later(post_id)
```

**Amaç:** Post oluşturulduktan sonra asenkron tam içerik moderasyonu

**Akış:**
1. `Post.with_deleted` ile post'u bul (soft-delete durumunu handle et)
2. Silinmişse → atla
3. `ContentModerationService.new(post).check!` çağır

**Çağıran:** Post oluşturma/güncelleme controller'ı (`quick_check` geçtikten sonra)

---

### 2.5 NotifyJob

**Dosya:** `app/jobs/notify_job.rb`
**Kuyruk:** `:default`

```ruby
NotifyJob.perform_later(
  recipient_id:, actor_id:,
  notifiable_type:, notifiable_id:,
  type:
)
```

**Amaç:** Asenkron bildirim oluşturma (polimorfik notifiable desteği)

**Çağıran:** `FollowService`, controller'lar ve diğer servisler

---

### 2.6 NotifyMentionsJob

**Dosya:** `app/jobs/notify_mentions_job.rb`
**Kuyruk:** `:default`

```ruby
NotifyMentionsJob.perform_later(
  text:, actor_id:,
  notifiable_type:, notifiable_id:,
  exclude_user_ids: []
)
```

**Amaç:** Metin içindeki @mention'ları parse edip ilgili kullanıcılara bildirim gönder

**Çağıran:** Post/yorum oluşturma akışları

---

### 2.7 NotifyRepostersJob

**Dosya:** `app/jobs/notify_reposters_job.rb`
**Kuyruk:** `:default`

```ruby
NotifyRepostersJob.perform_later(post_id:, actor_id:, type:)
```

**Amaç:** Post düzenleme/silme durumunda tüm repost sahiplerine bildirim

**Çağıran:** Post düzenleme/silme handler'ları

---

## 3. Entegrasyon Akışları

### İçerik Yayınlama Akışı
```
Post oluşturma
    │
    ├─ [Senkron] ContentModerationService.quick_check → yerel filtre
    │
    ├─ [Async] ModerationJob → ContentModerationService.check! → OpenAI + Vision
    │
    ├─ [Async] FetchLinkPreviewJob → LinkPreviewService + SuspiciousDomainDetector
    │                                    │
    │                                    └─ LinkHealthCheckJob → HealthBasedFlagService
    │
    ├─ [Senkron] HashtagService.sync → hashtag senkronizasyonu
    │
    └─ [Async] NotifyMentionsJob → @mention bildirimleri
```

### Takip Akışı
```
Takip isteği
    │
    └─ FollowService.follow
        ├─ Kapalı hesap → pending + NotifyJob (follow_request)
        └─ Açık hesap  → accepted + NotifyJob (follow)
```

### DM İzin Değişikliği
```
Kullanıcı DM ayarını değiştirdi
    │
    └─ BroadcastDmPermissionJob
        └─ Tüm 1-1 konuşma partnerlerine WebSocket broadcast
            └─ { type: 'dm_permission_changed', can_reply: true/false }
```

---

*Bu doküman servis ve job referansı olarak hazırlanmıştır. Link güvenliği servisleri için [link-safety-system.md](link-safety-system.md) dosyasına bakınız.*
