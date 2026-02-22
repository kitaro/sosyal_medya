# Sosyal Medya Platformu — Pitch Deck

> Teknik Ortak / Kuluçka Sunumu

---

## 1. Problem

Mevcut sosyal medya platformları:

- **Sınırlı ekosistem**: Geliştirici dostu değil, API erişimi kısıtlı veya ücretli
- **Gizlilik sorunları**: Kullanıcı verileri reklam şirketlerine satılıyor
- **Algoritma şeffafsızlığı**: İçerik gösterimi manipüle ediliyor, kullanıcı kontrol edemiyor
- **Yerelleştirme eksikliği**: Türkçe ve bölgesel dil desteği yetersiz
- **Monolitik yapı**: Yeni özellik eklemek aylar alıyor

---

## 2. Çözüm

**Modüler, gizlilik odaklı, ölçeklenebilir bir sosyal medya platformu.**

Kullanıcıya kontrol veren, geliştiriciye esneklik sunan, gerçek zamanlı bir sosyal ağ.

### Temel Farklar

| Özellik | Mevcut Platformlar | Bizim Platform |
|---------|-------------------|----------------|
| İçerik görünürlüğü | Platform belirler | Kullanıcı seçer (herkese açık / takipçi / özel) |
| DM izinleri | Herkes yazabilir | Herkes / takipçilerim / kimse |
| Yazma göstergesi | Zorunlu | Kullanıcı açıp kapatar |
| Okundu bilgisi | Zorunlu | Kullanıcı açıp kapatar |
| Çoklu dil | Sınırlı | Doğal çoklu dil (TR, EN, DE, ES, FR) |
| Kategori sistemi | Platform tanımlı | Kullanıcı kendi kategorisini oluşturur |
| Veri gizliliği | Reklam odaklı | Kullanıcı verisi satılmaz |

---

## 3. Ürün — Ana Özellikler

### Sosyal Ağ Temeli
- Post oluşturma (metin + 4 görsel, görünürlük seçimi)
- Beğeni, yorum, repost (alıntılı paylaşım)
- Yer imi koleksiyonları
- Takip sistemi (açık/kapalı hesap desteği, takip isteği onayı)
- Bildirim sistemi (10 farklı bildirim türü)

### Keşif ve Arama
- Akıllı keşfet algoritması (engagement score + zaman bonusu + çeşitlilik)
- Gelişmiş arama (kullanıcı, post, kategori — tarih/popülerlik filtreleri)
- Trend içerikler ve kullanıcılar

### Mesajlaşma (DM)
- 1-1 ve grup mesajlaşma
- WebSocket ile anlık mesaj iletimi
- Görsel mesaj, emoji reaksiyon
- Yazma göstergesi ve okundu bilgisi (kullanıcı kontrollü)
- DM izin sistemi (herkes / takipçilerim / kimse)

### Kişiselleştirme
- Koyu/açık tema (sistem tercihine uyum)
- 5 dil desteği (TR, EN, DE, ES, FR)
- Detaylı gizlilik kontrolleri
- Kullanıcı tanımlı kategoriler (renk, ikon, açıklama)

### Yönetim Paneli
- Kullanıcı yönetimi (askıya alma, etkinleştirme, silme)
- İçerik moderasyonu
- Platform istatistikleri ve büyüme metrikleri
- Kategori yönetimi

---

## 4. Teknik Altyapı

### Mimari

```
┌─────────────────────┐     ┌──────────────────────┐
│  React / TypeScript  │────▶│   Rails 8.1 API      │
│  Vite + Tailwind     │     │   PostgreSQL          │
│  ActionCable Client  │◀───▶│   ActionCable WS      │
│  i18n (TR/EN)        │     │   Active Storage      │
│  Context API         │     │   Solid Queue (Jobs)  │
└─────────────────────┘     │   Pundit (Auth)       │
                             └──────────────────────┘
```

### Backend (Ruby on Rails 8.1)
- **API-only** mimari — session tabanlı auth
- **PostgreSQL** — JSONB çoklu dil desteği, gelişmiş indeksleme
- **ActionCable** (WebSocket) — Solid Cable (prod) / Async (dev)
- **Active Storage** — Bulut dosya depolama
- **Solid Queue** — Arka plan işleri (DM izin broadcast vb.)
- **Pundit** — Policy tabanlı yetkilendirme
- **23 model**, **60+ endpoint**, **6 serializer modülü**

### Frontend (React + TypeScript)
- **Vite** — Hızlı geliştirme ve derleme
- **Tailwind CSS 4** — Utility-first, koyu tema desteği
- **Lazy loading** — Sayfa bazlı kod bölme (React.lazy + Suspense)
- **5 Context** — Auth, Theme, Notification, DM, CreatePost
- **İstemci tarafı görsel sıkıştırma** — Canvas API ile upload öncesi optimize
- **12 sayfa**, **24+ bileşen**, **50+ API entegrasyonu**

### Performans Optimizasyonları
- N+1 sorgu önleme (includes/preload stratejileri)
- Counter cache (beğeni, yorum, repost, takipçi)
- Toplu sorgu (feed'de liked/bookmarked/reposted tek sorguda)
- Hafif polling endpoint (tam sayfa yerine sadece yeni mesajlar)
- Arka plan işleri (ağır broadcast işlemleri request thread'i bloklamaz)
- 5 dakikalık TTL cache (sayfalama verileri)

### Güvenlik
- bcrypt şifre hash'leme
- Token hash'leme (email doğrulama, şifre sıfırlama)
- Coğrafi konum takibi (şüpheli giriş algılama)
- IP adresi loglama (denetim izi)
- Oran sınırlama (cooldown'lar)
- Kullanıcı numaralandırma koruması
- Active Storage ile güvenli dosya yükleme
- SQL injection koruması (parametrize sorgular)

---

## 5. Veritabanı Şeması (Özet)

| Alan | Tablolar |
|------|----------|
| **Kullanıcı** | users, user_profiles, user_preferences, user_stats, user_tokens, user_login_logs, username_histories |
| **İçerik** | posts, post_images, post_media, post_categories, post_events, comments |
| **Etkileşim** | likes, reposts, bookmarks, followships |
| **Kategori** | categories (JSONB çoklu dil) |
| **Bildirim** | notifications (polimorfik) |
| **Mesajlaşma** | conversations, conversation_participants, messages, message_images, message_reactions |
| **Depolama** | active_storage_blobs, active_storage_attachments |

**Toplam: 23+ tablo, kapsamlı indeksleme, unique constraint'ler**

---

## 6. İş Modeli Potansiyeli

### Gelir Kanalları (Planlanan)
- **Freemium**: Temel özellikler ücretsiz, premium özellikler abonelikle
- **İşletme hesapları**: Analitik dashboard, toplu mesajlaşma, API erişimi
- **Doğrulanmış hesap**: Mavi tik programı
- **Marketplace**: Dijital ürün/hizmet satışı (ileride)
- **Reklamsız deneyim**: Premium abonelikle reklam kaldırma

### Büyüme Stratejisi
1. **Faz 1**: Niş topluluk — teknoloji/yazılım geliştiricileri (mevcut)
2. **Faz 2**: Topluluk genişletme — sanatçılar, eğitimciler, içerik üreticileri
3. **Faz 3**: Açık API — Üçüncü taraf uygulama ekosistemi
4. **Faz 4**: Federe yapı — Mastodon/ActivityPub uyumluluğu (opsiyonel)

---

## 7. Mevcut Durum

### Tamamlanan
- Tam fonksiyonel sosyal medya platformu (backend + frontend)
- Gerçek zamanlı mesajlaşma sistemi (WebSocket + polling fallback)
- Kapsamlı kullanıcı yönetimi ve gizlilik kontrolleri
- Çoklu dil altyapısı (5 dil)
- Yönetim paneli
- Mobil uyumlu responsive tasarım
- Koyu/açık tema

### Yol Haritası
- [ ] Push notification entegrasyonu (FCM/APNs)
- [ ] Mobil uygulama (React Native / Expo)
- [ ] Hikaye (Story) özelliği
- [ ] Canlı yayın (Live streaming)
- [ ] Açık API ve geliştirici portalı
- [ ] E2E şifreleme (mesajlaşma)
- [ ] Ödeme entegrasyonu (premium abonelik)
- [ ] ActivityPub/Mastodon uyumluluğu

---

## 8. Ekip ve İhtiyaçlar

### Mevcut
- Full-stack geliştirici (Rails + React/TypeScript)
- Tüm altyapı tek kişi tarafından geliştirildi

### Aranan
- **Teknik ortak / kuluçka desteği**: Ölçeklendirme, altyapı, mentörlük
- **UI/UX tasarımcı**: Kullanıcı deneyimi iyileştirme
- **Mobil geliştirici**: React Native / Flutter ile mobil uygulama
- **DevOps**: CI/CD, Kubernetes, izleme altyapısı
- **Pazarlama**: Topluluk oluşturma, kullanıcı kazanımı

---

## 9. Demo

**Backend**: Rails 8.1 API — `http://localhost:3000`
**Frontend**: React SPA — `http://localhost:5173`

### Öne Çıkan Akışlar
1. Kayıt → Email doğrulama → Giriş
2. Post oluştur (görsel + kategori + görünürlük)
3. Keşfet sayfasından trend içerikleri gör
4. Kullanıcıyı takip et → Bildirim al
5. DM gönder → Anlık mesaj al (WebSocket)
6. Grup sohbeti oluştur → Emoji reaksiyon ekle
7. Gizlilik ayarlarını değiştir → Anlık etki gör
8. Koyu tema → Dil değiştir → Ayarlar senkronu

---

## 10. İletişim

**Proje**: Sosyal Medya Platformu
**Teknoloji**: Ruby on Rails 8.1 + React 18 + TypeScript + PostgreSQL
**Durum**: MVP tamamlandı, kullanıma hazır
**Kaynak kod**: Yatırımcı ve teknik ortak adaylarına inceleme için açıktır

---

*Bu doküman teknik ortak ve kuluçka programı değerlendirmesi için hazırlanmıştır.*
