# PharmaCare API · Mobil sürüm 2.2.0

[Proje ana sayfası](../README.md) · [Mobil kurulum](../pharmacare/README.md)

Node.js 22 veya 24, npm ve çalışan PostgreSQL gerekir. Express API, Prisma 5 üzerinden veritabanına erişir. Komutları bu klasörde çalıştırın.

## 2.2.0 · Plan oluşturma

`POST /api/v1/care/plan` başarılı olduğunda yeni hatırlatıcıların kimliklerini de döndürür. İki saatli örnek bir yanıt aşağıdadır.

```json
{"count": 2, "reminderIds": [101, 102]}
```

Mobil uygulama, alarm tercihini bu kimliklerle cihazda saklar. API alarm sesi çalmaz. 2.1.0’dan güncelleme için yeni veritabanı göçü gerekmez. Mobil uygulamadan önce API’yi güncelleyip yeniden başlatın.

## İlk kurulum

Yeni deneme için boş bir veritabanı oluşturun. Aşağıdaki örnek PostgreSQL yönetici rolünü kullanır. Kendi rolünüz farklıysa değiştirin.

```bash
createdb -h 127.0.0.1 -U postgres pharmacare
npm ci
cp -n .env.example .env
node -e "console.log(require('node:crypto').randomBytes(32).toString('hex'))"
```

Son komutun çıktısını yalnızca yerel `.env` içindeki `JWT_SECRET` alanına koyun. `DATABASE_URL` içindeki kullanıcı, parola, port ve veritabanı adını kendi kurulumunuza uyarlayın. Parolada özel karakterler varsa bağlantı adresi için URL kodlaması kullanın.

```bash
npm run db:setup
npm start
```

İkinci terminalde `curl http://127.0.0.1:3000/health` çalıştırın. Bu uç sunucu durumunu gösterir. Veritabanını doğrulamak için uygulamadan deneme hesabı oluşturun.

**Mevcut v1 veritabanında** önce pg_dump ile yedek alıp yedeği kontrol edin. Ardından `npm run db:upgrade` çalıştırın. Betik mevcut şemayı scripts/v1.prisma ile karşılaştırır. Göç geçmişi olmayan eşleşen bir şemada ilk üç göçü uygulanmış sayar. Yeni tabloları ve alanları ekleyip şemayı yeniden denetler. Uyumsuzluk halinde sıfırlama yapmayın.

## Ayarlar

| Değişken | Kullanım |
| --- | --- |
| `DATABASE_URL`, `JWT_SECRET` | Zorunlu. Her kurulumda bağımsız ve en az 32 karakterlik rastgele imza anahtarı kullanın. |
| `JWT_EXPIRES_IN` | Varsayılan oturum süresi 7 gün. |
| `HOST`, `PORT` | Varsayılan 127.0.0.1 ve 3000. Fiziksel cihaz denemesi için güvenilir ağda HOST değerini 0.0.0.0 yapın. |
| `GROQ_API_KEY`, `GROQ_MODEL` | İsteğe bağlı form, metin sadeleştirme ve saat taslağı. Hesabınızda kullanılabilir bir model seçin. Anahtar yoksa elle seçim çalışır. |
| `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASS`, `SMTP_FROM` | Şifre yenileme ve izinli bakım veren e-postaları. 587 STARTTLS veya 465 TLS kullanın. Gönderici boşsa kullanıcı adresi kullanılır. |
| `EXTERNAL_LOOKUPS` | Varsayılan false. true olduğunda openFDA ve çeviri sorgularını açar. Kapsam sınırlıdır. |

Ayar değişikliklerinden sonra API’yi yeniden başlatın. Şifre yenileme kodları tek süreçte bellekte tutulur, 10 dakika veya 5 denemeden sonra geçersiz olur. Yeniden başlatma bekleyen kodları siler.

## Test

`npm test` ile Groq ve e-posta akışlarını sahte servislerle sınayın. PostgreSQL entegrasyon testi için ayrı ve boş bir test veritabanı kullanın.

```bash
export TEST_DATABASE_URL='postgresql://USER:PASSWORD@127.0.0.1:5432/pharmacare_test'
DATABASE_URL="$TEST_DATABASE_URL" npm run db:setup
npm test
```

Test adresi verilmezse entegrasyon testi atlanır. Bu geliştirme sunucusunu doğrudan internete açmayın.

## Kayıt tutarlılığı ve paylaşım

`/api/v1/care` ve `/api/v1/assistant` istekleri Bearer oturumu gerektirir. Planlı her saat bir Reminder kaydıdır. Doz kaydı hatırlatıcı satırını işlem boyunca kilitler. İlk kesin işlem geçerlidir. Erteleme geçicidir. Stok sıfırın altına düşmez. Eski günsüz kayıtlar Türkiye yerel tarihiyle değerlendirilir.

Paylaşım onayı tek profile verilir. E-posta bildirimi ayrı bir izindir. Alındı ve atlandı kayıtları sonrasında ilaç adı içermeyen bir mesaj gönderilmeye çalışılır. Yeniden deneme kuyruğu veya uzaktan anlık bildirim hizmeti yoktur. Gerçek hesaplar için e-posta sahipliğini ayrıca doğrulayın. Üretime açmadan önce HTTPS, erişim denetimleri, anahtar saklama ve gizlilik incelemesi gerekir.

## Bakım veren erişimi

Aşağıdaki yolların başına `/api/v1/care` ekleyin. Tüm istekler için `Authorization: Bearer <token>` gönderin.

| Yöntem ve yol | İşlem |
| --- | --- |
| `POST /invite` | Profil sahibi kendi planı için `{"profile":0}` veya aile üyesinin kimliğini gönderir. |
| `POST /join` | Bakım veren `{"code":"…"}` ile istekte bulunur. Kodun özeti saklanır ve kod tek kullanımlıktır. |
| `GET /state` | Kullanıcı kendi planlarını ve bekleyen ya da etkin bağlantıları alır. |
| `PATCH /links/:id` | Sahip isteği onaylar. `{"alerts":false}` e-posta iznini kapalı tutar. |
| `GET /state?link=ID` | Onaylanan bakım veren seçili profilin planını salt okunur olarak alır. |
| `DELETE /links/:id` | İki taraftan biri erişimi iptal eder. Sonraki sorgular reddedilir. |

Davet üretimi ile onay arasında en çok 15 dakika olabilir. Onaylanan erişim paylaşım sonlandırılana kadar sürer. Bekleyen istekte bakım veren profil ayrıntılarını okuyamaz.

## İşletim notları

- 2.0 veritabanında bakım tabloları zaten kuruluysa 2.1 için yeni şema göçü gerekmez. Bağımlılıkları `npm ci` ile yenileyip `npx prisma generate` çalıştırın.
- Yeni parolalar en az 8 karakter ve en fazla 72 UTF-8 baytı olmalıdır. JWT doğrulaması HS256 ile sınırlandırılmıştır.
- Hesap işlemlerinde IP adresine, davet işlemlerinde kullanıcıya göre süreç içi deneme sınırı uygulanır. HTTP 429 alırsanız Retry-After başlığını kontrol edin.
- `npm audit` ile kilit dosyasındaki paketlerin bilinen açıklarını kontrol edin. Test veritabanı bilgilerini ve SMTP parolalarını paylaşmayın.
