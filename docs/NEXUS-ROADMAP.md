# NEXUS Yol Planı

> "Her Şeyin Bağlandığı Yer" — Sosyal medya + kimlik sistemi + zaman makinesi

## Mevcut Altyapı (Hazır)

| Modül | Durum |
|-------|-------|
| Kullanıcı sistemi (auth, profil, tercihler) | Tamamlandı |
| Gönderi paylaşma (metin, görsel, link preview) | Tamamlandı |
| Beğeni / yorum / repost | Tamamlandı |
| Takip sistemi (public/private) | Tamamlandı |
| Bildirimler (real-time WebSocket) | Tamamlandı |
| Arama (kullanıcı, gönderi, kategori, hashtag) | Tamamlandı |
| DM / mesajlaşma (1-1 ve grup) | Tamamlandı |
| Kategori sistemi (system + user-created) | Tamamlandı |
| Admin paneli | Tamamlandı |
| Link güvenliği (health check, moderation) | Tamamlandı |
| React frontend + Rails API + PostgreSQL | Tamamlandı |

---

## Faz 1 — Varlık Sistemi (Entity System)

**Hedef:** Sadece "kişi" değil; şirket, mekan, etkinlik, proje de birer profil sahibi olsun.

### Backend

#### Yeni Modeller

```
Entity (STI veya polymorphic)
├── entity_type: enum [person, company, place, event, project]
├── name, slug, description, avatar_url, cover_url
├── visibility: enum [public, followers, private]
├── owner_id → users (oluşturan kişi)
├── verified: boolean
├── metadata: jsonb (tip-bazlı esnek alanlar)
└── timestamps

EntityMembership
├── entity_id → entities
├── user_id → users
├── role: string (founder, employee, attendee, contributor, visitor...)
├── started_at, ended_at (zaman aralığı)
├── visibility: enum [public, selected, private]
└── timestamps

EntityConnection
├── source_entity_id → entities
├── target_entity_id → entities
├── connection_type: string (located_at, part_of, sponsored_by...)
├── metadata: jsonb
└── timestamps
```

#### API Endpoints

```
GET    /api/v1/entities                    # Liste (tip filtresi)
POST   /api/v1/entities                    # Oluştur
GET    /api/v1/entities/:slug              # Profil
PATCH  /api/v1/entities/:slug              # Güncelle
DELETE /api/v1/entities/:slug              # Sil

GET    /api/v1/entities/:slug/members      # Üyeler
POST   /api/v1/entities/:slug/members      # Üye ekle
DELETE /api/v1/entities/:slug/members/:id  # Üye çıkar

GET    /api/v1/entities/:slug/connections  # Bağlantılar
POST   /api/v1/entities/:slug/connections  # Bağlantı ekle

GET    /api/v1/entities/:slug/timeline     # Zaman çizelgesi (Faz 2)

GET    /api/v1/users/:id/entities          # Kullanıcının varlıkları
```

#### Migrationlar

```ruby
create_table :entities do |t|
  t.string   :entity_type, null: false          # person, company, place, event, project
  t.string   :name, null: false
  t.string   :slug, null: false
  t.text     :description
  t.string   :avatar_url
  t.string   :cover_url
  t.string   :visibility, default: 'public'
  t.references :owner, foreign_key: { to_table: :users }, null: false
  t.boolean  :verified, default: false
  t.jsonb    :metadata, default: {}              # esnek alanlar (adres, koordinat, tarih vb.)
  t.datetime :starts_at                          # etkinlik/proje başlangıç
  t.datetime :ends_at                            # etkinlik/proje bitiş
  t.timestamps
  t.index :slug, unique: true
  t.index :entity_type
  t.index :owner_id
end

create_table :entity_memberships do |t|
  t.references :entity, null: false, foreign_key: true
  t.references :user, null: false, foreign_key: true
  t.string  :role                                # founder, employee, attendee, contributor...
  t.date    :started_at
  t.date    :ended_at
  t.string  :visibility, default: 'public'       # public, selected, private
  t.jsonb   :metadata, default: {}
  t.timestamps
  t.index [:entity_id, :user_id], unique: true
end

create_table :entity_connections do |t|
  t.references :source_entity, null: false, foreign_key: { to_table: :entities }
  t.references :target_entity, null: false, foreign_key: { to_table: :entities }
  t.string  :connection_type                     # located_at, part_of, sponsored_by...
  t.jsonb   :metadata, default: {}
  t.timestamps
  t.index [:source_entity_id, :target_entity_id, :connection_type], unique: true, name: 'idx_entity_connections_unique'
end
```

### Frontend

- `EntityProfile` sayfası (tip-bazlı layout: company vs event vs place)
- `EntityCard` bileşeni (arama sonuçları, öneriler)
- `CreateEntityModal` (tip seçimi + form)
- `EntityMembersList` bileşeni
- `/entities/:slug` route
- `/entities?type=company` filtreleme

### Bağımlılıklar

- Yok — mevcut user sistemi üzerine inşa edilir.

---

## Faz 2 — Zaman Çizelgesi (Timeline)

**Hedef:** Her kullanıcı ve varlığın kronolojik hayat akışı.

### Backend

#### Yeni Modeller

```
TimelineEntry
├── user_id → users (sahibi)
├── entity_id → entities (opsiyonel, varlık timeline'ı için)
├── entry_type: enum [life_event, milestone, memory, note]
├── title, description
├── category: string (career, education, travel, family, health, achievement...)
├── happened_at: date (olayın tarihi)
├── end_date: date (opsiyonel, aralık gösterimi)
├── visibility: enum [public, followers, selected, private]
├── location: string
├── metadata: jsonb (ek veriler)
├── images: (has_many timeline_images)
├── linked_entity_id → entities (bağlantılı varlık)
├── linked_user_ids: integer[] (bağlantılı kişiler)
└── timestamps

TimelineImage
├── timeline_entry_id → timeline_entries
├── image_url: string
├── position: integer
└── timestamps
```

#### API Endpoints

```
GET    /api/v1/timeline                          # Kendi timeline'ım
GET    /api/v1/users/:id/timeline                # Başkasının timeline'ı
GET    /api/v1/entities/:slug/timeline           # Varlık timeline'ı
POST   /api/v1/timeline_entries                  # Kayıt ekle
PATCH  /api/v1/timeline_entries/:id              # Güncelle
DELETE /api/v1/timeline_entries/:id              # Sil

GET    /api/v1/timeline/on_this_day              # "Bu Gün Geçmişte"
GET    /api/v1/timeline/compare?from=2020&to=2025 # Zaman yolculuğu karşılaştırma
```

### Frontend

- `TimelinePage` — dikey kronolojik akış (yıl bazlı gruplu)
- `TimelineEntryCard` — her kayıt kartı (icon, tarih, başlık, açıklama, bağlantılar)
- `AddTimelineEntryModal` — kategori seçimi, tarih, açıklama, görsel, bağlantı
- `OnThisDay` widget — ana sayfa sidebar veya bildirim
- `TimeTravel` karşılaştırma görünümü (2020 vs 2025)
- Profil sayfasına "Timeline" tab'ı

### Bağımlılıklar

- Faz 1 (Entity sistemi — varlık bağlantıları için)

---

## Faz 3 — Kişisel Kartlar (Personal Cards)

**Hedef:** Sağlık, belgeler, finans, aile, eğitim, kariyer, seyahat, başarılar — her alan için ayrı kart.

### Backend

#### Yeni Modeller

```
PersonalCard
├── user_id → users
├── card_type: enum [health, documents, finance, family, education, career, travel, achievements]
├── title: string
├── data: jsonb (encrypted) — kart içeriği
├── visibility: enum [public, selected, private]
├── icon: string
├── sort_order: integer
└── timestamps

CardShare
├── personal_card_id → personal_cards
├── shared_with_user_id → users
├── permission: enum [view, edit]
├── expires_at: datetime (opsiyonel)
└── timestamps
```

#### Tip-Bazlı Data Şemaları (jsonb içinde)

```json
// health
{ "blood_type": "A+", "allergies": ["pollen"], "medications": [...], "emergency_contact": "..." }

// documents
{ "items": [{ "type": "passport", "number": "U1234", "expires_at": "2028-01-01", "country": "TR" }] }

// education
{ "items": [{ "school": "...", "degree": "...", "field": "...", "start": 2016, "end": 2020, "gpa": 3.5 }] }

// career
{ "items": [{ "company": "...", "title": "...", "start": "2020-01", "end": null, "entity_id": 42 }] }
```

#### Kritik: Şifreleme

- `data` alanı `ActiveRecord::Encryption` ile şifrelenmeli (Rails 8 built-in)
- Hassas kartlar (health, documents, finance) sadece sahip tarafından master password ile decrypt edilir

#### API Endpoints

```
GET    /api/v1/cards                             # Kendi kartlarım
GET    /api/v1/users/:id/cards                   # Paylaşılan kartlar
POST   /api/v1/cards                             # Kart oluştur
PATCH  /api/v1/cards/:id                         # Güncelle
DELETE /api/v1/cards/:id                         # Sil

POST   /api/v1/cards/:id/share                   # Kart paylaş
DELETE /api/v1/cards/:id/share/:user_id          # Paylaşımı kaldır
```

### Frontend

- `CardsPage` — kart grid'i (tip bazlı icon/renk)
- `CardDetailModal` — kart içeriği görüntüleme/düzenleme
- `ShareCardModal` — kullanıcı seçimi + izin ayarı
- Profil sayfasına "Cards" tab'ı (sadece public kartlar görünür)

### Bağımlılıklar

- Faz 1 (Entity bağlantıları — kariyer kartında şirket entity'si ile link)

---

## Faz 4 — Gelişmiş Gizlilik Katmanları

**Hedef:** Her içerik parçası için 3 seviyeli görünürlük: herkese açık, seçili kişiler, sadece ben.

### Backend

#### Değişiklikler

```
# Mevcut visibility enum genişletilir:
# public → herkese açık
# followers → takipçiler
# selected → seçili kişiler (yeni)
# private → sadece ben

VisibilityGroup
├── user_id → users
├── name: string ("Aile", "İş Arkadaşları", "Yakın Dostlar")
├── color: string
└── timestamps

VisibilityGroupMember
├── visibility_group_id → visibility_groups
├── member_user_id → users
└── timestamps
```

- Timeline entries, personal cards, entity memberships üzerindeki `visibility` alanı `selected` değerini destekler
- `selected` seçildiğinde `visibility_group_ids` array'i ile hangi gruplara açık olduğu belirlenir

### Frontend

- `VisibilityGroupManager` — grup oluştur/düzenle, üye ekle
- `VisibilityPicker` bileşeni — her içerik oluşturmada kullanılır
- Ayarlar sayfasına "Gizlilik Grupları" bölümü

### Bağımlılıklar

- Faz 2 ve 3 (timeline + cards visibility desteği)

---

## Faz 5 — Akıllı Hatırlatıcılar & "Bu Gün Geçmişte"

**Hedef:** Proaktif bildirimler — belge süreleri, doğum günleri, yıldönümleri, geçmiş anılar.

### Backend

#### Yeni Modeller

```
Reminder
├── user_id → users
├── title: string
├── reminder_type: enum [document_expiry, birthday, anniversary, custom]
├── remind_at: datetime
├── repeat: enum [none, yearly, monthly]
├── source_type + source_id (polymorphic — card, timeline_entry, entity)
├── notified: boolean
└── timestamps
```

#### Background Jobs

```
OnThisDayJob          # Her gün sabah çalışır, geçmiş anıları bildirim olarak gönderir
ReminderCheckJob      # Her saat çalışır, yaklaşan hatırlatıcıları kontrol eder
DocumentExpiryJob     # Haftalık — belge kartlarını tarar, yaklaşan süreleri bildirir
```

### Frontend

- `OnThisDayFeed` — ana sayfa widget'ı ("3 yıl önce bugün...")
- `RemindersPage` — hatırlatıcı listesi + oluşturma
- Push notification desteği (service worker)

### Bağımlılıklar

- Faz 2 (timeline — geçmiş anılar)
- Faz 3 (cards — belge süreleri)

---

## Faz 6 — Gamification (Rozetler, Profil Tamamlama, Streak)

**Hedef:** Kullanıcı bağlılığını artır — rozetler, profil tamamlama yüzdesi, streak.

### Backend

#### Yeni Modeller

```
Badge
├── slug, name, description, icon_url
├── category: enum [social, travel, content, streak, special]
├── criteria: jsonb (kazanma koşulları)
└── timestamps

UserBadge
├── user_id → users
├── badge_id → badges
├── earned_at: datetime
└── timestamps

UserStreak
├── user_id → users
├── current_streak: integer
├── longest_streak: integer
├── last_activity_date: date
└── timestamps
```

#### Profil Tamamlama Hesaplama

```ruby
# ProfileCompletion concern
# Kişisel bilgiler (%20), kariyer (%15), eğitim (%15),
# avatar (%10), bio (%10), timeline 5+ kayıt (%15),
# 1+ kart (%10), 10+ bağlantı (%5)
```

### Frontend

- `BadgesGrid` — profil sayfasında rozet vitrini
- `ProfileCompletionBar` — sidebar widget (%65 tamamlandı)
- `StreakIndicator` — navbar'da streak göstergesi
- `BadgeDetailModal` — kazanma koşulları + ilerleme

### Bağımlılıklar

- Faz 2 ve 3 (timeline kayıt sayısı, kart sayısı badge kriterlerinde)

---

## Faz 7 — Dijital Kartvizit & Yıllık Özet

**Hedef:** Kişisel link, QR kod, Spotify Wrapped benzeri yıllık rapor.

### Backend

```
# Kişisel link zaten mevcut: /:username
# QR kod: rqrcode gem ile dinamik üretim

GET /api/v1/users/:id/qr_code              # QR kod (SVG/PNG)
GET /api/v1/users/:id/annual_summary/:year  # Yıllık özet
```

#### Yıllık Özet Hesaplama

```ruby
AnnualSummaryJob  # Her Ocak 1'de çalışır
# - Gezilen şehir sayısı (timeline entries, category: travel)
# - Yeni bağlantı sayısı (followship count)
# - Timeline kayıt sayısı
# - Tamamlanan proje sayısı (entity_type: project)
# - En çok etkileşim alan gönderi
# - Yeni kazanılan rozetler
```

### Frontend

- `DigitalCard` sayfası — minimal profil görünümü + QR
- `AnnualSummary` sayfası — animasyonlu, paylaşılabilir

### Bağımlılıklar

- Faz 1-6 tamamlanmış olmalı (veri zenginliği için)

---

## Faz 8 — PWA & Mobil

**Hedef:** Progressive Web App — offline destek, push notification, ana ekrana ekleme.

### Teknik

- Service Worker (Workbox)
- Web Push API (vapid keys)
- `manifest.json` (icon, theme, display: standalone)
- Offline-first cache stratejisi (timeline, kartlar)
- Responsive layout iyileştirmeleri (mevcut Tailwind altyapısı var)

### Bağımlılıklar

- Faz 5 (push notifications altyapısı)

---

## Faz Özet Tablosu

| Faz | Modül | Yeni Tablo | Yeni Endpoint | Bağımlılık |
|-----|-------|-----------|---------------|------------|
| 1 | Varlık Sistemi | 3 | ~10 | - |
| 2 | Zaman Çizelgesi | 2 | ~8 | Faz 1 |
| 3 | Kişisel Kartlar | 2 | ~7 | Faz 1 |
| 4 | Gizlilik Katmanları | 2 | ~4 | Faz 2, 3 |
| 5 | Hatırlatıcılar | 1 + 3 job | ~5 | Faz 2, 3 |
| 6 | Gamification | 3 | ~4 | Faz 2, 3 |
| 7 | Kartvizit & Yıllık Özet | - | ~3 | Faz 1-6 |
| 8 | PWA & Mobil | - | - | Faz 5 |

**Toplam:** ~13 yeni tablo, ~41 yeni endpoint, 3+ background job

---

## Teknik Kararlar

### Veritabanı Stratejisi
- **jsonb metadata:** Varlık tipleri arasındaki esnek fark için (şirket: adres, sektör / etkinlik: tarih, bilet). Ayrı tablo yerine jsonb + GIN index.
- **Şifreleme:** `ActiveRecord::Encryption` (Rails 8 native) — personal cards data alanı.
- **STI vs Polymorphic:** Entity tablosu tek tablo + `entity_type` enum. STI yerine enum tercih — tüm tipler aynı sütun yapısını paylaşır, tip-spesifik farklar `metadata` jsonb'de.

### Frontend Mimari
- Yeni modüller için `src/services/` altında ayrı API dosyaları (mevcut modüler yapı korunur)
- Entity sayfaları: `src/pages/Entity/` dizini
- Timeline: `src/pages/Timeline/` dizini
- Cards: `src/pages/Cards/` dizini
- Ortak bileşenler: `src/components/Entity/`, `src/components/Timeline/`, `src/components/Cards/`

### Güvenlik Öncelikleri
- Kişisel kartlar end-to-end encrypted (client-side key derivation + server-side envelope)
- Visibility grupları sunucu tarafında enforce edilir (policy layer)
- Entity sahiplik/yetki sistemi Pundit policy ile
- Rate limiting tüm yeni endpointlerde

---

## Önerilen Başlangıç Sırası

```
Faz 1 (Varlık Sistemi) ──→ Faz 2 (Timeline) ──→ Faz 3 (Kartlar)
                                    │                    │
                                    ▼                    ▼
                              Faz 4 (Gizlilik)    Faz 5 (Hatırlatıcılar)
                                    │                    │
                                    ▼                    ▼
                              Faz 6 (Gamification) ──→ Faz 7 (Özet & Kartvizit)
                                                         │
                                                         ▼
                                                    Faz 8 (PWA)
```

Her faz kendi başına deploy edilebilir ve kullanıcıya değer sunar. Faz 1 tamamlanınca kullanıcılar şirket/mekan/etkinlik/proje profilleri oluşturabilir — bu tek başına büyük bir değer.
