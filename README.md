# PharmaCare | İlaç hatırlatıcı

PharmaCare, kişisel ilaç takibini ve aile üyelerinin hatırlatıcılarını tek uygulamada yönetmek için geliştirilmiş bir mühendislik tasarımı projesidir. Flutter uygulaması, Node.js API üzerinden kendi PostgreSQL veritabanınıza bağlanır.

## Neler yapabilirsiniz?

- Kendiniz ve aile üyeleriniz için ayrı ilaç listeleri oluşturun.
- İlacı elle ekleyin veya barkodla arayın. Gün, saat ve miktar seçerek hatırlatıcı oluşturun.
- Dozları kaydedin, kalan stoğu izleyin ve PDF raporu alın.

Uygulama bir eğitim prototipidir. Testlerde örnek veri kullanın. Doz ve kullanım planını kendi reçetenize göre girin. Bir uyarının görünmemesi ilaçların birlikte güvenli olduğu anlamına gelmez.

## Kurulum sırası

| Adım | Rehber | Beklenen sonuç |
| --- | --- | --- |
| 1 | [API ve PostgreSQL](pharmacare-backend/README.md) | Yerel sunucuda `GET /health` isteği `OK` döndürür. |
| 2 | [Flutter ve cihaz ayarları](pharmacare/README.md) | Uygulama kendi API adresinizle açılır. |
| 3 | Kayıt ve bildirim denemesi | Deneme hesabı açın, bildirim izni verin ve birkaç dakika sonrası için örnek hatırlatıcı ekleyin. |

Her kurulum kendi sunucusunu ve veritabanını kullanır. Ortak hesap veya hazır sunucu yoktur. Temel takip için Groq, SMTP ve harici ilaç sorguları gerekmez.

## Veri akışı ve gizlilik

- Hesaplar ve takip kayıtları yapılandırdığınız PostgreSQL sunucusunda tutulur. Bildirimler cihazda zamanlanır.
- Groq ile saat çözümleme ve metin sadeleştirme onaydan sonra ilgili metni Groq’a gönderir. Groq etkinse form önerisi düğmesi ürün adını Groq’a iletir. Harici sorgular açılırsa barkod veya ilaç adı openFDA’ya, metinler çeviri için Google’a gidebilir.
- SMTP şifre yenileme ve izinli bakım veren bildirimleri için kullanılır. Gerçek anahtarları sunucudaki `.env` dosyasında tutun. Mobil uygulamaya anahtar eklemeyin.
- Kişisel yapılandırmaları, raporları ve veritabanı yedeklerini paylaşmayın. Commit öncesinde `git diff --cached` ile değişiklikleri inceleyin.

## PharmaCare 2

Bugün sekmesinde bir profil seçin. İlerleme halkası, sıradaki doz, takvim ve zaman çizelgesi seçilen kişiye aittir. Profil üzerinden açık veya koyu tema, büyük yazı ve azaltılmış hareket ayarlanabilir.

- **Dolap** bölümünde barkod, kamera ve elle giriş kullanılabilir. Belgeler ve kutu fotoğrafları bu cihazdaki uygulama klasöründe tutulur. Profil paylaşımı ekleri içermez. Uygulama silindiğinde yerel ekler kaybolabilir.
- **Plan ekle** alanında “Her sabah saat 9'da ve akşam 8'de ilacımı hatırlat” ifadesi 09.00 ve 20.00 taslağını verir. Gün ve stok miktarını kontrol edip planı onaylayın. Türkçe çözümleyici cihazda çalışır. İsteğe bağlı Groq işlemi yalnızca açıkça yazılmış saatleri çıkarmak içindir.
- **Rapor** bölümünden dönem, uyum, yanıtsız saatler ve PDF çıktısına ulaşılır. Geçmiş özeti kayıtlar üzerinden hesaplanır. Kayıt olmayan saatler ilacın kesinlikle alınmadığını göstermez.
- **Aile** bölümünde önce paylaşılacak kişiyi seçin. Kod 15 dakika geçerli ve tek kullanımlıktır. Karşı hesap kodu girdikten sonra kimliğini ayrıca teyit edip erişimi onaylayın. Erişim salt okunurdur. Paylaşımı iptal etmek gelecekteki sorguları engeller. Daha önce görülen veya dışa aktarılan bilgiler geri alınamaz. İki cihaz aynı API’ye erişmelidir.
- **Rehber** bölümünde kamera, Türkçe seslendirme ve kaynak bağlantıları bulunur. Sınırlı soru kümesi [NHS parasetamol](https://www.nhs.uk/medicines/paracetamol-for-adults/) ve [NHS ibuprofen](https://www.nhs.uk/medicines/ibuprofen-for-adults/) yetişkin bilgi sayfalarına dayanır. Kutu eşlemesini elle doğrulayın. Prospektüs özeti hata yapabilir. Kişisel metin göndermeyin. Uygulama doz, tedavi veya etkileşim kararı için kullanılmamalıdır.

## Yükseltmeye devam etme

Mac kurucusu çalışma kopyasındaki takip edilen kaynakları ve yerel PostgreSQL veritabanını ev klasörünün altında ayrı bir dizine yedekler. Gizli yapılandırmalar, cihaz belgeleri ve takip edilmeyen dosyalar yedeğe girmez. Kurucu eski iOS kilit dosyasını yamayla kaldırır. CocoaPods yeni bağımlılıkları çözüp dosyayı yeniden üretir. Yamadan sonra araç kurulumu kesilirse sorunu düzelterek proje kökünde çalıştırın.

```bash
(cd pharmacare && flutter pub get && cd ios && pod install --repo-update)
(cd pharmacare-backend && npm ci && npm run db:upgrade)
```

Veritabanı uyumsuzluğu varsa sıfırlamayın. Yedek dosyasını Git dışında saklayın. Yükseltmeden sonra eski sunucuyu çalıştırmayın.
