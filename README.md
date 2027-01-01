# PharmaCare

**İlaç hatırlatma, stok ve aile takibi • v2.2.0**

PharmaCare, günlük ilaç planını tek bir zaman çizelgesinde gösteren bir mühendislik tasarımı projesidir. Kullanıcı bir dozu kaydettiğinde stok güncellenir. Bağlantı kesilirse uygulama son planı cihazdan açar ve bekleyen doz kayıtlarını bağlantı geri geldiğinde sunucuya iletir.

[Flutter kurulumu](pharmacare/README.md) · [API ve PostgreSQL](pharmacare-backend/README.md) · [Sürüm notları](https://github.com/seldatalum/pharmacare/releases/tag/v2.2.0)

## 2.2.0 ile gelen yenilikler

- **İsteğe bağlı alarm** — Plan eklerken **Alarm da kur** seçeneğiyle normal bildirime ek olarak desteklenen iPhone’larda sistem alarmı kurabilirsiniz. Alarmı durdurmak doz kaydı oluşturmaz.
- **Günlük takip** — İlaç ekle, Plan ekle ve Asistan kısayolları daha az yer kaplar. Aldım, Ertele ve Atladım işlemleri açık ve koyu temada farklı renklerle gösterilir.

[Alarm kurulumu ve cihaz testi](pharmacare/README.md) · [Plan API’si](pharmacare-backend/README.md)

## Uygulamada bir gün

| Ekran | Yapılabilecekler |
| --- | --- |
| **Bugün** | Günlük ilerlemeyi, geciken kayıtları ve sıradaki hatırlatmayı görün. Aldım, Ertele veya Atladım seçin. |
| **Dolap** | Barkodla ürün arayın, kutu fotoğrafı ekleyin, stok ve son kullanma tarihlerini izleyin. |
| **Rapor** | İlaç ve tarih aralığı seçin. Alınan, atlanan ve yanıtsız dozları karşılaştırıp PDF oluşturun. |
| **Aile** | Kişiye özel profiller oluşturun. Seçilen planı onayladığınız bir bakım verenle paylaşın. |
| **Profil** | Tema, yazı boyutu, basit görünüm, bildirim sesi ve iPhone widget paylaşımını ayarlayın. |

**PharmaCare Asistan** kutudaki metni kamerayla okur, seslendirir ve Türkçe bir cümleden saat taslağı çıkarabilir. “Her sabah saat 9'da ve akşam 8'de hatırlat” ifadesi için 09.00 ve 20.00 saatlerini kontrol edip onaylayın. Plan kullanıcı onayından sonra kaydedilir.

## Mimari

```mermaid
flowchart LR
  A[Flutter • iOS ve Android] <-->|REST / JWT| B[Node.js • Express]
  B <-->|Prisma| C[(PostgreSQL)]
  A <--> D[Cihazdaki plan ve bekleyen kayıtlar]
  A --> E[Yerel bildirimler]
  A --> F[iOS WidgetKit]
  B -.-> G[İsteğe bağlı Groq ve SMTP]
```

## İlk çalıştırma

1. [Backend rehberi](pharmacare-backend/README.md) ile boş bir PostgreSQL veritabanı hazırlayın ve API’yi başlatın.
2. [Mobil rehber](pharmacare/README.md) ile kendi API adresinizi tanımlayın. İlk giriş ve ilk eşitleme sırasında sunucu açık olmalı.
3. Deneme hesabı oluşturun. Örnek bir ürün ve birkaç dakika sonrası için bir hatırlatma ekleyin. Kaydı işaretleyip stok değişimini kontrol edin.

Her kurulum kendi sunucusunu kullanır. Temel takip için Groq ve SMTP gerekmez.

## Bağlantı kesilirse

- **Kişisel plan** son başarılı eşitlemeden sonra cihazdan görüntülenebilir. Bekleyen işlemleri sunucuya bağlandıktan sonra yenileyerek kontrol edin.
- **Bakım veren erişimi** her iki hesabın aynı API’ye ulaşmasını gerektirir. Tek kullanımlık kodu yalnızca güvendiğiniz kişiyle paylaşın. Profil sahibi 15 dakika içinde onay verir. Erişim salt okunurdur ve iki taraf da sonlandırabilir.
- **iPhone widget’ı** paylaşım açıldığında kişisel planın son güncel günlük sayılarını gösterir. İlaç adları, fotoğraflar ve bakım veren profilleri widget’a gönderilmez.

## Gizlilik ve kapsam

Bu eğitim prototipini örnek verilerle deneyin. OCR ve metin özetleri hata içerebilir. Uygulama doz, tedavi veya ilaç etkileşimi kararı vermez. Raporda yanıtsız kalan kayıtlar ayrıca gösterilir.

Fotoğraflar ve belgeler cihazda kalır. Groq etkinleştirilirse ilgili metin veya ürün adı harici servise iletilebilir. Harici ürün sorguları açıldığında openFDA ve Google çeviri servisleri kullanılabilir. Kişisel sağlık bilgilerini bu servislere göndermeyin.

Yerel ayarları, imzalama bilgilerini, raporları ve veritabanı yedeklerini depoya eklemeyin. Uzak bağlantılarda HTTPS kullanın.
