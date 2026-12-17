# PharmaCare API

[Proje ana sayfası](../README.md) · [Mobil kurulum](../pharmacare/README.md)

Node.js 22 veya 24, npm ve çalışan PostgreSQL gerekir. Express API, Prisma 5 üzerinden veritabanına erişir. Komutları bu klasörde çalıştırın.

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

**Mevcut veritabanı** üzerinde önce yedek alın ve `npx prisma migrate status` çalıştırın. Önceden `db push` ile değiştirilmiş şemalara geçişleri doğrudan uygulamayın. Yeni geçiş önceki iki migration üzerinden ilerler ve ilaç ilişkilerinin sahibini aile üyesinden aktarır.

## Ayarlar

| Değişken | Kullanım |
| --- | --- |
| `DATABASE_URL`, `JWT_SECRET` | Zorunlu. Her kurulumda bağımsız ve en az 32 karakterlik rastgele imza anahtarı kullanın. |
| `JWT_EXPIRES_IN` | Varsayılan oturum süresi 7 gün. |
| `HOST`, `PORT` | Varsayılan 127.0.0.1 ve 3000. Fiziksel cihaz denemesi için güvenilir ağda HOST değerini 0.0.0.0 yapın. |
| `GROQ_API_KEY`, `GROQ_MODEL` | İsteğe bağlı ürün formu önerisi. Hesabınızda kullanılabilir bir model seçin. Anahtar yoksa elle seçim çalışır. |
| `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASS`, `SMTP_FROM` | E-posta ile şifre sıfırlama. 587 STARTTLS veya 465 TLS kullanın. Gönderici boşsa kullanıcı adresi kullanılır. |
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
