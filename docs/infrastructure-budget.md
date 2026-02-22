# Altyapı Bütçesi — Donanım, Yazılım ve Servis Maliyetleri

> Sosyal Medya Platformu — İnşa ve İşletme Bütçesi

---

## 1. Yazılım Lisansları

### 1.1 Çekirdek Teknoloji Yığını (Lisans Maliyeti: $0)

| Bileşen | Teknoloji | Lisans | Maliyet |
|---------|-----------|--------|---------|
| Backend Framework | Ruby on Rails 8.1 | MIT | $0 |
| Programlama Dili | Ruby 3.3 | BSD | $0 |
| Veritabanı | PostgreSQL 16 | PostgreSQL License | $0 |
| Frontend Framework | React 18 | MIT | $0 |
| Derleme Aracı | Vite 6 | MIT | $0 |
| Tip Sistemi | TypeScript 5.9 | Apache 2.0 | $0 |
| CSS Framework | Tailwind CSS 4 | MIT | $0 |
| WebSocket | ActionCable (Rails native) | MIT | $0 |
| Arka Plan İşleri | Solid Queue | MIT | $0 |
| Yetkilendirme | Pundit | MIT | $0 |
| Şifreleme | bcrypt | MIT | $0 |
| Çoklu Dil | i18next | MIT | $0 |
| HTTP İstemci | Axios | MIT | $0 |
| İkon Kütüphanesi | Lucide React | ISC | $0 |

**Toplam yazılım lisans maliyeti: $0** — Kullanılan tüm çekirdek teknolojiler lisans ücreti gerektirmez.

### 1.2 Ücretli Servisler (Gerekli)

| Servis | Amaç | Sağlayıcı Seçenekleri | Başlangıç | Büyüme |
|--------|-------|----------------------|-----------|--------|
| Email Gönderimi | Doğrulama, şifre sıfırlama, bildirim | Resend / Postmark / SendGrid | $0 (free tier) | ~$20/ay |
| Dosya Depolama | Kullanıcı görselleri, avatarlar | AWS S3 / Cloudflare R2 / Hetzner | ~$5/ay | ~$25-50/ay |
| CDN | Statik dosya ve görsel dağıtımı | Cloudflare (free) / BunnyCDN | $0 | ~$10/ay |
| Domain + SSL | Alan adı ve HTTPS | Cloudflare (SSL free) + Registrar | ~$15/yıl | ~$15/yıl |
| Hata İzleme | Canlı hata takibi | Sentry | $0 (free tier) | $26/ay |
| Uptime İzleme | Servis durumu kontrolü | UptimeRobot / BetterStack | $0 (free tier) | $0 |

---

## 2. Sunucu Altyapısı — Faz Bazlı

### Faz 1: MVP / Demo (0-1.000 kullanıcı)

**Hedef:** Çalışan demo, kuluçka başvurusu, ilk kullanıcılar

| Bileşen | Spesifikasyon | Sağlayıcı | Aylık Maliyet |
|---------|--------------|-----------|---------------|
| Uygulama Sunucusu | 2 vCPU, 4 GB RAM, 80 GB SSD | Hetzner CX32 / DigitalOcean | ~€8 / ~$12 |
| Veritabanı | Aynı sunucu üzerinde PostgreSQL | (dahil) | $0 |
| Redis | Aynı sunucu üzerinde (ActionCable + cache) | (dahil) | $0 |
| Dosya Depolama | Cloudflare R2 (10 GB free) | Cloudflare | $0 |
| CDN | Cloudflare Free | Cloudflare | $0 |
| Email | Resend (3.000 email/ay free) | Resend | $0 |
| Domain | .com alan adı | Namecheap / Cloudflare | ~$12/yıl |
| SSL | Cloudflare / Let's Encrypt | — | $0 |

**Faz 1 Toplam: ~€8-15/ay (~$12-20/ay)**

> Not: Hetzner Avrupa'nın en uygun fiyatlı ve güvenilir sağlayıcısıdır. Aynı spesifikasyon AWS'de ~$50-80/ay tutar.

---

### Faz 2: Erken Büyüme (1.000-10.000 kullanıcı)

**Hedef:** İlk topluluk, organik büyüme, ürün-pazar uyumu

| Bileşen | Spesifikasyon | Sağlayıcı | Aylık Maliyet |
|---------|--------------|-----------|---------------|
| Uygulama Sunucusu | 4 vCPU, 8 GB RAM, 160 GB SSD | Hetzner CX42 / DigitalOcean | ~€16 / ~$25 |
| Veritabanı (ayrı) | 2 vCPU, 4 GB RAM, PostgreSQL managed | Hetzner / DigitalOcean Managed DB | ~€15 / ~$25 |
| Redis (ayrı) | 1 GB managed Redis | Upstash (pay-per-use) / Railway | ~$5-10 |
| Dosya Depolama | Cloudflare R2 (~50 GB) | Cloudflare | ~$5 |
| CDN | Cloudflare Pro (gelişmiş cache) | Cloudflare | $25 |
| Email | Resend Pro (50K email/ay) | Resend | $20 |
| Hata İzleme | Sentry Team | Sentry | $26 |
| İzleme (APM) | Grafana Cloud Free | Grafana | $0 |
| Yedekleme | Günlük DB backup | Sağlayıcı dahili | $0-5 |

**Faz 2 Toplam: ~€80-120/ay (~$100-150/ay)**

---

### Faz 3: Ölçekleme (10.000-50.000 kullanıcı)

**Hedef:** Gelir elde etme, premium abonelik, işletme hesapları

| Bileşen | Spesifikasyon | Sağlayıcı | Aylık Maliyet |
|---------|--------------|-----------|---------------|
| Uygulama Sunucusu (x2) | 4 vCPU, 16 GB RAM (load balanced) | Hetzner / DigitalOcean | ~$80 |
| Yük Dengeleyici | HTTP/WS load balancer | Hetzner LB / DigitalOcean LB | ~$10-15 |
| Veritabanı (Primary) | 4 vCPU, 8 GB RAM, managed | DigitalOcean / Hetzner | ~$60 |
| Veritabanı (Read Replica) | 2 vCPU, 4 GB RAM | DigitalOcean | ~$30 |
| Redis (Cluster) | 2 GB, high availability | Upstash / Redis Cloud | ~$25 |
| Dosya Depolama | Cloudflare R2 (~500 GB) | Cloudflare | ~$25 |
| CDN | Cloudflare Pro | Cloudflare | $25 |
| Arama Motoru | Elasticsearch / Meilisearch | Self-hosted / Meilisearch Cloud | ~$30-50 |
| Email | Resend Business | Resend | $40 |
| Hata İzleme | Sentry Business | Sentry | $80 |
| APM | Datadog / New Relic | — | ~$50-100 |
| Yedekleme | Günlük + saatlik, off-site | — | ~$15 |

**Faz 3 Toplam: ~$450-600/ay**

---

### Faz 4: Olgunluk (50.000+ kullanıcı)

**Hedef:** Sürdürülebilir gelir, tam ekip, genişleme

| Bileşen | Aylık Maliyet Aralığı |
|---------|----------------------|
| Uygulama sunucuları (3-5 instance, auto-scale) | $200-400 |
| PostgreSQL (primary + 2 replica) | $150-250 |
| Redis Cluster | $50-100 |
| Elasticsearch Cluster | $100-200 |
| Dosya depolama + CDN | $100-200 |
| Email (yüksek hacim) | $80-150 |
| İzleme + Hata takibi | $150-250 |
| Yedekleme + Felaket kurtarma | $50-100 |
| CI/CD (GitHub Actions) | $0-20 |
| Güvenlik (WAF, DDoS koruması) | $50-200 |

**Faz 4 Toplam: ~$1.000-2.000/ay**

---

## 3. Tek Seferlik Kurulum Maliyetleri

| Kalem | Maliyet | Açıklama |
|-------|---------|----------|
| Domain kaydı (.com) | ~$12 | Yıllık yenileme |
| SSL sertifikası | $0 | Let's Encrypt / Cloudflare |
| Apple Developer hesabı | $99/yıl | Mobil uygulama için (ileride) |
| Google Play Developer | $25 (tek sefer) | Mobil uygulama için (ileride) |
| Logo / Marka tasarımı | $200-500 | Freelance veya AI destekli |

---

## 4. Maliyet Karşılaştırması — Sağlayıcılar

### Faz 1-2 için en uygun seçenekler:

| Sağlayıcı | Avantaj | Dezavantaj | Aylık (Faz 1) |
|-----------|---------|-----------|---------------|
| **Hetzner** | En düşük fiyat, Avrupa lokasyonu, güvenilir | Dashboard basit | ~€8 |
| **DigitalOcean** | Kolay yönetim, managed DB, iyi docs | Hetzner'den ~2x pahalı | ~$24 |
| **Railway** | Git push deploy, çok kolay | Fiyatlandırma tahmin edilemez | ~$15-30 |
| **Render** | Free tier, kolay deploy | Free tier yavaş (cold start) | $0-25 |
| **Fly.io** | Global edge, Docker native | Karmaşık networking | ~$15-25 |
| **AWS** | Her şey var, ölçeklenebilir | Karmaşık, pahalı, fatura sürprizi | ~$50-100 |

**Önerimiz:** Faz 1-2 için **Hetzner** (uygun fiyat) veya **DigitalOcean** (kolaylık). Faz 3+ için managed servisler veya Kubernetes.

---

## 5. Özet — Yıllık Bütçe Projeksiyonu

| Dönem | Kullanıcı | Aylık | Yıllık |
|-------|-----------|-------|--------|
| **Faz 1** (Ay 1-6) | 0-1K | ~$15 | ~$90 |
| **Faz 2** (Ay 7-18) | 1K-10K | ~$125 | ~$1.500 |
| **Faz 3** (Ay 19-30) | 10K-50K | ~$500 | ~$6.000 |
| **Faz 4** (Ay 31+) | 50K+ | ~$1.500 | ~$18.000 |

### İlk 12 Ay Toplam Tahmini Altyapı Maliyeti

```
Faz 1 (6 ay × $15)  =    $90
Faz 2 (6 ay × $125) =   $750
Tek seferlik          =    $50
                      ─────────
Toplam                ≈   $890 (~30.000 TL)
```

> Kullanılan çekirdek teknolojiler (Rails, React, PostgreSQL vb.) lisans ücreti gerektirmediğinden yazılım lisans maliyeti **sıfırdır**. Bütçenin tamamı altyapı ve üçüncü taraf servislere aittir.

---

*Bu doküman yatırımcı ve kuluçka değerlendirmesi için hazırlanmıştır. Fiyatlar Şubat 2026 itibarıyla günceldir ve sağlayıcı fiyat politikalarına göre değişebilir.*
