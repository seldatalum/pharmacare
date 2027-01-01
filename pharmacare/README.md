# PharmaCare mobil uygulaması · 2.2.0

[Proje ana sayfası](../README.md) · [API kurulumu](../pharmacare-backend/README.md)

Önce API’yi başlatın. Flutter, Android için Android SDK ve JDK 17, iOS için macOS, Xcode ve CocoaPods gerekir. Geliştirme ortamı Flutter 3.50 ve Dart 3.14 kullanır. iOS alt sınırı 15.5 sürümüdür.

## 2.2.0 · İlaç alarmı

**Plan ekle → Alarm da kur** seçeneğini açın ve sistem iznini verin. Tercih her cihazda ayrı saklanır. Alarmı durdurduğunuzda stok değişmez. Doz kaydı için uygulamadaki veya normal bildirimdeki işlemleri kullanın.

- **iPhone** — Sistem alarmı için iOS 26 veya üzeri ve AlarmKit içeren bir SDK gerekir. Önceki iOS sürümlerinde normal bildirimler devam eder. Aynı saate gelen alarmlar birleşir, doz kayıtları ayrı kalır.
- **Planlama sınırı** — iPhone’da 60 günlük aralıkta en yakın 24 alarm saati planlanır. Sonraki alarmların eklenmesi için uygulamayı düzenli açın. İzinleri değiştirdikten sonra planı yenileyin.
- **Android** — Ayrı ses kanalı ve kesin alarm izni kullanılır. İzin verilmezse normal bildirime dönülür. Ses davranışı cihaz ayarlarına bağlıdır.

Cihaz testi için iki dakika sonrasına örnek bir plan kurun. Telefonu sessize alıp ekranı kilitleyin. Alarmı durdurduktan sonra dozun hâlâ yanıt beklediğini ve stoğun değişmediğini kontrol edin. Test planını kapatın.

## 1. Yerel bağlantı

Bu klasörde çalıştırın.

```bash
flutter doctor
flutter pub get
cp -n config.example.json config.local.json
flutter devices
```

`config.local.json` dosyasındaki `API_BASE_URL` değerini cihazınıza göre seçin. Adresi `/api/v1` ile bitirin. Sona eğik çizgi eklemeyin.

| Cihaz | Örnek adres |
| --- | --- |
| iOS simülatörü | `http://127.0.0.1:3000/api/v1` |
| Android Studio emülatörü | `http://10.0.2.2:3000/api/v1` |
| Aynı Wi-Fi ağındaki telefon | `http://192.168.1.20:3000/api/v1` adresinde örnek IP’yi bilgisayarın yerel IP’siyle değiştirin. |
| Uzak API | `https://api.example.org/api/v1` |

Fiziksel cihazda sunucunun `HOST=0.0.0.0` ayarıyla başlatıldığından emin olun. Mac Wi-Fi adresi için `ipconfig getifaddr en0` deneyin. Telefon tarayıcısında aynı sunucunun `/health` yolunu açın. Yerel ağ izni istenirse onaylayın. HTTP’yi yalnızca güvenilir geliştirme ağında örnek verilerle kullanın. Dağıtım için HTTPS gerekir.

## 2. iPhone ve WidgetKit

Gerçek cihazda kendi Apple takım kimliğinizi ve benzersiz uygulama kimliğinizi `ios/Flutter/Signing.local.xcconfig` içine yazın. Aşağıdaki yer tutucuları değiştirin. Simülatörde bu adımı atlayın.

```xcconfig
DEVELOPMENT_TEAM = YOUR_TEAM_ID
PHARMACARE_BUNDLE_ID = com.example.yourapp
```

Xcode’da Apple hesabınızı tanımlayın. Gerekirse `open ios/Runner.xcworkspace` ile Runner imzalama ayarlarını kontrol edin. Xcode’un proje dosyasına yazdığı kişisel değişiklikleri commit etmeyin.

```bash
(cd ios && pod install)
open ios/Runner.xcworkspace
```

**Runner** ve **PharmaWidget** hedefleri projeye dahildir. Signing & Capabilities altında iki hedef için aynı takımı ve aynı App Group’u kullanın.

| Ayar | Değer |
| --- | --- |
| Ana uygulama | `$(PHARMACARE_BUNDLE_ID)` |
| Widget | `$(PHARMACARE_BUNDLE_ID).PharmaWidget` |
| İki hedefin ortak grubu | `group.$(PHARMACARE_BUNDLE_ID).care` |

Apple hesabında grubu oluştururken değişkenin yerine ana uygulamanın gerçek kimliğini yazın. Projede değişkenleri koruyun. Ortak grup için takım yetkisi gerekir. Telefonda **Profil → Widget kurulumu ve durum** bölümünü kontrol edin, paylaşımı açın ve iPhone ana ekranından PharmaCare widget’ını ekleyin. Gece yarısından sonra yeni günlük özeti almak için uygulamayı açın.

## 3. Çalıştırma

```bash
flutter run --dart-define-from-file=config.local.json
```

Adres değişirse uygulamayı durdurup aynı komutla yeniden başlatın. Farklı bir sunucuya geçmeden önce oturumu kapatın. Sunucu anahtarlarını mobil ayarlara yazmayın. Derleme sırasında eklenen adres uygulama paketinden okunabilir.

Bildirim ve kamera izinlerini kullanım sırasında verin. Android’de gerekirse alarm iznini kontrol edin. Form önerisi alınamazsa formu elle seçin. Doz bilgisini kendiniz girin.

## Cihazda kontrol

iOS için `flutter pub get` sonrasında `(cd ios && pod install --repo-update)` çalıştırın. Fiziksel cihazda Yerel Ağ ve Bildirimler izinlerini açın. `flutter run --release --dart-define-from-file=config.local.json` ile doğru API adresini derlemeye ekleyin.

1. Örnek ilaç ekleyin. Stoğu 5 seçin. İki dakika sonrasına bir birimlik bir hatırlatma ayarlayın.
2. Uygulamayı arka plana alın. Bildirimden Aldım seçin. Yenilediğinizde stok 4 olmalı. Aynı kaydı tekrar göndermek ikinci kez stok düşürmemeli.
3. Atladım ve erteleme işlemlerinde stok değişmemeli. Bildirimde hızlı erteleme 10 dakikadır. Uygulama içinden 5, 10, 15 veya 30 dakika seçilebilir.
4. Test için 31 gün sonra sona erecek örnek ürün girin. İlk uyarı ertesi gün saat 10.00 için planlanır. Diğer eşikler 15 ve 7 gündür.
5. İki test hesabıyla daveti kabul edin. Onaydan önce ve iptalden sonra profili yenileyerek erişimi sınayın. PDF çıktısını yalnızca örnek kayıtlarla deneyin.

Uygulama 60 günlük planı tarar. Ana hatırlatmaları önceliklendirerek en fazla 60 bildirim planlar. Uygulamayı düzenli açıp yenileyin. Yanıtsız bir doz için en fazla bir ek uyarı vardır. Arka plan işlemi geçerli oturum ve bağlantı gerektirir. İşlem başarısızsa uygulamadan kaydı kontrol edin. Cihazın güç ve izin ayarları teslimatı etkileyebilir. Saatler Türkiye saat dilimi varsayımıyla tasarlanmıştır. Kilit ekranında ilaç ve profil adı görünebilir.

Otomatik kontroller için `flutter test` çalıştırın. Kamera, OCR, Türkçe ses, biyometri ve bildirimleri fiziksel cihazda ayrıca kontrol edin.

## Çevrimdışı kullanım ve oturum

İlk eşitlemeden sonra sunucuyu kapatıp uygulamayı yeniden açın. Örnek bir dozu işaretleyin. Sunucuyu başlatıp yenileyin ve stoktan tek kez düşüldüğünü kontrol edin. Uzak paylaşımlar çevrimdışı saklanmaz. Çıkıştan önce bekleyen kayıtları eşitleyin. Çıkış onayında yalnızca e-posta adresini hatırlatabilirsiniz.

## Bağlantı sorunları

- Fiziksel telefonda 127.0.0.1 telefonun kendisidir. Bilgisayarın yerel IP adresini kullanın.
- Safari’de /health çalışıyor ancak giriş yapılamıyorsa iOS Ayarlar → Gizlilik ve Güvenlik → Yerel Ağ bölümünde PharmaCare iznine bakın. Uygulamayı yerel yapılandırma dosyasıyla yeniden derleyin.
- Paylaşılan plan açılmıyorsa iki hesabın aynı sunucuya bağlı olduğunu ve isteğin onaylandığını kontrol edin.
