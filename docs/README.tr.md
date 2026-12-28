# Clippy for Mac

**Ekran görüntülerini okuyan pano yöneticisi.**
Ne kopyalarsan kopyala, sonra yine bul; sadece bir resimde gördüğün metni bile.
Ücretsiz, açık kaynak ve kopyaladığın hiçbir şey Mac'inden çıkmaz.

<p align="center">
  <img src="screenshots/01-main-popover.png" alt="Clippy'nin menü çubuğundaki pano geçmişi" width="420">
</p>

<p align="center">
  <a href="https://github.com/yarasaa/Clippy/releases/latest">
    <img src="https://img.shields.io/github/v/release/yarasaa/Clippy?label=indir&style=flat-square&color=E8833A" alt="Son sürüm">
  </a>
  <a href="https://github.com/yarasaa/Clippy/blob/main/LICENSE">
    <img src="https://img.shields.io/github/license/yarasaa/Clippy?style=flat-square&color=E8833A" alt="Lisans">
  </a>
  <img src="https://img.shields.io/badge/macOS-13%2B-E8833A?style=flat-square" alt="macOS 13+">
  <a href="https://buymeacoffee.com/12hrsofficp">
    <img src="https://img.shields.io/badge/kahve-ısmarla-E8833A?style=flat-square" alt="Kahve ısmarla">
  </a>
</p>

<p align="center">
  <a href="https://github.com/yarasaa/Clippy/releases/latest"><b>Mac için indir</b></a>
  · Ücretsiz · macOS 13 ve üstü · Developer ID ile imzalı, Apple onaylı
</p>

**🌐** [English](../README.md) · [Türkçe](README.tr.md) · [日本語](README.ja.md) · [简体中文](README.zh.md)

---

## Neden Clippy?

### 🔍 Ekran görüntülerinin içinde ara

Kopyaladığın her görsel, Apple Vision ile Mac'inde, 30'dan fazla dilde
okunur. Sadece bir ekran görüntüsünde, bir hata penceresinde ya da bir
slaytta gördüğün bir kelimeyi ara, hemen karşına gelsin.

<p align="center">
  <img src="screenshots/27-searchable-ocr.png" alt="Ekran görüntülerini içlerindeki metne göre arama" width="420">
</p>

### 🖍 Paylaşmadan önce gizli bilgileri yakala

Clippy kart numaralarını, IBAN'ları ve API anahtarlarını hem metinde hem
ekran görüntülerinde fark eder. Kart numaraları ve IBAN'lar gerçek doğrulama
haneleriyle kontrol edilir, böylece rastgele rakamlar işaretlenmez. Bir ekran
görüntüsünü editörde açtığında Clippy bulduklarını gösterir ve hepsini tek
tıkla düz siyah kutularla kapatır.

<p align="center">
  <img src="screenshots/28-ocr-badges.png" alt="Ekran görüntüsünde bulunan hassas veriler" width="420">
</p>

### 💬 Panona soru sor

> *"o telefon numarası neydi"* · *"dün kopyaladığım link"* · *"pinlediklerim"*

Clippy kastettiğin öğeyi bulur ve cevabı, dayandığı öğelerle birlikte
gösterir. Numaralar, linkler ve adresler kopyaladığın metinden birebir alınır,
bir modele yeniden yazdırılmaz. macOS 26'da Apple Intelligence ile tamamen
cihazda çalışır; Ollama ya da kendi API anahtarınla da kullanabilirsin.

<p align="center">
  <img src="screenshots/32-ask.png" alt="Clippy'ye pano geçmişi hakkında soru sorma" width="420">
</p>

---

## Ayrıca içinde

- ✍️ **Ekran görüntüsü editörü**: 20'den fazla açıklama aracı
- ⚡ **Quick Preview**: tek kısayolla, yüzen bir pencereden son öğelerini yapıştır
- ✨ **AI dönüşümleri**: özetle, çevir, dilbilgisini düzelt, kodu ya da bir hata ekran görüntüsünü açıkla
- 🧩 **Kendi kendine yazan snippet'ler**: anahtar kelimesini yazınca metin kendiliğinden gelir
- 🔎 **Ekrandan metin yakala**: ⌘⇧2'ye bas, ekranın herhangi bir yerini sürükleyerek seç, metni al
- 🪟 **Dock Preview ve App Switcher**: Dock ve ⌘⇥ için pencere küçük resimleri
- 🔐 **Kilitli öğeler**: diskte şifreli, Touch ID ile açılır
- 📌 **Ekrana sabitle**: herhangi bir görseli diğer pencerelerin üstünde tut
- 📐 Şablonlar · 🏷 Otomatik başlıklar · 🔤 Live Text · 📱 Telefona gönder · 🗂 Dosya dönüştürücü · 📦 Shelf

| Ekran görüntüsü editörü | Quick Preview | Dock Preview |
|:---:|:---:|:---:|
| <img src="screenshots/14-editor.png" alt="Ekran görüntüsü editörü" width="260"> | <img src="screenshots/13-quick-preview.png" alt="Quick Preview penceresi" width="260"> | <img src="screenshots/17-dock-preview.png" alt="Dock Preview küçük resimleri" width="260"> |

**Tüm özellikler ayrıntısıyla → [FEATURES.tr.md](FEATURES.tr.md)**

---

## Kurulum

1. En son `.dmg`'yi **[Releases](https://github.com/yarasaa/Clippy/releases/latest)** sayfasından indir.
2. Aç ve **Clippy.app**'ı **Uygulamalar** klasörüne sürükle.
3. Clippy'yi başlat. Kısa bir onboarding kurulumda sana yol gösterir.

Clippy, Developer ID ile imzalıdır ve Apple tarafından onaylanmıştır
(notarized). Güncellemeler uygulamanın içinden [Sparkle](https://sparkle-project.org/)
ile gelir ve kriptografik olarak imzalıdır; böylece senin kopyanı yalnızca
gerçek Clippy güncelleyebilir. Hemen kontrol etmek için:
**Settings → General → Check Now**.

<details>
<summary>Kaynaktan derle</summary>

```bash
git clone https://github.com/yarasaa/Clippy.git
cd Clippy
open Clippy.xcodeproj
# Xcode'da Product → Run (⌘R)
```

Gereksinimler: macOS 13+, Xcode 16+, Swift 5.9+.

</details>

---

## Clippy neden izin ister?

| İzin | Clippy ne için kullanır | Vermezsen |
|---|---|---|
| **Erişilebilirlik** | Kullandığın uygulamaya yapıştırmak, anahtar kelimesini yazdığında snippet'i yazmak ve Dock Preview | Geçmişine yine göz atabilir, arayabilir ve kopyalayabilirsin. Clippy yalnızca senin yerine yapıştıramaz ve yazamaz |
| **Ekran Kaydı** | Ekran görüntüsü almak, ekrandan metin yakalamak ve canlı pencere önizlemeleri | Geri kalan her şey çalışır. Bu özellikler kapalı kalır |

---

## Gizlilik

Clippy'nin sakladığı her şey Mac'inde, kendi kullanıcı hesabının altında kalır.

- **Hesap yok, analitik yok, telemetri yok.**
- **İnternet yalnızca** güncelleme kontrolleri ve senin açtığın AI sağlayıcıları
  için kullanılır. Apple Intelligence ve Ollama yerel çalışır. Sözümüze güvenmek
  zorunda değilsin: uygulamada ağ isteği yapan tek dosya
  [`AIService.swift`](../Clippy/Managers/AI/AIService.swift).
- **Kilitli öğeler** diskte, Keychain'inde tutulan bir anahtarla AES-GCM ile
  şifrelenir. Birini görüntülemek, kopyalamak ya da yapıştırmak Touch ID'ni
  veya parolanı ister.

---

## Klavye kısayolları

Hepsi **Settings → Shortcuts** bölümünden değiştirilebilir.

| Eylem | Varsayılan |
|---|---|
| Clippy'yi aç/kapat | `⌘⇧V` |
| Quick Preview | `⌘⌥V` |
| Ekran görüntüsü al | `⌘⇧S` |
| Ekrandan metin yakala | `⌘⇧2` |
| Sequential Copy | `⌘⇧C` |
| App Switcher | `⌘⇥` (etkinse) |

Geçmişte: `↑` `↓` ile gezin, `⏎` ile yapıştır, `⌘1`–`⌘9` ile bir öğeyi doğrudan yapıştır, `esc` ile kapat.

---

## Katkı

Hata bildirimleri ve fikirler: [GitHub Issues](https://github.com/yarasaa/Clippy/issues).
Kod: fork'la, branch aç ve `main`'e PR gönder. Büyük değişiklikler için önce bir issue aç.

## Destek ol

Clippy işini kolaylaştırıyorsa, bir kahve devam etmesine yardım eder:
[buymeacoffee.com/12hrsofficp](https://buymeacoffee.com/12hrsofficp)

[Sparkle](https://sparkle-project.org/) ve [HotKey](https://github.com/soffes/HotKey) ile geliştirildi.

## Lisans

Clippy, [MIT Lisansı](../LICENSE) ile açık kaynaktır.

Copyright (c) 2025 Mehmet Akbaba
