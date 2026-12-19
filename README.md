# 🏝️ Dynamic Island for Windows

iPhone tarzı Dynamic Island, Windows için. / An iPhone-style Dynamic Island for Windows.

**⬇️ [İndir / Download → Releases](https://github.com/yuso12/dynamic-island/releases)**

## ✨ Özellikler / Features

- Küçük halde çalan müzik ve saat / Compact view with current music and clock
- Üstüne gelince: hava durumu, tarih, oynat/duraklat, ileri, geri ve ilerleme çizgisi / On hover: weather, date, play/pause, next, previous and a seek bar
- Şarkı değişince kısa süre açılır / Briefly expands when the song changes
- Tam ekranda (oyun, video) otomatik gizlenir / Auto-hides in fullscreen
- Spotify, YouTube Music, tarayıcı gibi Windows medya kontrolünü destekleyen uygulamalarla çalışır / Works with any app that supports Windows media controls

## 🇹🇷 Kurulum

1. [Releases](https://github.com/yuso12/dynamic-island/releases) sayfasından `DynamicIsland.zip` dosyasını indir.
2. ⚠️ Zip'in içinden çalıştırma! Sağ tıklayıp **Tümünü ayıkla** de.
3. Çıkan klasördeki `DynamicIsland.exe` dosyasına çift tıkla.
4. Windows uyarı çıkarırsa **Daha fazla bilgi → Yine de çalıştır** de. Uygulama imzasız olduğu için bu uyarı normaldir.
5. Kapatmak ve ayarlar için saatin yanındaki **^** okuna tıkla ve yeşil ikona sağ tıkla. **Windows ile başlat** seçeneği orada.

## 🇬🇧 Installation

1. Download `DynamicIsland.zip` from the [Releases](https://github.com/yuso12/dynamic-island/releases) page.
2. ⚠️ Don't run it from inside the zip! Right-click it and choose **Extract All**.
3. Double-click `DynamicIsland.exe` in the extracted folder.
4. If Windows shows a warning, click **More info → Run anyway**. This is normal because the app is unsigned.
5. To quit or change settings, click the **^** arrow next to the clock and right-click the green icon. **Start with Windows** is in that menu.

## ⚙️ Hava durumu şehri / Weather city

Varsayılan olarak konumun IP adresinden bulunur. Sabit bir şehir için kaynak kodda `index.html` içindeki `const CITY = 'auto';` satırını değiştir (örnek: `'Bursa'`).

By default the location is detected from your IP address. For a fixed city, change `const CITY = 'auto';` in `index.html` (e.g. `'London'`).

## 🛠️ Kaynaktan çalıştırma / Run from source

Node.js gerekir / Requires Node.js:

```
npm install
npm start
```

Windows 10/11 gerekir. / Requires Windows 10/11.
