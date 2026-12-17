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
- Groq etkinse form önerisi düğmesi ürün adını Groq’a iletir. Harici sorgular açılırsa barkod veya ilaç adı openFDA’ya, metinler çeviri için Google’a gidebilir.
- SMTP yalnızca şifre yenileme içindir. Gerçek anahtarları sunucudaki `.env` dosyasında tutun. Mobil uygulamaya anahtar eklemeyin.
- Kişisel yapılandırmaları, raporları ve veritabanı yedeklerini paylaşmayın. Commit öncesinde `git diff --cached` ile değişiklikleri inceleyin.
