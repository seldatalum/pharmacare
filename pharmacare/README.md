# PharmaCare mobil uygulaması

[Proje ana sayfası](../README.md) · [API kurulumu](../pharmacare-backend/README.md)

Önce API’yi başlatın. Flutter, Android için Android SDK ve JDK 17, iOS için macOS, Xcode ve CocoaPods gerekir. Kilit dosyası Dart 3.13 uyumlu bir Flutter SDK gerektirir.

## Yerel bağlantı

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

## iPhone imzalama

Gerçek cihazda kendi Apple takım kimliğinizi ve benzersiz uygulama kimliğinizi `ios/Flutter/Signing.local.xcconfig` içine yazın. Aşağıdaki yer tutucuları değiştirin. Simülatörde bu adımı atlayın.

```xcconfig
DEVELOPMENT_TEAM = YOUR_TEAM_ID
PHARMACARE_BUNDLE_ID = com.example.yourapp
```

Xcode’da Apple hesabınızı tanımlayın. Gerekirse `open ios/Runner.xcworkspace` ile Runner imzalama ayarlarını kontrol edin. Xcode’un proje dosyasına yazdığı kişisel değişiklikleri commit etmeyin.

## Çalıştırma

```bash
flutter run --dart-define-from-file=config.local.json
```

Adres değişirse uygulamayı durdurup aynı komutla yeniden başlatın. Farklı bir sunucuya geçmeden önce oturumu kapatın. Sunucu anahtarlarını mobil ayarlara yazmayın. Derleme sırasında eklenen adres uygulama paketinden okunabilir.

Bildirim ve kamera izinlerini kullanım sırasında verin. Android’de gerekirse alarm iznini kontrol edin. Form önerisi alınamazsa formu elle seçin. Doz bilgisini kendiniz girin.
