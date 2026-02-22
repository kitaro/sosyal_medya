# Sosyal Medya Platformu — Teknik Tanıtım Dokümanı

> Detaylı teknik mimari, özellik envanteri ve mühendislik kararları

---

## 1. Proje Özeti

Tam fonksiyonel bir sosyal medya platformu. Kullanıcı yönetimi, içerik paylaşımı, gerçek zamanlı mesajlaşma, bildirim sistemi, arama/keşif ve yönetim paneli dahil olmak üzere modern bir sosyal ağ platformunun tüm temel bileşenlerini içerir.

**Teknoloji Kararları:**

| Katman | Teknoloji | Neden |
|--------|-----------|-------|
| Backend | Ruby on Rails 8.1 (API-only) | Hızlı geliştirme, convention over configuration, ActiveRecord ORM |
| Veritabanı | PostgreSQL | JSONB desteği (çoklu dil), gelişmiş indeksleme, DISTINCT ON |
| Gerçek zamanlı | ActionCable (WebSocket) | Rails native, Solid Cable ile DB-backed (prod) |
| Arka plan işleri | Solid Queue | Redis gerektirmez, DB-backed, Rails 8 standart |
| Dosya depolama | Active Storage | Rails native, S3/GCS/Azure uyumlu |
| Frontend | React 18 + TypeScript | Tip güvenliği, component tabanlı mimari |
| Derleme | Vite 6 | HMR, hızlı derleme, ESM native |
| Stil | Tailwind CSS 4 | Utility-first, koyu tema, responsive |
| Durum yönetimi | React Context API | Lightweight, Redux gerektirmez |
| i18n | i18next + react-i18next | Dinamik dil değişimi, 389 çeviri anahtarı |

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
│   └── api/v1/        # 15 controller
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
│       └── admin/     # 3 admin controller
├── models/            # 23 model
├── policies/          # 6 Pundit policy
├── serializers/       # 6 serializer modülü
├── services/          # Service nesneleri
└── jobs/              # Arka plan işleri
```

### 2.2 Endpoint Envanteri (60+)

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
| POST | /posts | Post oluştur (4 görsel, kategori, görünürlük) |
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

#### Mesajlaşma (9 endpoint)
| Metot | Yol | İşlev |
|-------|-----|-------|
| GET | /conversations | Konuşma listesi (son mesaj + okunmamış) |
| POST | /conversations | Yeni konuşma (1-1 idempotent, grup her zaman yeni) |
| GET | /conversations/:id | Konuşma detayı + mesajlar (paginated) |
| DELETE | /conversations/:id | Gruptan ayrıl / 1-1 sil |
| POST | /conversations/:id/read | Okundu işaretle (opsiyonel broadcast) |
| GET | /conversations/:id/new_messages | Hafif polling (since parametresi) |
| GET | /conversations/unread_count | Toplam okunmamış sayısı |
| POST | /conversations/:id/messages | Mesaj gönder (metin/görsel, DM izin kontrolü) |
| POST/DELETE | /messages/:id/reactions | Emoji reaksiyon ekle/kaldır |

#### Keşif ve Arama (7 endpoint)
| Metot | Yol | İşlev |
|-------|-----|-------|
| GET | /search | Birleşik arama (kullanıcı + post + kategori) |
| GET | /search/users | Detaylı kullanıcı araması (sıralama: ilgili/takipçi) |
| GET | /search/posts | Detaylı post araması (tarih/kategori filtre) |
| GET | /search/categories | Kategori araması (sistem/kullanıcı filtre) |
| GET | /trending/posts | Trend postlar (7 gün, engagement score) |
| GET | /trending/users | Popüler kullanıcılar |
| GET | /trending/categories | Trend kategoriler |

#### Ayarlar ve Bildirimler (6 endpoint)
| Metot | Yol | İşlev |
|-------|-----|-------|
| GET | /preferences | Kullanıcı tercihleri |
| PATCH | /preferences | Tercih güncelle (DM değişikliğinde background job) |
| GET | /notifications | Bildirim listesi (10 tür) |
| POST | /notifications/:id/read | Bildirimi okundu işaretle |
| POST | /notifications/read_all | Tümünü okundu işaretle |
| GET | /notifications/unread_count | Okunmamış sayısı |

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

#### İçerik Alanı (7 tablo)

**posts**: Ana içerik
- `content` (max 5000 karakter), `short_code` (8 karakter unique)
- `visibility` (public/followers/private), `is_edited`, `deleted_at` (soft delete)
- `primary_category_id`, counter cache'ler

**post_images**: Görsel ekler (max 4/post)
**post_media**: Genel medya (video, ses vb. için hazır)
**post_categories**: Çoklu kategori ilişkisi
**post_events**: Analitik event'ler (view, read, impression, scroll_past)
**comments**: Yorumlar
**categories**: Sistem + kullanıcı kategorileri (JSONB çoklu dil: `name_translations`, `description_translations`)

#### Etkileşim Alanı (4 tablo)

**likes**: Beğeniler (unique: user + post)
**reposts**: Repost/alıntılar (unique: user + original_post)
**bookmarks**: Yer imleri (koleksiyon + not desteği)
**followships**: Takip ilişkileri (status: pending/accepted)

#### Mesajlaşma Alanı (5 tablo)

**conversations**: Konuşma thread'leri (`is_group`, `group_name`, `last_message_at`)
**conversation_participants**: Katılım kaydı (`last_read_at`, `left_at`, `muted`)
**messages**: Mesajlar (`message_type`: text/image/system)
**message_images**: Mesaj görselleri (max 4/mesaj)
**message_reactions**: Emoji reaksiyonlar (unique: message + user + emoji)

### 2.4 Gerçek Zamanlı Mimari (ActionCable)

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
    │                             ├─ UserNotificationChannel ▶│ { type: 'new_dm' }
    │                             │                           │
    │                             │  [Polling Fallback]       │
    │                             │◀── GET /new_messages?since=│
    │                             │     (her 5 saniye)        │
```

**Kanallar:**
- `ConversationChannel`: Mesaj, typing, read, reaction event'leri
- `UserNotificationChannel`: new_dm, dm_permission_changed event'leri

**Yedek mekanizma:** WebSocket bağlantısı kurulamazsa 5 saniyelik hafif polling devreye girer. `new_messages?since=<timestamp>` endpoint'i sadece yeni mesajları döndürür (tam sayfa yüklemez).

### 2.5 Güvenlik Mimarisi

```
HTTP İsteği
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

**Ek güvenlik katmanları:**
- Token hash'leme (bcrypt ile saklanır, plain text DB'de tutulmaz)
- Coğrafi konum takibi (farklı ülkeden token kullanımı → şüpheli uyarı)
- Rate limiting (email gönderim: 5 dk cooldown, şifre sıfırlama: 24 saat)
- Kullanıcı numaralandırma koruması (geçersiz email'de aynı yanıt)
- Kullanıcı adı rezervasyonu (değişiklik sonrası 90 gün)
- Active Storage URL doğrulaması (harici URL engelleme)

### 2.6 Performans Optimizasyonları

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
| Race condition | `rescue ActiveRecord::RecordNotUnique` (reaksiyon duplicate) |

---

## 3. Frontend Mimarisi

### 3.1 Sayfa Yapısı (12 Sayfa)

| Sayfa | Yol | Özellikler |
|-------|-----|------------|
| Feed | `/` | Takip edilen kullanıcıların postları, sonsuz kaydırma |
| Keşfet | `/feed/discover` | Trend içerikler, engagement score sıralaması |
| Post Detay | `/:username/posts/:shortCode` | Yorum thread'i, paylaşım, düzenleme |
| Repost Detay | `/:username/repost/:repostId` | Alıntı görünümü |
| Profil | `/:username` | 9 sekmeli profil (postlar, repostlar, kategoriler, takipçiler...) |
| Arama | `/search` | 4 sekmeli arama (tümü, kullanıcı, post, kategori) |
| Kategori | `/category/:slug` | Kategori postları |
| Ayarlar | `/settings` | Dil, tema, gizlilik, bildirim, mesajlaşma ayarları |
| Mesajlar | `/messages` | Konuşma listesi |
| Konuşma | `/messages/:conversationId` | Mesaj thread'i, görsel, reaksiyon |
| Bildirimler | `/notifications` | 10 türde bildirim |
| Giriş/Kayıt | `/login`, `/register` | Doğrulama akışı |

### 3.2 Context Mimarisi

```
<ErrorBoundary>
  <AuthProvider>         ← Oturum durumu, login/logout
    <ThemeProvider>       ← Koyu/açık tema, sistem tercihi
      <NotificationProvider>  ← Bildirim sayısı, polling
        <DMProvider>          ← DM sayısı, WebSocket, izin değişiklikleri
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

### 3.3 Öne Çıkan Teknik Kararlar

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

### 3.4 Responsive Tasarım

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

---

## 5. Ölçeklendirme Notları

### Mevcut Durum
- Tek sunucu, PostgreSQL, Solid Queue/Cable
- Küçük-orta ölçek (1K-10K kullanıcı) için uygun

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
| Modeller / Bileşenler | 23 model | 24+ bileşen |
| Controller / Sayfa | 15 controller | 12 sayfa |
| Endpoint | 60+ | 50+ API çağrısı |
| Serializer | 6 modül | — |
| Policy | 6 Pundit policy | — |
| Context | — | 5 context |
| Hook | — | 3 custom hook |
| Çeviri anahtarı | 5 dil | 389 anahtar/dil |
| Veritabanı tablosu | 23+ | — |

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

*Bu doküman teknik değerlendirme için hazırlanmıştır. Detaylı inceleme için kaynak kod yatırımcı ve teknik ortak adaylarıyla paylaşılabilir.*
