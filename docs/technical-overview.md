# Sosyal Medya Platformu — Teknik Tanıtım Dokümanı

> Detaylı teknik mimari, özellik envanteri ve mühendislik kararları

---

## 1. Proje Özeti

Tam fonksiyonel bir sosyal medya platformu. Kullanıcı yönetimi, içerik paylaşımı, gerçek zamanlı mesajlaşma, bildirim sistemi, arama/keşif, içerik moderasyonu ve yönetim paneli dahil olmak üzere modern bir sosyal ağ platformunun tüm temel bileşenlerini içerir.

**Teknoloji Kararları:**

| Katman | Teknoloji | Neden |
|--------|-----------|-------|
| Backend | Ruby on Rails 8.1 (API-only) | Hızlı geliştirme, convention over configuration, ActiveRecord ORM |
| Veritabanı | PostgreSQL | JSONB desteği (çoklu dil), gelişmiş indeksleme, trigram GIN, DISTINCT ON |
| Gerçek zamanlı | ActionCable (WebSocket) | Rails native, Solid Cable ile DB-backed (prod) |
| Arka plan işleri | Solid Queue | Redis gerektirmez, DB-backed, Rails 8 standart |
| Dosya depolama | Active Storage | Rails native, S3/GCS/Azure uyumlu |
| Frontend | React 18 + TypeScript | Tip güvenliği, component tabanlı mimari |
| Derleme | Vite 6 | HMR, hızlı derleme, ESM native |
| Stil | Tailwind CSS 4 | Utility-first, koyu tema, responsive |
| Durum yönetimi | React Context API | Lightweight, Redux gerektirmez |
| i18n | i18next + react-i18next | Dinamik dil değişimi, 465+ çeviri anahtarı |

---

## 2. Backend Mimarisi

### 2.1 Dizin Yapısı

```
app/
├── channels/          # ActionCable kanalları (2)
│   ├── application_cable/
│   │   └── connection.rb     # Session-based WS auth
│   ├── conversation_channel.rb
│   └── user_notification_channel.rb
├── controllers/
│   ├── concerns/      # 3 concern (feed_query, geo_locatable, privacy_checkable)
│   └── api/v1/        # 28 controller
│       ├── sessions_controller.rb
│       ├── users_controller.rb
│       ├── posts_controller.rb
│       ├── comments_controller.rb
│       ├── likes_controller.rb
│       ├── reposts_controller.rb
│       ├── bookmarks_controller.rb
│       ├── followships_controller.rb
│       ├── notifications_controller.rb
│       ├── categories_controller.rb
│       ├── search_controller.rb
│       ├── trending_controller.rb
│       ├── conversations_controller.rb
│       ├── conversation_messages_controller.rb
│       ├── message_reactions_controller.rb
│       ├── preferences_controller.rb
│       ├── uploads_controller.rb
│       ├── reports_controller.rb
│       ├── blocks_controller.rb
│       ├── hashtags_controller.rb
│       ├── account_controller.rb
│       ├── feed_controller.rb
│       ├── link_clicks_controller.rb
│       ├── link_reports_controller.rb
│       ├── passwords_controller.rb
│       ├── post_events_controller.rb
│       ├── user_stats_controller.rb
│       ├── verifications_controller.rb
│       └── admin/     # 9 admin controller
│           ├── base_controller.rb
│           ├── dashboard_controller.rb
│           ├── users_controller.rb
│           ├── posts_controller.rb
│           ├── categories_controller.rb
│           ├── reports_controller.rb
│           ├── action_logs_controller.rb
│           ├── hashtags_controller.rb
│           └── link_previews_controller.rb
├── models/            # 36 model (+ 1 concern)
├── policies/          # 6 Pundit policy
├── serializers/       # 7 serializer modülü
├── services/          # 10 service
│   ├── block_service.rb
│   ├── content_moderation_service.rb
│   ├── follow_service.rb
│   ├── hashtag_service.rb
│   ├── notification_service.rb
│   ├── link_preview_service.rb
│   ├── suspicious_domain_detector.rb
│   ├── link_report_threshold_checker.rb
│   ├── health_based_flag_service.rb
│   └── feed/post_interleaver.rb
└── jobs/              # 8 job
    ├── broadcast_dm_permission_job.rb
    ├── fetch_link_preview_job.rb
    ├── link_health_check_job.rb
    ├── moderation_job.rb
    ├── notify_job.rb
    ├── notify_mentions_job.rb
    └── notify_reposters_job.rb

engines/
└── nexus_entities/         # Rails Engine — Entity sistemi (Faz 1)
    ├── app/
    │   ├── controllers/nexus_entities/
    │   │   ├── application_controller.rb
    │   │   └── api/v1/
    │   │       ├── entities_controller.rb
    │   │       ├── entity_members_controller.rb
    │   │       └── entity_connections_controller.rb
    │   ├── models/nexus_entities/
    │   │   ├── entity.rb
    │   │   ├── entity_membership.rb
    │   │   └── entity_connection.rb
    │   ├── policies/nexus_entities/
    │   │   └── entity_policy.rb
    │   └── serializers/nexus_entities/
    │       └── entity_serializer.rb
    ├── config/routes.rb
    ├── db/migrate/
    └── spec/
```

### 2.2 Endpoint Envanteri (95+)

#### Kimlik Doğrulama ve Hesap (10 endpoint)
| Metot | Yol | İşlev |
|-------|-----|-------|
| POST | /login | Email/şifre ile giriş (cihaz + coğrafi konum kaydı) |
| DELETE | /logout | Oturum sonlandırma |
| GET | /me | Mevcut kullanıcı bilgisi |
| POST | /users | Kayıt (email doğrulama token'ı oluşturur) |
| POST | /verify_email | Email doğrulama (şüpheli aktivite algılama) |
| POST | /resend_verification | Doğrulama email'i tekrar gönder (5 dk cooldown) |
| POST | /forgot_password | Şifre sıfırlama talebi (numaralandırma koruması) |
| POST | /reset_password | Token ile şifre sıfırlama |
| POST | /account/change_email | Email değişikliği (24 saat cooldown) |
| POST | /account/change_password | Şifre değişikliği |

#### Kullanıcı Profili (8 endpoint)
| Metot | Yol | İşlev |
|-------|-----|-------|
| GET | /users/:id | Profil görüntüleme (gizlilik kontrollü) |
| PATCH | /users/:id | Profil güncelleme (kullanıcı adı: 30 gün cooldown) |
| GET | /users/check_username | Kullanıcı adı müsaitlik kontrolü |
| GET | /users/check_email | Email müsaitlik kontrolü |
| GET | /users/:id/followers | Takipçi listesi (paginated) |
| GET | /users/:id/following | Takip edilenler (paginated) |
| GET | /users/:id/posts | Kullanıcı postları (görünürlük filtreli) |
| GET | /stats | Kullanıcı istatistikleri |

#### İçerik (12 endpoint)
| Metot | Yol | İşlev |
|-------|-----|-------|
| GET | /posts | Ana feed / keşfet |
| POST | /posts | Post oluştur (4 görsel, kategori, görünürlük, #hashtag) |
| GET | /posts/:id | Post detayı |
| PATCH | /posts/:id | Post düzenle (düzenlendi etiketi) |
| DELETE | /posts/:id | Soft delete (repost sahiplerine bildirim) |
| POST | /posts/:id/like | Beğen (counter cache + bildirim) |
| DELETE | /posts/:id/like | Beğeni kaldır |
| POST | /posts/:id/repost | Repost/alıntı (opsiyonel yorum) |
| POST | /posts/:id/bookmark | Yer imi (koleksiyon + not) |
| DELETE | /posts/:id/bookmark | Yer imi kaldır |
| GET | /posts/:id/likes | Beğenen kullanıcılar |
| POST | /post_events | Analitik (toplu event: view, read, impression) |

#### Yorumlar (4 endpoint)
| Metot | Yol | İşlev |
|-------|-----|-------|
| GET | /posts/:id/comments | Yorum listesi (paginated) |
| POST | /posts/:id/comments | Yorum ekle (@mention bildirimi) |
| PATCH | /comments/:id | Yorum düzenle |
| DELETE | /comments/:id | Yorum sil |

#### Sosyal (6 endpoint)
| Metot | Yol | İşlev |
|-------|-----|-------|
| POST | /users/:id/follow | Takip et (kapalı hesap → istek) |
| DELETE | /users/:id/follow | Takibi bırak |
| GET | /follow_requests | Bekleyen takip istekleri |
| POST | /follow_requests/:id/accept | İsteği kabul et |
| POST | /follow_requests/:id/reject | İsteği reddet |

#### Mesajlaşma (18 endpoint)
| Metot | Yol | İşlev |
|-------|-----|-------|
| GET | /conversations | Konuşma listesi (inbox/requests filtresi, son mesaj + okunmamış) |
| POST | /conversations | Yeni konuşma (1-1 idempotent, grup her zaman yeni) |
| GET | /conversations/:id | Konuşma detayı + mesajlar (paginated) |
| PATCH | /conversations/:id | Grup adı güncelle |
| DELETE | /conversations/:id | Gruptan ayrıl / 1-1 sil |
| POST | /conversations/:id/read | Okundu işaretle (opsiyonel broadcast) |
| GET | /conversations/:id/new_messages | Hafif polling (since parametresi) |
| GET | /conversations/unread_count | Toplam okunmamış sayısı (sadece accepted) |
| GET | /conversations/request_count | Bekleyen mesaj isteği sayısı |
| POST | /conversations/:id/accept | Mesaj isteğini kabul et |
| POST | /conversations/:id/reject | Mesaj isteğini reddet (soft-delete) |
| POST | /conversations/:id/mute | Konuşmayı sessize al/aç |
| POST | /conversations/:id/add_members | Gruba üye ekle (admin yetkisi) |
| POST | /conversations/:id/remove_member | Gruptan üye çıkar (admin yetkisi) |
| POST | /conversations/:id/messages | Mesaj gönder (metin/görsel, DM izin + hesap kısıtlama kontrolü) |
| DELETE | /messages/:id | Mesaj sil (soft delete, herkes için kaldır) |
| POST | /messages/:id/reactions | Emoji reaksiyon ekle |
| DELETE | /messages/:id/reactions | Emoji reaksiyon kaldır |

#### Raporlama (1 endpoint)
| Metot | Yol | İşlev |
|-------|-----|-------|
| POST | /reports | İçerik/kullanıcı raporu (Post, Comment, User, Repost, Conversation) |

**Raporlama Kuralları:**
- Bir kullanıcı aynı içeriği **yalnızca 1 kez** raporlayabilir (kalıcı uniqueness kısıtlaması, cooldown yok)
- Tekrar rapor denemesi → `already_reported` hatası
- Rapor sebepleri: `spam`, `sexual`, `hate_speech`, `harassment`, `violence`, `misinformation`, `other`
- Rapor durumları: `pending` → `resolved` / `dismissed` (admin tarafından)
- Post'un kaldırılması için admin incelemesi gerekir — otomatik kaldırma yok

#### Keşif ve Arama (10 endpoint)
| Metot | Yol | İşlev |
|-------|-----|-------|
| GET | /search | Birleşik arama (kullanıcı + post + kategori) |
| GET | /search/users | Detaylı kullanıcı araması (sıralama: ilgili/takipçi) |
| GET | /search/posts | Detaylı post araması (tarih/kategori filtre) |
| GET | /search/categories | Kategori araması (sistem/kullanıcı filtre) |
| GET | /search/hashtags | Hashtag araması |
| GET | /hashtags/:name | Hashtag detayı + postları (paginated) |
| GET | /trending/posts | Trend postlar (7 gün, engagement score) |
| GET | /trending/users | Popüler kullanıcılar |
| GET | /trending/categories | Trend kategoriler |
| GET | /trending/hashtags | Trend hashtag'ler |

#### Ayarlar ve Bildirimler (6 endpoint)
| Metot | Yol | İşlev |
|-------|-----|-------|
| GET | /preferences | Kullanıcı tercihleri |
| PATCH | /preferences | Tercih güncelle (DM değişikliğinde background job) |
| GET | /notifications | Bildirim listesi (13 tür) |
| POST | /notifications/:id/read | Bildirimi okundu işaretle |
| POST | /notifications/read_all | Tümünü okundu işaretle |
| GET | /notifications/unread_count | Okunmamış sayısı |

#### Feed (3 endpoint)
| Metot | Yol | İşlev |
|-------|-----|-------|
| GET | /feed | Takip edilen kullanıcıların postları (paginated) |
| GET | /feed/following | Sadece takip edilen (filtre) |
| GET | /feed/discover | Keşfet — engagement score sıralaması, interleaver |

#### Link Güvenliği — Kullanıcı Tarafı (2 endpoint)
| Metot | Yol | İşlev |
|-------|-----|-------|
| POST | /link_clicks | Link tıklama kaydı (url, post_id) |
| POST | /link_reports | Şüpheli link raporu (url, reason) — eşik aşılırsa otomatik bayrak |

**Link Raporlama Kuralları:**
- Bir kullanıcı aynı URL'yi **yalnızca 1 kez** raporlayabilir (kalıcı uniqueness kısıtlaması)
- Rapor sebepleri: `phishing`, `malware`, `scam`, `spam`, `inappropriate`, `other`
- Eşik aşıldığında (varsayılan: 3 rapor) → `LinkReportThresholdChecker` otomatik olarak `flagged_suspicious: true` işaretler
- Detaylı bilgi: [docs/link-safety-system.md](link-safety-system.md)

### 2.2b NEXUS Entity Endpoint'leri (8 endpoint) — `/nexus` prefix

| Metot | Yol | İşlev |
|-------|-----|-------|
| GET | /nexus/api/v1/entities | Entity listesi (tür/arama filtreli, paginated) |
| POST | /nexus/api/v1/entities | Entity oluştur (company/place/event/project) |
| GET | /nexus/api/v1/entities/:slug | Entity detayı (visibility + policy kontrollü) |
| PATCH | /nexus/api/v1/entities/:slug | Entity güncelle (manager yetkisi) |
| DELETE | /nexus/api/v1/entities/:slug | Entity sil (owner/admin yetkisi) |
| GET | /nexus/api/v1/entities/:slug/members | Üye listesi (paginated, görünürlük kontrollü) |
| POST | /nexus/api/v1/entities/:slug/members | Üye ekle (manager yetkisi) |
| DELETE | /nexus/api/v1/entities/:slug/members/:id | Üye kaldır (soft delete — ended_at) |
| GET | /nexus/api/v1/entities/:slug/connections | Entity bağlantıları |
| POST | /nexus/api/v1/entities/:slug/connections | Bağlantı oluştur (5 tür) |
| DELETE | /nexus/api/v1/entities/:slug/connections/:id | Bağlantı kaldır |

### 2.3 Veritabanı Şeması

#### Kullanıcı Alanı (7 tablo)

**users**: Temel hesap bilgileri
- `email` (unique, case-insensitive), `username` (unique, case-insensitive)
- `password_digest` (bcrypt), `account_status` (active/suspended/deleted)
- `email_verified`, `is_admin`, `last_seen_at`

**user_profiles**: Profil detayları
- `full_name`, `bio`, `motto`, `avatar_url`, `cover_photo_url`
- `website`, `birth_date`, `gender`, `country`, `city`

**user_preferences**: Kullanıcı ayarları
- Bildirimler: `email_notifications`, `push_notifications`, `sms_notifications`
- Gizlilik: `show_online_status`, `allow_tagging`, `profile_visibility`
- Mesajlaşma: `allow_dms_from`, `show_read_receipts`, `show_typing_indicator`
- Görünüm: `theme`, `locale`, `timezone`

**user_stats**: Önbelleklenmiş istatistikler
- `followers_count`, `following_count`, `posts_count`
- `likes_received`, `comments_received`, `reposts_received`, `bookmarks_received`

**user_tokens**: Güvenlik token'ları
- `token_digest` (hash'lenmiş), `token_type`, `expires_at`
- `created_ip`, `created_country`, `used_ip`, `used_country` (şüpheli aktivite algılama)

**user_login_logs**: Giriş denetim kaydı
- `ip_address`, `country`, `city`, `device_type`, `browser`, `os`
- `success` (başarılı/başarısız giriş)

**username_histories**: Kullanıcı adı değişiklik geçmişi
- `old_username`, `new_username`, `reserved_until` (90 gün)

#### İçerik Alanı (9 tablo)

**posts**: Ana içerik
- `content` (max 5000 karakter), `short_code` (8 karakter unique)
- `visibility` (public/followers/private), `is_edited`, `deleted_at` (soft delete)
- `primary_category_id`, counter cache'ler

**post_images**: Görsel ekler (max 4/post)
**post_media**: Link preview medyası
- `media_url`, `media_type` (link), `title`, `description`, `thumbnail_url`
- `removed_at` (soft delete), `flagged_suspicious`, `suspicious_reason`
**post_categories**: Çoklu kategori ilişkisi
**post_events**: Analitik event'ler (view, read, impression, scroll_past)
**post_hashtags**: Post-hashtag ilişkileri
**comments**: Yorumlar
**categories**: Sistem + kullanıcı kategorileri (JSONB çoklu dil: `name_translations`, `description_translations`)
**hashtags**: Hashtag'ler (`name`, `posts_count` counter cache)

#### Etkileşim Alanı (5 tablo)

**likes**: Beğeniler (unique: user + post)
**reposts**: Repost/alıntılar (unique: user + original_post)
**bookmarks**: Yer imleri (koleksiyon + not desteği)
**followships**: Takip ilişkileri (status: pending/accepted)
**blocks**: Kullanıcı engelleme (çift yönlü kontrol)

#### Mesajlaşma Alanı (5 tablo)

**conversations**: Konuşma thread'leri (`is_group`, `group_name`, `created_by_id`, `last_message_at`)
**conversation_participants**: Katılım kaydı
- `last_read_at`: Son okuma zamanı
- `left_at`: Gruptan ayrılma (soft delete)
- `accepted_at`: Mesaj isteği kabul zamanı (NULL = bekleyen istek)
- `muted`: Sessize alma
**messages**: Mesajlar (`message_type`: text/image/system, `deleted_at` soft delete)
**message_images**: Mesaj görselleri (max 4/mesaj)
**message_reactions**: Emoji reaksiyonlar (unique: message + user + emoji)

#### Link Güvenliği Alanı (4 tablo)

**link_clicks**: Link tıklama kayıtları
- `url`, `post_id`, `user_id`, `created_at`

**link_health_checks**: URL sağlık kontrolü sonuçları
- `url` (unique), `status_code`, `healthy`, `error_message`
- `redirect_count`, `check_count`, `last_checked_at`

**link_reports**: Kullanıcı link raporları
- `url`, `domain`, `user_id`, `reason`, `status` (pending/resolved/dismissed)
- `resolved_by_id`, `resolved_at`

**blacklisted_domains**: Kara listedeki domain'ler
- `domain` (unique), `reason`, `added_by_id`

> Detay: [docs/link-safety-system.md](link-safety-system.md) — 4 katmanlı güvenlik sistemi, servisler, job'lar, eşik değerleri

#### NEXUS Entity Alanı (3 tablo — Rails Engine)

**nexus_entities_entities**: Şirket, mekan, etkinlik, proje
- `entity_type` (company/place/event/project), `name`, `slug` (unique)
- `visibility` (public/followers/private), `owner_id` (FK → users)
- `metadata` (JSONB), `starts_at`, `ends_at`, `website`, `location`
- `members_count`, `followers_count` (counter cache)
- GIN indeks: full-text search on name

**nexus_entities_entity_memberships**: Entity üyelikleri
- `entity_id`, `user_id` (unique pair), `role`, `visibility`
- `started_at`, `ended_at` (soft delete)

**nexus_entities_entity_connections**: Entity arası bağlantılar
- `source_entity_id`, `target_entity_id`, `connection_type`
- Türler: located_at, part_of, sponsored_by, partnered_with, organized_by
- Self-referencing koruması

#### Moderasyon Alanı (4 tablo)

**reports**: İçerik raporları (reporter, reportable polymorphic, reason, status)
**user_warnings**: Kullanıcı uyarıları (kademeli yaptırım sistemi)
**content_moderations**: Otomatik içerik moderasyon kayıtları
**admin_action_logs**: Yönetici eylem denetim kaydı

### 2.4 Mesaj İstekleri (Message Requests)

Instagram benzeri mesaj isteği sistemi. Takip etmediğin birinden gelen ilk mesaj "Mesaj İstekleri" klasörüne düşer.

```
Kullanıcı A (takipçi değil)          Sunucu                    Kullanıcı B
    │                                    │                           │
    ├─ POST /conversations ─────────────▶│                           │
    │  { user_ids: [B.id] }              │ dm_needs_request?(B) → ✓  │
    │                                    │ B.accepted_at = NULL      │
    │                                    │ A.accepted_at = now       │
    │                                    │                           │
    ├─ POST /messages ──────────────────▶│ message.save!             │
    │  { content: 'Merhaba' }            │                           │
    │                                    ├─ WS: new_dm_request ────▶│ requestCount++
    │                                    │                           │
    │                                    │ [B opens request]         │
    │                                    │◀── POST /accept ─────────┤
    │                                    │ B.accepted_at = now       │
    │                                    │ → Konuşma inbox'a geçer   │
    │                                    │                           │
    │                                    │ [veya B rejects]          │
    │                                    │◀── POST /reject ─────────┤
    │                                    │ B.left_at = now           │
    │                                    │ → A bilmez, B görmez      │
```

**Tasarım kararı:** `accepted_at` timestamp (NULL = pending, non-NULL = accepted). Reddetme mevcut `left_at` pattern'ini kullanır. Gruplar her zaman `accepted_at = Time.current` ile oluşturulur.

**Scope'lar:**
- `inbox_for_user`: `where.not(accepted_at: nil)` — kabul edilen konuşmalar
- `requests_for_user`: `where(accepted_at: nil, is_group: false)` — bekleyen istekler

### 2.5 Gerçek Zamanlı Mimari (ActionCable)

```
Kullanıcı A                    Sunucu                    Kullanıcı B
    │                             │                           │
    ├─ subscribe ────────────────▶│ ConversationChannel       │
    │  { conversation_id: 5 }     │   ├─ participant? ✓       │
    │                             │   └─ stream_for(conv)     │
    │                             │                           │
    │  perform('typing',          │                           │
    ├─ { typing: true }) ────────▶│ @conversation cache       │
    │                             │ preference check          │
    │                             ├─ broadcast ──────────────▶│ { type: 'typing' }
    │                             │                           │
    │  POST /messages             │                           │
    ├─ { content: 'Merhaba' } ──▶│ message.save!             │
    │                             │ touch last_message_at     │
    │                             ├─ ConversationChannel ────▶│ { type: 'new_message' }
    │                             ├─ UserNotificationChannel ▶│ { type: 'new_dm' / 'new_dm_request' }
    │                             │                           │
    │                             │  [Polling Fallback]       │
    │                             │◀── GET /new_messages?since=│
    │                             │     (her 5 saniye)        │
```

**Kanallar:**
- `ConversationChannel`: Mesaj, typing, read, reaction, message_deleted event'leri
- `UserNotificationChannel`: new_dm, new_dm_request, dm_permission_changed event'leri

**Event Tipleri:**
| Event | Kanal | Açıklama |
|-------|-------|----------|
| new_message | ConversationChannel | Yeni mesaj (metin/görsel/sistem) |
| typing | ConversationChannel | Yazma göstergesi (tercih kontrollü) |
| read | ConversationChannel | Okundu bilgisi (tercih kontrollü) |
| reaction | ConversationChannel | Emoji reaksiyon ekleme/kaldırma |
| message_deleted | ConversationChannel | Mesaj silindi |
| new_dm | UserNotificationChannel | Kabul edilmiş konuşmada yeni mesaj |
| new_dm_request | UserNotificationChannel | Bekleyen istek konuşmasında yeni mesaj |
| dm_permission_changed | UserNotificationChannel | DM izin ayarı değişti |

**Yedek mekanizma:** WebSocket bağlantısı kurulamazsa 5 saniyelik hafif polling devreye girer. `new_messages?since=<timestamp>` endpoint'i sadece yeni mesajları döndürür.

### 2.6 Güvenlik Mimarisi

```
HTTP İsteği
    │
    ▼
[Rack::Attack] → IP bazlı rate limiting
    │
    ▼
[CORS Middleware] → Sadece izin verilen origin'ler
    │
    ▼
[Session Auth] → cookies.signed[:user_id] / session[:user_id]
    │
    ▼
[authenticate_user!] → account_status == 'active' kontrolü
    │
    ▼
[Pundit Policy] → Kaynak bazlı yetkilendirme
    │
    ▼
[Strong Parameters] → Parametre filtreleme
    │
    ▼
[ActiveRecord Validation] → Model seviyesi doğrulama
    │
    ▼
[Parametrize Sorgular] → SQL injection koruması
```

**Rate Limiting (Rack::Attack):**
| Kural | Limit | Kapsam |
|-------|-------|--------|
| Genel API | Ayarlanabilir | IP bazlı |
| Mesaj gönderme | 30/dakika | IP bazlı |
| Mesaj gönderme | 10/dakika | Kullanıcı + konuşma bazlı (atomic increment) |
| Emoji reaksiyon | 30/dakika | Kullanıcı bazlı |

**Hesap Kısıtlamaları:**
- Email doğrulanmamış hesaplar DM atamaz
- 3 günden yeni hesaplar DM atamaz (`can_send_dm?` helper)
- Engellenen kullanıcılar arası DM engeli (`can_dm?` helper)
- DM izin tercihi: everyone / following / nobody

**Ek güvenlik katmanları:**
- Token hash'leme (bcrypt ile saklanır, plain text DB'de tutulmaz)
- Coğrafi konum takibi (farklı ülkeden token kullanımı → şüpheli uyarı)
- Email gönderim cooldown (5 dk), şifre sıfırlama cooldown (24 saat)
- Kullanıcı numaralandırma koruması (geçersiz email'de aynı yanıt)
- Kullanıcı adı rezervasyonu (değişiklik sonrası 90 gün)
- Active Storage URL doğrulaması (harici URL engelleme)
- Upload doğrulaması (dosya boyutu, MIME tipi, content-type kontrolü)
- SQL injection koruması (parametrize sorgular, `sanitize_sql_like`)

### 2.7 İçerik Moderasyonu

**Kademeli Yaptırım Sistemi:**
| Uyarı Sayısı (30 gün) | Yaptırım |
|------------------------|----------|
| 3+ uyarı | 7 gün hesap askıya alma |
| 6+ uyarı | 30 gün hesap askıya alma |
| 9+ uyarı | Kalıcı hesap askıya alma |

**Rapor Nedenleri:** spam, sexual, hate_speech, harassment, violence, misinformation, other

**Link Güvenliği Moderasyonu:**
- 4 katmanlı güvenlik sistemi: heuristik analiz → domain kara listesi → kullanıcı raporları → pasif sağlık tespiti
- Şüpheli domain pattern algılama (`SuspiciousDomainDetector`), kara liste yönetimi
- Kullanıcı link raporları → eşik aşılırsa otomatik bayraklama (`LinkReportThresholdChecker`)
- URL sağlık kontrolü → kırık domain'ler otomatik bayraklanır (`HealthBasedFlagService`)
- Detay: [docs/link-safety-system.md](link-safety-system.md)

**Admin Bildirim Sistemi:**
- `ADMIN_TYPES` (content_warned, account_suspended, content_moderated) blok/self kontrolünden muaf
- Admin uyarısı verdiğinde kullanıcıya otomatik bildirim
- Otomatik askıya almada ek bildirim

### 2.8 Yönetim Paneli (Admin)

9 admin controller, tam kapsamlı yönetim paneli.

**Admin Endpoint'leri — Genel:**
| Metot | Yol | İşlev |
|-------|-----|-------|
| GET | /admin/dashboard | İstatistikler (kullanıcı, post, yorum, beğeni, kategori) |
| GET | /admin/users | Kullanıcı listesi (arama, filtreleme, sıralama) |
| GET | /admin/users/:id | Kullanıcı detayı (profil, istatistik, raporlar) |
| POST | /admin/users/:id/suspend | Hesap askıya alma (süreli/kalıcı) |
| POST | /admin/users/:id/activate | Hesabı aktifleştirme |
| DELETE | /admin/users/:id/delete_account | Hesap soft-delete |
| GET | /admin/posts | Post listesi (arama, filtreleme) |
| GET | /admin/posts/:id | Post detayı |
| DELETE | /admin/posts/:id/bulk_remove | Toplu post kaldırma |
| GET | /admin/categories | Kategori yönetimi |
| GET | /admin/hashtags | Hashtag listesi |
| DELETE | /admin/hashtags/:id | Hashtag sil |
| DELETE | /admin/hashtags/bulk_delete | Toplu hashtag sil |
| GET | /admin/reports | Rapor listesi (tür/durum filtresi) |
| GET | /admin/reports/:type/:id | Rapor detayı (tüm şikayetler) |
| POST | /admin/reports/:type/:id/resolve | Rapor çözme + uyarı verme |
| POST | /admin/reports/:type/:id/dismiss | Rapor reddetme |
| GET | /admin/action_logs | Yönetici eylem denetim kaydı |

**Admin Endpoint'leri — Link Güvenliği (17 endpoint):**
| Metot | Yol | İşlev |
|-------|-----|-------|
| GET | /admin/link_previews | Link listesi (durum/domain/tarih filtreli, paginated) |
| GET | /admin/link_previews/stats | Genel istatistikler (toplam, şüpheli, kırık, tıklama) |
| GET | /admin/link_previews/domain_stats | Domain bazlı istatistik |
| GET | /admin/link_previews/link_reports | Link rapor listesi |
| GET | /admin/link_previews/all_links | Tüm linkler (gruplu, CSV export) |
| GET | /admin/link_previews/suspicious | Şüpheli linkler |
| GET | /admin/link_previews/broken | Kırık linkler |
| POST | /admin/link_previews/remove_link | Link kaldır (soft delete) |
| POST | /admin/link_previews/bulk_remove | Toplu link kaldır |
| POST | /admin/link_previews/restore_link | Kaldırılan linki geri al |
| POST | /admin/link_previews/resolve_reports | Raporları çöz |
| POST | /admin/link_previews/dismiss_reports | Raporları reddet |
| GET | /admin/link_previews/blacklist | Kara liste |
| POST | /admin/link_previews/blacklist | Domain ekle |
| DELETE | /admin/link_previews/blacklist | Domain kaldır |
| POST | /admin/link_previews/check_health | URL sağlık kontrolü tetikle |
| GET | /admin/link_previews/export_csv | CSV dışa aktarım (6 tür) |

> Detaylı API referansı: [docs/link-safety-system.md](link-safety-system.md)

**Mesajlaşma Moderasyonu:**

Admin panelinde mesajlaşma moderasyonu rapor sistemi üzerinden çalışır:

- Kullanıcılar konuşmaları raporlayabilir (Post, Comment, User, Repost, **Conversation**)
- Admin rapor detayında konuşma özetini görür: `group_name`, `participant_count`, `created_by`
- Rapor çözüldüğünde konuşma oluşturucusuna (`created_by`) otomatik uyarı verilir
- Uyarı → kademeli yaptırım sistemi devreye girer (3/6/9 uyarı eşikleri)
- Hesap askıya alındığında kullanıcı mesajlaşma dahil tüm özelliklere erişimi kaybeder
- Tüm admin eylemleri `AdminActionLog`'a kaydedilir (IP adresi dahil)

**Rapor Çözüm Akışı (Konuşma):**
```
Admin: POST /admin/reports/Conversation/123/resolve
    │  { admin_note: "Spam grubu", warn_user: true }
    │
    ▼
[1] Tüm bekleyen raporlar → status: 'resolved'
[2] Konuşma sahibine (created_by) UserWarning oluşturulur
[3] Uyarı bildirimi gönderilir (ADMIN_TYPES muafiyetiyle)
[4] Eşik kontrolü: 3+ uyarı → otomatik askıya alma
[5] AdminActionLog kaydı oluşturulur
```

### 2.9 Performans Optimizasyonları

| Sorun | Çözüm |
|-------|-------|
| N+1 sorgu (feed) | `includes` + `preload_current_user_state` (beğeni/yer imi/repost tek sorguda) |
| N+1 sorgu (konuşmalar) | `set_conversation` → `includes(conversation_participants: { user: :user_profile })` |
| N+1 sorgu (DM izin) | `can_dm?` döngüsünde `.includes(:user_preference)`, following topluca çekilir |
| Sayım sorguları | Counter cache: posts_count, likes_count, comments_count, reposts_count |
| Typing performansı | `@conversation` instance variable cache (tuş başına 2 sorgu tasarrufu) |
| Broadcast bloklama | `BroadcastDmPermissionJob` → Solid Queue ile arka planda |
| Polling ağırlığı | `new_messages?since=<ts>` → Sadece yeni mesajlar, tam sayfa değil |
| Feed sorgusu | Raw SQL + UNION (posts + reposts birleştirme) |
| Keşfet çeşitliliği | Post interleaver + soft randomization |
| Race condition (reaksiyon) | `rescue ActiveRecord::RecordNotUnique` (duplicate koruma) |
| Race condition (rate limit) | Atomic `Rails.cache.increment` (okuma-yazma yarışı yok) |
| Admin arama | Trigram GIN indeksleri (ILIKE optimizasyonu) |
| Okunmamış sayı | Cache invalidation pattern (`invalidate_unread_notifications_cache!`) |
| Link preview sorguları | `pluck` yerine AR subquery (`where(url: scope.select(:media_url))`) |
| Domain filtresi (SQL) | `DOMAIN_EXPR` — `regexp_replace` ile SQL'de domain çıkarma (Ruby'ye çekmeden) |
| Link rapor eşiği | `LinkReportThresholdChecker` — rapor sayısı eşik aşarsa otomatik bayrak |
| Sağlık kontrolü | `LinkHealthCheckJob` — her URL için async sağlık kontrolü, redirect sayma |

---

## 3. Frontend Mimarisi

### 3.1 Sayfa Yapısı

#### Kullanıcı Sayfaları (17 dosya)

| Sayfa | Yol | Özellikler |
|-------|-----|------------|
| Feed | `/` | Takip edilen kullanıcıların postları, sonsuz kaydırma |
| Keşfet | `/feed/discover` | Trend içerikler, engagement score sıralaması |
| Post Detay | `/:username/posts/:shortCode` | Yorum thread'i, paylaşım, düzenleme |
| Repost Detay | `/:username/repost/:repostId` | Alıntı görünümü |
| Profil | `/:username` | 9 sekmeli profil (postlar, repostlar, kategoriler, takipçiler...) |
| Arama | `/search` | 4 sekmeli arama (tümü, kullanıcı, post, kategori) |
| Kategori | `/category/:slug` | Kategori postları |
| Hashtag | `/hashtag/:name` | Hashtag postları |
| Ayarlar | `/settings` | Dil, tema, gizlilik, bildirim, mesajlaşma ayarları |
| Mesajlar | `/messages` | Konuşma listesi (inbox/istekler tab barı) |
| Konuşma | `/messages/:conversationId` | Mesaj thread'i, görsel, reaksiyon, istek barı |
| Bildirimler | `/notifications` | 13 türde bildirim |
| Giriş/Kayıt | `/login`, `/register` | Doğrulama akışı |
| Landing | `/landing` | Uygulama tanıtım sayfası |

#### Admin Sayfaları (18 dosya)

| Sayfa | Yol | Özellikler |
|-------|-----|------------|
| Dashboard | `/admin` | Genel istatistikler |
| Users | `/admin/users` | Kullanıcı yönetimi (arama, filtre, sıralama) |
| UserDetail | `/admin/users/:id` | Kullanıcı detayı (profil, postlar, raporlar) |
| Posts | `/admin/posts` | Post yönetimi |
| PostDetail | `/admin/posts/:id` | Post detayı |
| Categories | `/admin/categories` | Kategori yönetimi |
| Hashtags | `/admin/hashtags` | Hashtag yönetimi (toplu silme) |
| Reports | `/admin/reports` | Rapor listesi (tür/durum filtresi) |
| ReportDetail | `/admin/reports/:type/:id` | Rapor detayı + çözüm/red |
| LinkPreviews | `/admin/link-previews` | Link güvenliği ana sayfa (istatistikler) |
| LinkPreviewAllLinks | `/admin/link-previews/all` | Tüm linkler (gruplu, CSV export) |
| LinkPreviewDomain | `/admin/link-previews/domain/:domain` | Domain bazlı detay |
| LinkReports | `/admin/link-previews/reports` | Link raporları |
| SuspiciousLinks | `/admin/link-previews/suspicious` | Şüpheli linkler (toplu kaldırma) |
| BrokenLinks | `/admin/link-previews/broken` | Kırık linkler |
| LinkPreviewBlacklist | `/admin/link-previews/blacklist` | Domain kara listesi |
| ActionLogs | `/admin/action-logs` | Yönetici eylem denetim kaydı |
| Notes | `/admin/notes` | Admin notları |

### 3.2 Context Mimarisi

```
<ErrorBoundary>
  <AuthProvider>         ← Oturum durumu, login/logout
    <ThemeProvider>       ← Koyu/açık tema, sistem tercihi
      <NotificationProvider>  ← Bildirim sayısı, polling
        <DMProvider>          ← DM sayısı, istek sayısı, WebSocket, izin değişiklikleri
          <CreatePostProvider> ← Modal durumu, feed yenileme sinyali
            <Router>
              <App />
            </Router>
          </CreatePostProvider>
        </DMProvider>
      </NotificationProvider>
    </ThemeProvider>
  </AuthProvider>
</ErrorBoundary>
```

**DMContext detayları:**
- `unreadDMCount` — kabul edilmiş konuşmalardaki okunmamış sayısı
- `requestCount` — bekleyen mesaj isteği sayısı
- WebSocket: `new_dm` → unread++, `new_dm_request` → requestCount++
- Visibility-aware polling (5 dk drift correction, sadece aktif sekmede)

### 3.3 Hook'lar (16 Custom Hook)

| Hook | İşlev |
|------|-------|
| `usePagination` | 5 dk TTL cache, sayfa biriktirme, Intersection Observer tetikleme |
| `useInfiniteScroll` | Intersection Observer ile sonsuz kaydırma |
| `useConversationData` | Konuşma state, mesaj yükleme, pagination, WebSocket merge |
| `useConversationRealtime` | WebSocket mesaj/typing/read/reaction/permission event yönetimi |
| `useMessageComposer` | Mesaj input, görsel upload, gönderim, typing göstergesi |
| `useGroupActions` | Grup adı güncelleme, üye ekleme/çıkarma, ayrılma, sessize alma |
| `useFollowBlock` | Takip/engelleme işlemleri, onay dialog'ları |
| `usePostMenu` | Post context menü aksiyonları (düzenle, sil, sabitle, engelle, rapor) |
| `usePostComments` | Yorum CRUD, @mention, düzenleme |
| `useProfileData` | Profil verisi, takip durumu, istatistikler |
| `useProfileTabs` | Lazy-loaded profil sekmeleri |
| `useClickOutside` | Element dışı tıklama algılama |
| `useDebouncedValue` | Debounce pattern |
| `useFocusTrap` | Modal focus trap + önceki focus geri yükleme |
| `useModalBehavior` | Escape tuşu, body overflow, focus yönetimi |
| `useViewTracker` | Post görüntüleme/okuma takibi (Intersection Observer) |

### 3.4 Bileşenler (58+ Bileşen)

**Kullanıcı Bileşenleri (38):**

| Dizin | Bileşen Sayısı | Örnekler |
|-------|----------------|----------|
| Common | 16 | Avatar, Button, Modal, Spinner, ReportModal, ConfirmDialog, Lightbox, MentionTextarea |
| Layout | 6 | Layout, MobileHeader, MobileNav, Navbar, RightPanel, Sidebar |
| Messages | 5 | MessageBubble, MessageRequestBar, GroupInfoModal, EmojiPicker, NewConversationModal |
| Post | 9 | PostCard, CreatePostModal, PostMenu, ImageGrid, ImagePicker, PostActions, LinkPreviewCard, LinkReportModal, CommentSection |
| Profile | 2 | CategoryModal, ProfileEditModal |

**Admin Bileşenleri (20):**

| Dizin | Bileşen Sayısı | Örnekler |
|-------|----------------|----------|
| Genel | 8 | AdminLayout, AdminSidebar, AdminTable, AdminUsersTable, AdminPostsTable, AdminBadge, AdminPagination, AdminStatCard |
| Link Preview | 3 | LinkPreviewCard, LinkPreviewFilters, EngagementScore |
| Link Stat Kartları | 13 | TotalLinksCard, UniqueDomainsCard, SuspiciousLinksCard, BrokenLinksCard, BlacklistedCard, TotalClicksCard, TopDomainCard, TopLinkCard, RecentLinksCard, RemovedLinksCard, ReportedDomainsCard, DomainTotalPostsCard, DomainUniqueLinksCard |

### 3.5 Öne Çıkan Teknik Kararlar

**Görsel sıkıştırma (istemci tarafı):**
- Canvas API ile yeniden boyutlandırma (max 1920px)
- Kalite azaltma (JPEG 0.8)
- Upload öncesi dosya boyutu optimize edilir

**Sonsuz kaydırma (usePagination hook):**
- 5 dakika TTL cache
- Sayfa bazlı veri biriktirme
- Intersection Observer ile tetikleme
- Loading state yönetimi

**Optimistik güncelleme:**
- Mesaj gönderiminde anında UI güncellemesi (temp ID)
- Sunucu yanıtıyla gerçek ID ile değiştirme
- Hata durumunda geri alma

**Lazy loading:**
- Tüm sayfalar `React.lazy()` ile yüklenir
- `Suspense` fallback ile loading spinner
- İlk yükleme boyutunu minimize eder

**Mention sistemi:**
- `@` yazıldığında debounced kullanıcı araması
- Dropdown seçim
- Render'da clickable link'e dönüştürme

**Hashtag sistemi:**
- `#hashtag` otomatik ayrıştırma ve clickable link oluşturma
- Trending hashtag'ler
- Hashtag arama sayfası

**Mesaj listesi performansı:**
- CSS `content-visibility: auto` ile browser-native render optimizasyonu
- `containIntrinsicSize: 'auto 60px'` ile layout hesaplaması minimize
- Sıfır JS overhead, framework bağımsız

**Silent API çağrıları:**
- `_silent: true` parametresi ile interceptor toast bastırma
- Bileşen seviyesinde özel hata yönetimi (örn: ReportModal)

### 3.6 Responsive Tasarım

```
Mobil (< 768px)          Tablet (768-1024px)        Desktop (> 1024px)
┌──────────────┐        ┌──────┬──────────┐        ┌──────┬──────────┬──────┐
│   Header     │        │      │          │        │      │          │      │
├──────────────┤        │ Side │  İçerik  │        │ Side │  İçerik  │ Sağ  │
│              │        │ bar  │          │        │ bar  │          │Panel │
│   İçerik     │        │      │          │        │      │          │      │
│              │        │      │          │        │      │          │      │
├──────────────┤        └──────┴──────────┘        └──────┴──────────┴──────┘
│  Bottom Nav  │
└──────────────┘
```

---

## 4. Benzersiz Mühendislik Kararları

### 4.1 Feed Algoritması
```sql
-- Takip + Repost birleştirme (UNION)
SELECT id, 'post' AS type, ...
FROM posts
WHERE user_id IN (takip_ettiklerim)

UNION ALL

SELECT original_post_id, 'repost' AS type, ...
FROM reposts
WHERE user_id IN (takip_ettiklerim)

ORDER BY created_at DESC
LIMIT 20 OFFSET ?
```

### 4.2 Keşfet Algoritması
```ruby
# Engagement score + zaman bonusu
discover_score = (likes * 1) + (comments * 2) + (reposts * 3) + time_bonus
# time_bonus: Son 24 saat → +10, 48 saat → +5, 72 saat → +2
# Post interleaver: Aynı kullanıcıdan arka arkaya gelmeyi engeller
```

### 4.3 DM İzin Yayılımı
```
Kullanıcı DM ayarını değiştirdi (everyone → nobody)
    │
    ▼
BroadcastDmPermissionJob.perform_later(user_id)  ← Request anında, response hızlı
    │
    ▼
[Background] Tüm 1-1 konuşma partner'larını yükle (tek sorgu)
    │
    ▼
[Background] Her partner'a WebSocket ile can_reply: false gönder
    │
    ▼
Frontend: conversation.can_reply = false → Input kapatılır
```

### 4.4 Çoklu Dil Kategori Sistemi
```json
// PostgreSQL JSONB — categories tablosu
{
  "name_translations": {
    "tr": "Teknoloji",
    "en": "Technology",
    "de": "Technologie"
  },
  "description_translations": {
    "tr": "Teknoloji ile ilgili paylaşımlar",
    "en": "Technology related posts"
  }
}
```

### 4.5 Atomic Rate Limiting
```ruby
# Race condition'sız rate limiting (tek atomik işlem)
cache_key = "msg_rate:#{current_user.id}:#{@conversation.id}"
count = Rails.cache.increment(cache_key, 1, expires_in: 1.minute)
render json: { error: 'rate_limited' }, status: 429 if count > MAX_MESSAGES_PER_MINUTE
```

---

## 5. Ölçeklendirme Notları

### Mevcut Durum
- Tek sunucu, PostgreSQL, Solid Queue/Cable
- Küçük-orta ölçek (1K-10K kullanıcı) için uygun
- Mesajlaşma modülü subdomain altında bağımsız deploy'a hazır (CORS + cookie domain ayarıyla)

### Ölçeklendirme Adımları
1. **10K+ kullanıcı**: Redis adapter'a geçiş (ActionCable + cache)
2. **50K+ kullanıcı**: Yatay ölçekleme (Puma cluster, PgBouncer)
3. **100K+ kullanıcı**: CDN (görseller), read replica (DB), Elasticsearch (arama)
4. **500K+ kullanıcı**: Microservice ayrımı (mesajlaşma, bildirim, feed)

### Monitörleme İhtiyacı
- APM (New Relic / Datadog) — sorgu performansı
- Error tracking (Sentry) — hata izleme
- Log aggregation (ELK / Loki) — log yönetimi
- Uptime monitoring — servis durumu

---

## 6. Kod Metrikleri

| Metrik | Backend | Frontend |
|--------|---------|----------|
| Modeller / Bileşenler | 39 model (36 + 3 engine) | 58+ bileşen |
| Controller / Sayfa | 31 controller (28 + 3 engine) + 9 admin | 17 kullanıcı + 18 admin sayfa |
| Endpoint | 106+ (95 + 11 engine) | 80+ API çağrısı |
| Service | 10 service | — |
| Job | 7 job (+1 base) | — |
| Serializer | 8 modül (7 + 1 engine) | — |
| Policy | 7 Pundit policy (6 + 1 engine) | — |
| Context | — | 5 context |
| Hook | — | 16 custom hook |
| Çeviri anahtarı | 5 dil | 500+ anahtar/dil |
| Veritabanı tablosu | 37+ (34 + 3 engine) | — |
| Migration | 69 | — |
| Rails Engine | 1 (nexus_entities) | — |

---

## 7. Geliştirme Ortamı

### Backend Kurulum
```bash
git clone <repo>
cd sosyal_medya
bundle install
rails db:create db:migrate db:seed
rails server  # localhost:3000
```

### Frontend Kurulum
```bash
git clone <repo>
cd sosyal-medya-frontend
npm install
npm run dev  # localhost:5173
```

### Gereksinimler
- Ruby 3.3+, Rails 8.1
- Node.js 20+, npm 10+
- PostgreSQL 16+

---

## 8. Doküman Dizini

| Dosya | İçerik |
|-------|--------|
| [technical-overview.md](technical-overview.md) | Genel mimari, endpoint envanteri, veritabanı şeması, frontend yapısı |
| [link-safety-system.md](link-safety-system.md) | 4 katmanlı link güvenliği: modeller, servisler, job'lar, admin API, frontend |
| [services-and-jobs.md](services-and-jobs.md) | Tüm servisler ve arka plan işleri: API, sabitler, akışlar |
| [about.md](about.md) | Proje tanıtımı |
| [infrastructure-budget.md](infrastructure-budget.md) | Altyapı maliyet analizi |
| [marketing-projection.md](marketing-projection.md) | Pazarlama projeksiyonu |
| [pitch-deck.md](pitch-deck.md) | Yatırımcı sunum notları |

---

*Bu doküman teknik değerlendirme için hazırlanmıştır. Detaylı inceleme için kaynak kod yatırımcı ve teknik ortak adaylarıyla paylaşılabilir.*
