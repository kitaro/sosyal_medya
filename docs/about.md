# Sosyal Medya Platformu — Proje Tanıtımı

## Ne?

Kullanıcıların içerik paylaşabildiği, birbirleriyle etkileşime geçebildiği ve anlık mesajlaşabildiği tam kapsamlı bir sosyal medya platformu. Web tarayıcısı üzerinden çalışır; masaüstü ve mobil cihazlara uyumludur.

## Neden?

Mevcut sosyal medya platformlarında kullanıcı, kendi verisinin ve deneyiminin kontrolüne sahip değil. Hangi içeriğin gösterileceğine platform karar verir, gizlilik ayarları sınırlıdır ve yerelleştirme desteği genellikle yetersizdir. Bu platform, kullanıcıya kontrolü geri veren bir alternatif olarak tasarlandı.

## Nasıl Çalışır?

Platform iki ana parçadan oluşur: kullanıcının tarayıcısında çalışan bir arayüz (frontend) ve tüm veriyi işleyen bir sunucu (backend). Bu ikisi birbirleriyle API üzerinden haberleşir. Mesajlaşma gibi anlık iletişim gereken yerlerde ise WebSocket bağlantısı kullanılır.

---

## Temel Özellikler

### İçerik Paylaşımı

Kullanıcılar metin ve görselden oluşan paylaşımlar yapabilir. Her paylaşım bir kategoriye atanır ve üç farklı görünürlük seviyesinden biri seçilebilir: herkese açık, sadece takipçilere veya tamamen özel. Paylaşımlar düzenlenebilir ve silinebilir; düzenlenen içerikler "düzenlendi" etiketiyle işaretlenir.

### Etkileşim

Paylaşımlara beğeni bırakılabilir, yorum yazılabilir ve alıntılı olarak yeniden paylaşılabilir (repost). Yer imi özelliğiyle içerikler koleksiyonlar halinde kaydedilebilir. Yorumlarda `@kullanıcıadı` yazılarak diğer kullanıcılardan bahsedilebilir; bahsedilen kişiye otomatik bildirim gönderilir.

### Takip Sistemi

Kullanıcılar birbirlerini takip edebilir. Hesap gizliyse takip isteği gönderilir ve karşı tarafın onayı beklenir. Açık hesaplarda takip anında gerçekleşir. Kullanıcı istediği zaman hesabını gizliye alabilir.

### Bildirimler

Beğeni, yorum, repost, takip, takip isteği, bahsetme gibi olaylar anlık bildirim olarak iletilir. Bildirimler tek tek veya toplu olarak okundu işaretlenebilir.

### Keşfet ve Arama

Ana sayfa, takip edilen kişilerin paylaşımlarını gösterir. Keşfet sayfası ise takip edilmeyen hesaplardan popüler içerikleri sunar; sıralama, etkileşim oranına ve içeriğin güncelliğine göre yapılır. Arama özelliği ile kullanıcı, paylaşım ve kategori araması yapılabilir; tarih aralığı ve popülerlik gibi filtreler kullanılabilir.

### Mesajlaşma

Kullanıcılar birbirleriyle özel mesaj gönderebilir. Birebir ve grup mesajlaşma desteklenir. Mesajlara görsel eklenebilir ve emoji reaksiyon bırakılabilir. Mesajlar WebSocket üzerinden anlık iletilir. Kullanıcı, kimlerin kendisine mesaj atabileceğini kontrol edebilir: herkes, sadece takip ettikleri veya hiç kimse. Yazma göstergesi ve okundu bilgisi gibi özellikler kullanıcı tarafından açılıp kapatılabilir.

### Kategoriler

Platform, sistem tarafından tanımlanmış kategorilerin yanı sıra kullanıcıların kendi kategorilerini oluşturmasına izin verir. Kategoriler çoklu dil desteğiyle gelir; renk ve ikon atanabilir. Her paylaşım en az bir kategoriye bağlıdır.

### Kişiselleştirme

Arayüz koyu ve açık tema arasında geçiş yapabilir veya cihaz ayarına otomatik uyum sağlayabilir. Dil desteği Türkçe, İngilizce, Almanca, İspanyolca ve Fransızca olarak sunulur. Bildirim tercihleri, gizlilik ayarları ve mesajlaşma izinleri detaylı şekilde yapılandırılabilir.

### Yönetim Paneli

Platform yöneticileri kullanıcı hesaplarını yönetebilir (askıya alma, etkinleştirme, silme), içerik moderasyonu yapabilir ve platform genelindeki istatistikleri görüntüleyebilir. Kullanıcı büyümesi, etkileşim oranları ve içerik dağılımı gibi metrikler dashboard üzerinden takip edilir.

### Link Güvenliği

Paylaşımlardaki harici bağlantılar çok katmanlı bir güvenlik sistemiyle korunur. Şüpheli domain kalıpları otomatik algılanır, kullanıcılar riskli linkleri raporlayabilir, URL sağlık kontrolleri arka planda çalışır ve kara liste yönetimi admin panelinden yapılır.

---

## Teknik Altyapı (Özet)

| Bileşen | Teknoloji |
|---------|-----------|
| Sunucu | Ruby on Rails 8.1 (API-only) |
| Veritabanı | PostgreSQL |
| Arayüz | React 18, TypeScript, Tailwind CSS |
| Anlık iletişim | ActionCable (WebSocket) |
| Dosya depolama | Active Storage |
| Arka plan işleri | Solid Queue |
| Yetkilendirme | Pundit (policy tabanlı) |
| Çoklu dil | i18next (frontend), Rails I18n + JSONB (backend) |

Sunucu tarafında 37+ veritabanı tablosu, 106+ API endpoint'i, 31 kullanıcı controller'ı (28 + 3 engine) ve 9 admin controller'ı bulunur. Modüler monolith mimarisi ile `nexus_entities` Rails Engine'i entity sistemini (şirket, mekan, etkinlik, proje) barındırır. Arayüz tarafında 17 kullanıcı sayfası, 18 admin sayfası, 58+ bileşen ve 5 durum yönetimi katmanı (Context) yer alır.

---

## Kullanıcı Akışı

```
Kayıt ol → Email doğrula → Giriş yap
    │
    ├── Profil düzenle (fotoğraf, bio, konum, tercihler)
    │
    ├── İçerik paylaş (metin + görsel, kategori seç, görünürlük ayarla)
    │
    ├── Keşfet → Beğen, yorum yap, repost et, yer imi ekle
    │
    ├── Kullanıcıları takip et → Feed'inde gör
    │
    ├── Mesaj gönder → Anlık sohbet, görsel, emoji reaksiyon
    │
    └── Bildirimlerini takip et → Etkileşimleri gör
```

---

## Mevcut Durum

Platform, temel sosyal medya işlevlerinin tamamını içeren çalışır durumda bir üründür (MVP). Kayıt, giriş, içerik paylaşımı, etkileşim, mesajlaşma, bildirim, arama, keşif ve yönetim paneli dahil tüm özellikler fonksiyoneldir.

Geliştirme yol haritasında mobil uygulama, push bildirim, hikaye özelliği, canlı yayın ve açık API gibi adımlar yer almaktadır.
