# Clippy özellikleri

Clippy'nin yapabildiği her şey, ayrıntısıyla. Kısa hali ve indirme bağlantısı
için [README](README.tr.md) dosyasına bak.

**🌐** [English](FEATURES.md) · [Türkçe](FEATURES.tr.md) · [日本語](FEATURES.ja.md) · [简体中文](FEATURES.zh.md)

**İçindekiler** — [Özellikler](#özellikler) · [Ayarlar](#ayarlar) · [Klavye kısayolları](#klavye-kısayolları) · [Gizlilik](#gizlilik) · [Kurulum](#kurulum)

---

## Özellikler

### Akıllı pano geçmişi

Kopyalanan her şey, türüne göre akıllıca render ediliyor:

- **Metin** — kaynak uygulama, zaman ve ilk birkaç satır
- **URL** — host rozeti + tam URL önizleme
- **Renkler** — canlı swatch + HEX
- **Kod** — dil rozeti ve mono font
- **JSON** — yapıyı tek satıra toplar
- **Görseller** — boyut bilgisiyle tam kaplayan thumbnail

<p align="center">
  <img src="screenshots/01-main-popover.png" alt="Karışık içerikli ana panel" width="420">
</p>

Bir kartın üzerine gelince transform, yıldız, pin ve paste eylemleri belirir.

<p align="center">
  <img src="screenshots/02-card-hover.png" alt="Kart hover eylemleri" width="420">
</p>

### 💬 Panona soru sor

Kopyaladığın o şeyi bulmak için listede gezinmeyi bırak, sor:

> *"o telefon numarası neydi"* · *"dün kopyaladığım link"* · *"pinlediklerim"*

Clippy neyi sorduğunu çözer — hangi zaman aralığı, hangi tür içerik, hangi
uygulamadan geldiği — geçmişini kelime eşleşmesine değil **anlama** göre
sıralar ve cevabı kullandığı öğelerle birlikte gösterir.

Somut değerler modele yeniden yazdırılmaz, orijinal metinden **birebir**
çıkarılır; yani telefon numarası her zaman gerçekten kopyaladığın numaradır.

macOS 26'da Apple Intelligence ile tamamen cihazda, Ollama ile yerel
modellerde ya da bulut sağlayıcılarla çalışır; hiçbir model tanımlı değilse
cihaz üstü eşleştirmeye düşer.

<p align="center">
  <img src="screenshots/32-ask.png" alt="Clippy'ye pano geçmişi hakkında soru sorma" width="420">
</p>

### 🔍 Aranabilir ekran görüntüleri (Otomatik OCR)

Herhangi bir görseli kopyala, Clippy içindeki metni arka planda okusun — cihazda, gizli ve ücretsiz. Sadece bir ekran görüntüsünde *gördüğün* bir kelimeyi ara, anında karşına gelsin. Apple Vision ile çalışır, **30+ dili** otomatik tanır, hiçbir ayar gerektirmez.

<p align="center">
  <img src="screenshots/27-searchable-ocr.png" alt="Ekran görüntülerini OCR metnine göre arama" width="420">
</p>

### 🔎 Ekrandan metin yakala

**⌘⇧2**'ye bas, ekranın herhangi bir bölgesinin üzerine sürükle; içindeki
metin doğrudan panona gelsin. Videodaki yazı, seçim yaptırmayan bir PDF,
birinin gönderdiği ekran görüntüsü — görebiliyorsan kopyalayabilirsin.
Seçimde QR kod varsa o da çözülür.

Şunlar için birebir:

- bir videodaki ya da birinin sunduğu slayttaki yazı
- seçim yaptırmayan bir PDF
- sohbette sana gönderilen bir ekran görüntüsü
- yoksa elle yeniden yazacağın bir hata penceresi

### 🎯 Akıllı içerik algılama

Clippy panondaki eyleme geçirilebilir içeriği — hem **metinde hem ekran görüntülerinde** — yakalar ve tek dokunuşluk eyleme çevirir:

- **📞 Telefon / ✉️ E-posta / 🔗 URL** — dokun, ara, mail at veya aç
- **📅 Tarihler** — doğrudan Takvim'e ekle
- **📍 Adresler** — Harita'da aç
- **🔒 Hassas veriler** — kredi kartı, IBAN, API key ve TC kimlik algılanır (checksum doğrulamalı); içinde böyle bir veri olan metin öğeleri doğrudan rozetin üzerinden kilitlenebilir

<p align="center">
  <img src="screenshots/28-ocr-badges.png" alt="Ekran görüntüsündeki eyleme geçirilebilir rozetler ve şifreleme önerisi" width="420">
</p>

### Ekran görüntüsü editörü — "Studio"

Yerleşik editörün kendine özgü bir tasarım dili var. Solda araç barı,
ortada canvas, sağda **bağlama duyarlı Inspector** — aktif aracın
özelliklerini veya seçili annotation'ın detaylarını gösterir.

<p align="center">
  <img src="screenshots/14-editor.png" alt="Inspector ile ekran editörü" width="720">
</p>

20+ araç, hepsi canlı yapılandırılabilir:

- 5 ok başı stili + 5 çizgi deseni olan Arrow
- Bold/italic/hizalama, kontrast-duyarlı arka plan, kutu boyutu olan Text
- 3 fırça stili (solid/dashed/marker) olan Pen
- Corner radius, fill mod, gradient olan şekiller
- Arrow/rect/ellipse için el çizimi görünüm veren Sketch modu
- Blur, pixelate, spotlight, pin (numaralı işaret), emoji, magnifier, ruler
- Pixel-doğruluğunda loupe ve 9 renk formatı kopyalama ile Eyedropper
- Efektler: backdrop padding, shadow, corner radius, border, watermark

### Quick Preview overlay

Quick Preview hotkey'ine (varsayılan **⌘⌥V**) her yerden bas, son 10
öğeyi floating panelde gör. `1`-`9` rakamları doğrudan yapıştırır,
`↑↓` gezinir, `esc` kapatır.

<p align="center">
  <img src="screenshots/13-quick-preview.png" alt="Quick Preview overlay" width="380">
</p>

### AI metin dönüşümleri

Herhangi bir pano öğesi üzerinde çalıştır: Summarize, Expand, Fix Grammar,
Translate (30+ dil), Bullet Points, Draft Email, ve kod için Explain,
Add Comments, Find Bugs, Optimize.

Sağlayıcını seç:

- **Apple Intelligence** — macOS 26+'da varsayılan. Tamamen cihazda
  çalışır, API anahtarı yok, kayıt yok, hiçbir şey Mac'inden çıkmaz
- **Ollama** — tamamen lokal, ücretsiz, özel
- **OpenAI**, **Anthropic**, **Google Gemini** — kendi API anahtarın

<p align="center">
  <img src="screenshots/30-apple-intelligence.png" alt="Apple Intelligence seçili AI ayarları — cihaz modeli hazır" width="520">
</p>

Yerleşik metin araçları da var: Base64 encode/decode, case dönüşümü,
JSON format/minify, tekrar eden satırları temizle, satır birleştir.

<p align="center">
  <img src="screenshots/09-ai-menu.png" alt="AI eylemleriyle dönüşüm menüsü" width="340">
</p>

### Dock Preview & App Switcher

Dock'taki herhangi bir uygulamanın üzerine gelince Windows 11 tarzı
thumbnail'ları gör — numaralı klavye ipuçları, inline başlık çubukları,
ve (opsiyonel) 5 FPS canlı streaming ile.

<p align="center">
  <img src="screenshots/17-dock-preview.png" alt="Dock önizleme" width="520">
</p>

### Kendi kendine yazan snippet'ler

Herhangi bir metni bir keyword ile tekrar kullanılabilir snippet olarak
kaydet. Mac'te her yerde `;keyword` yaz — Clippy tetikleyiciyi algılar,
siler ve genişletilmiş içeriği yapıştırır. TextExpander'ın yaptığının
aynısı, yerleşik ve ücretsiz.

<p align="center">
  <img src="screenshots/07-snippets-tab.png" alt="Snippets sekmesi" width="420">
</p>

Her snippet'in kendi detay penceresi var: keyword, uygulama kapsamı,
şablon gövdesi ve canlı kullanım istatistikleri (kaç kez tetiklendi,
son ne zaman kullanıldı).

<p align="center">
  <img src="screenshots/24-snippet-detail.png" alt="Şablon ve kullanım istatistikleri ile snippet detay penceresi" width="640">
</p>

**Dinamik placeholder'lar** — yapıştırma anında otomatik çözülür:

| Placeholder | Neye dönüşür |
|---|---|
| `{{DATE}}` | Bugünün tarihi, `yyyy-MM-dd` |
| `{{TIME}}` | Geçerli saat, `HH:mm:ss` |
| `{{DATETIME}}` | Birleşik, `yyyy-MM-dd HH:mm` |
| `{{UUID}}` | Yeni rastgele UUID |
| `{{CLIPBOARD}}` | En son panodaki metin |
| `{{RANDOM:1-100}}` | Verilen aralıkta rastgele tam sayı |
| `{{FILE:~/notlar.txt}}` | Yerel dosyanın içeriği |
| `{{SHELL:date +%s}}` | Bir shell komutunun çıktısı |
| `{{BENIM_ADIM}}` | Settings → Snippets'te tanımladığın özel değişken |
| `{{;digeri}}` | Başka bir snippet'i keyword'üyle aç (iç içe, 5 seviyeye kadar) |

**Boşluk doldurmalı parametreler** — yapıştırma anında tek süslü
parantezle küçük bir form aç:

```
Merhaba {isim},

{proje:choice:Website,Mobil Uygulama,Danışmanlık} projesi için
#{numara:number} numaralı fatura ekte. Son ödeme tarihi: {tarih:date}.

{imza=Saygılarımla,\nMehmet}
```

`;fatura` yazınca metin kutusu, sayı girişi, dropdown, tarih seçici ve
önceden doldurulmuş imzayla kısa bir dialog açılır. Alt kısımdaki
canlı **Preview** sen doldururken final metni gösterir. **Paste**'e
bas — her placeholder yerine değer konulup odaklanmış uygulamaya
yapıştırılır.

<p align="center">
  <img src="screenshots/25-snippet-parameter-dialog.png" alt="Canlı önizlemeli parametre giriş dialog'u" width="440">
</p>

Desteklenen parametre tipleri:
`{isim}`, `{isim:text}`, `{isim:number}`, `{isim:date}`, `{isim:time}`,
`{isim:choice:A,B,C}`, ayrıca herhangi birine default değer vermek için
`{isim=default}`.

**Global değişkenler** — yeniden kullanılabilir placeholder'ları tek
seferlik **Settings → Snippets → Variables** içinde tanımla
(`{{MY_NAME}}`, `{{MY_EMAIL}}`, `{{MY_COMPANY}}` …) ve her snippet'ten
referans ver. Bir değişkeni değiştir, tüm snippet'ler yeni değeri
otomatik alır.

<p align="center">
  <img src="screenshots/26-snippet-variables.png" alt="Settings'te özel snippet değişkenleri" width="640">
</p>

**Uygulama bazlı kapsam** — bir snippet'i belirli uygulamalara bağla
(ör. Mail + Outlook) ki `;imza` sadece istediğin yerde tetiklensin.

**İç içe kompozisyon** — küçük snippet'lerden daha uzun şablonlar kur
(`{{;selamlama}}` + `{{;imza}}` bir e-posta gövdesinin içinde).

**Kullanım takibi** — Clippy her snippet'in kaç kez tetiklendiğini tutar,
detail inspector'dan güçlü kullananlarını bir bakışta görürsün.

### Canlı arama

Yazarken anında filtreler. Placeholder aktif sekmeye göre değişir
(Search clipboard… / Search snippets… / Search images…) — ne
aradığını her zaman bilirsin.

<p align="center">
  <img src="screenshots/03-search.png" alt="Canlı arama filtresi" width="420">
</p>

### Pinli & yıldızlı

Pinli öğeler Recent akışının üstünde kalıcı olarak duruyor — önemli
şeyleri kaybetmek imkansız. Hassas girişler için Clippy'nin
**Encrypted content** öğeleri de pinlenebiliyor.

<p align="center">
  <img src="screenshots/04-pinned.png" alt="Şifreli öğe ile pinli bölüm" width="420">
</p>

Uzun süre saklamak istediğin şeyleri yıldızla, Starred sekmesinden sadece
onları gör.

<p align="center">
  <img src="screenshots/05-starred.png" alt="Starred sekmesi" width="420">
</p>

### İçerik türü filtreleri

Üstteki sekmeler listeyi tek bir içerik türüne daraltır — All,
**Images**, Snippets, Starred.

<p align="center">
  <img src="screenshots/06-images-tab.png" alt="Sadece görseller sekmesi" width="420">
</p>

### Sağ tık güç menüsü

Her kartın zengin bir context menüsü var: copy, paste, share, renk
formatı dönüştür, yıldızla, pinle, şifrele, görselleri birleştir, sil.

<p align="center">
  <img src="screenshots/08-context-menu.png" alt="Sağ tık menüsü" width="360">
</p>

### Detay penceresi — action rail + inspector

Herhangi bir öğeye tıkla → detay penceresi açılır. Sol: kalıcı action
rail (yıldız, pin, şifrele, paylaş, sil). Orta: zengin editör. Sağ:
bağlama duyarlı inspector (keyword, uygulama scope'u, kullanım
istatistikleri).

<p align="center">
  <img src="screenshots/10-detail-url.png" alt="URL detay penceresi" width="520">
</p>

Farklı içerik türleri farklı muamele görüyor — JSON için ağaç görünümü,
"Valid JSON" rozeti ve Raw toggle'ı var.

<p align="center">
  <img src="screenshots/11-detail-json.png" alt="JSON detay görünümü" width="520">
</p>

Renkler için özel bir kart: parlayan swatch + tek tıkla HEX, RGB, HSL
arasında dönüştüren Copy menüsü.

<p align="center">
  <img src="screenshots/12-detail-color.png" alt="Renk detay görünümü" width="520">
</p>

### 🏷 Otomatik başlıklar

Her öğe kısa ve okunabilir bir başlık alır; geçmişin bir bakışta taranır,
bir URL'nin ilk 40 karakterine bakmak zorunda kalmazsın. Başlıklar
aranabilir ve **Ayarlar → Özellikler**'den tamamen kapatılabilir.

### 🔤 Live Text

Herhangi bir ekran görüntüsünü detay penceresinde aç ve metni **doğrudan görselin üzerinde** seç — tıpkı Fotoğraflar gibi. Kopyala, linklere dokun, tamam. Dil bayrakları neyi algıladığını bir bakışta gösterir.

<p align="center">
  <img src="screenshots/29-live-text.png" alt="Ekran görüntüsünde Live Text ile metin seçimi" width="640">
</p>

<p align="center">
  <img src="screenshots/31-language-badge.png" alt="Algılanan dil bayraklarıyla etiketlenmiş ekran görüntüleri" width="420">
</p>

### 🧩 Şablonlar

Clippy aynı *biçimdeki* metni tekrar tekrar kopyaladığını fark eder —
fatura satırları, ticket referansları, standup notları — ve değişken
parçaları doldurulmuş bir şablona dönüştürmeyi önerir. Hiçbir şey
kaydedilmeden öneriyi gözden geçirirsin; kapattığında Clippy sesini keser.

Örneğin şunlardan birkaçını kopyaladıktan sonra:

```
INV-2026-0142 · Acme Ltd · €1,240.00 · due 2026-08-15
INV-2026-0143 · Globex · €880.00 · due 2026-08-18
```

Clippy, değişen parçaları alana dönüştürülmüş bir şablon önerir:

```
INV-{numara} · {firma} · €{tutar} · due {tarih}
```

### 📱 Telefona gönder

Herhangi bir linke sağ tıkla → **Telefona gönder**. Bir QR kodu çıkar,
kamerayı tut, link orada açılsın. Eşleştirme yok, hesap yok, ağ üzerinden
gidiş-dönüş yok.

<p align="center">
  <img src="screenshots/35-send-to-phone.png" alt="Linki telefona göndermek için QR kodu" width="420">
</p>

### Dosya dönüştürücü

Dosyaları sürükle, çıktı formatlarını seç, toplu dönüştür:

- **Görsel:** PNG, JPEG, TIFF, BMP, GIF, HEIC, WEBP, PDF
- **Belge:** RTF, HTML, TXT, PDF, Markdown, DOCX
- **Ses:** M4A, WAV, AAC, AIFF, MP3, FLAC, CAF
- **Video:** MOV, MP4, M4V, AVI
- **Veri:** JSON, YAML, XML, CSV, PLIST

<p align="center">
  <img src="screenshots/16-file-converter.png" alt="Dosya dönüştürücü" width="640">
</p>

### Shelf

Uygulamalar arası elinin altında tutmak istediğin dosyalar için özel bir
çekmece — indirilenler, ekler, mockup'lar, PDF'ler. Dosyaları her
yerden Shelf'e sürükle; gerektiğinde geri çek. Tür rozetleriyle
(PDF / ZIP / folder / görsel boyutu) ve toplu eylemlerle listelenir.

<p align="center">
  <img src="screenshots/15-shelf.png" alt="Shelf penceresi" width="520">
</p>

---

### 🌍 Dil rozetleri

Ekran görüntüleri, Clippy'nin içlerinde tespit ettiği dilin bayrağıyla
etiketlenir (🇹🇷 🇺🇸 🇯🇵 …).

<p align="center">
  <img src="screenshots/31-language-badge.png" alt="Ekran görüntüsünde dil rozeti" width="420">
</p>

## Ayarlar

Her şey tek bir NavigationSplitView tabanlı Settings penceresinden
yapılandırılabilir — General, Features, AI, Shortcuts, Snippets, Windows,
Privacy, About.

### General

Açılışta başlat, tema, popover boyutu, görünür sekmeler, auto-update
kontrolleri.

<p align="center">
  <img src="screenshots/19-settings-general.png" alt="Settings → General" width="520">
</p>

### Features

İnce ayar: otomatik kod algılama, içerik algılama, duplicate atla,
kaynak-uygulama takibi, ekran editörü, OCR, dosya dönüştürücü, shelf,
Quick Preview.

<p align="center">
  <img src="screenshots/20-settings-features.png" alt="Settings → Features" width="520">
</p>

### AI

Sağlayıcı seç (Ollama, OpenAI, Anthropic, Google Gemini), API key
yapıştır, model seç, bağlantıyı test et. Aşağıdaki available actions
Clippy'nin kartlarında tam olarak ne sunacağını söyler.

<p align="center">
  <img src="screenshots/21-settings-ai.png" alt="Settings → AI" width="520">
</p>

### Shortcuts

Her kısayolu yeniden bağla — Show/Hide, Paste Selected, Quick Preview,
Sequential Copy/Paste, Clear Queue, Screenshot, App Switcher.

<p align="center">
  <img src="screenshots/22-settings-shortcuts.png" alt="Settings → Shortcuts" width="520">
</p>

### Windows (Dock Preview)

Dock Preview'ı ayarla: animasyon stili, önizleme boyutu, hover delay,
trackpad gestures, pencere cache, max cache boyutu.

<p align="center">
  <img src="screenshots/23-settings-windows.png" alt="Settings → Windows" width="520">
</p>

---

## Klavye kısayolları

Hepsi **Settings → Shortcuts**'tan değiştirilebilir.

| Eylem | Varsayılan |
|---|---|
| Clippy popover'ını aç/kapa | `⌘⇧V` |
| Quick Preview overlay | `⌘⌥V` |
| Seçilileri hepsini yapıştır | `⌘⏎` |
| Sequential Copy | `⌘⇧C` |
| Sequential Paste | `⌘⇧V` (override) |
| Ekran görüntüsü al | `⌘⇧S` |
| Ekrandan metin yakala | `⌘⇧2` |
| App Switcher | `⌘⇥` (etkinse) |

### Popover içinde

| Eylem | Tuş |
|---|---|
| Geçmişte gezin | `↑` `↓` |
| Seçili öğeyi yapıştır | `⏎` |
| 1–9 arası öğeyi doğrudan yapıştır | `⌘1`–`⌘9` |
| Arama ve liste arasında odak değiştir | `⇥` |
| Kapat | `esc` |

Popover açıldığında arama odağı kapmaz, bu yüzden numara kısayolları
Clippy görünür görünmez çalışır.

Quick Preview overlay'in kendi nav tuşları var — `1`-`9` ile yapıştır,
`↑↓` gezin, `esc` ile kapat.

---

## Gizlilik

Clippy her şeyi Mac'inde, kullanıcı hesabının altında, CoreData'da saklar.

- **Ağ çağrısı yok**, şunlar hariç:
  - Opsiyonel AI dönüşümler (sadece sen aktifleştirirsen ve sadece
    seçtiğin sağlayıcıya — Ollama tamamen lokal)
  - `raw.githubusercontent.com/yarasaa/Clippy`'e auto-update kontrolleri
- **Analitik, telemetri veya hesap sistemi yok**
- **Kaynak uygulama takibi** Settings → Features'tan kapatılabilir
- **Kilitli öğeler** — bir metin girdisini kilitlediğinde içeriği diskte
  AES-GCM ile şifrelenir; anahtar Mac'inin Keychain'inde durur.
  Görüntülemek, kopyalamak, yapıştırmak veya paylaşmak önce Touch ID (ya da
  giriş parolan) ister. Bu sormayı kapatabilir ya da bir doğrulamayı beş
  dakikaya kadar geçerli kılabilirsin — Ayarlar → Gizlilik. Şifreleme her
  iki durumda da açık kalır. Bir görseli kilitlemek yalnızca veritabanı
  satırını değil, resim dosyasının kendisini şifreler — diskteki dosya
  okunamaz hale gelir ve küçük resmi hiçbir yerde saklanmaz.

---

## Kurulum

**Clippy.app**'ı Uygulamalar klasörüne sürükleyip açtığında kısa bir
onboarding kurulumda sana yol gösterir.

<p align="center">
  <img src="screenshots/18-onboarding.png" alt="Onboarding" width="420">
</p>
