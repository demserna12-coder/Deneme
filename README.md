# AI Konum Bulucu (iOS SwiftUI)

Bu depo, fotoğrafın EXIF GPS verilerini okuyup Google Gemini 2.5 Flash API ile coğrafi konum analizi yapan ve sonuçları Apple MapKit üzerinde gösteren **AI Konum Bulucu** iOS uygulamasının tam kaynak kodunu ve otomatik `.ipa` derleme hattını içerir.

## Klasör Yapısı

```text
AIKonumBulucu-iOS/
├── .github/
│   └── workflows/
│       └── build-ipa.yml       # GitHub Actions üzerinde otomatik .ipa derleyici
├── Sources/
│   ├── AIKonumBulucuApp.swift  # Uygulama giriş noktası (@main)
│   ├── ContentView.swift       # Ana SwiftUI arayüzü, MapKit ve Gemini API mantığı
│   └── Info.plist              # Galeri erişim izni ve uygulama yapılandırması
├── project.yml                 # XcodeGen proje tanımı
└── README.md                   # Kurulum ve derleme adımları
```

## GitHub Actions ile Ücretsiz .ipa Oluşturma (Mac Gerektirmez)

1. GitHub'da yeni bir depo (repository) oluşturun.
2. Bu klasördeki tüm dosyaları (`.github` gizli klasörü dahil) deponuza yükleyin.
3. GitHub deponuzda **Actions** sekmesine gidin -> **Build Unsigned iOS IPA** iş akışını seçin -> **Run workflow** butonuna basın.
4. İşlem tamamlandığında (yaklaşık 2-3 dakika), sayfanın altındaki **Artifacts** bölümünden **`AIKonumBulucu-IPA`** dosyasını indirin.
5. İndirdiğiniz `.ipa` dosyasını **AltStore**, **SideStore**, **Sideloadly** veya **TrollStore** ile iPhone'unuza yükleyin.
6. Uygulama açıldığında sağ üst köşedeki **Anahtar (🔑)** simgesine dokunarak Gemini API anahtarınızı kaydedin.

## Yerel Mac / Xcode veya Copilot ile Derleme

Mac üzerinde terminalden doğrudan derlemek için:

```bash
brew install xcodegen
xcodegen generate
open AIKonumBulucu.xcodeproj
```
