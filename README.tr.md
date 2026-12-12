<div align="center">

<img src="docs/brand/readme-banner.tr.svg" width="100%" alt="Nurturia — Bitkilerinle birlikte büyü">

<br>

[![iOS](https://img.shields.io/badge/iOS-17%2B-000000?logo=apple&logoColor=white)](https://www.apple.com/ios/)
[![SwiftUI](https://img.shields.io/badge/SwiftUI-Native-F05138?logo=swift&logoColor=white)](https://developer.apple.com/swiftui/)
[![Release](https://img.shields.io/github/v/release/2xytalha/Nurturia?color=416B50)](https://github.com/2xytalha/Nurturia/releases/latest)
[![Build](https://github.com/2xytalha/Nurturia/actions/workflows/ios-build.yml/badge.svg)](https://github.com/2xytalha/Nurturia/actions/workflows/ios-build.yml)

[Son sürümü indir](https://github.com/2xytalha/Nurturia/releases/latest) · [Sürüm notları](CHANGELOG.md) · [English](README.md)

</div>

## Nurturia nedir?

Nurturia bitkilerini, bakım takvimini ve büyüme anılarını doğal, sakin bir arayüzde bir araya getirir. Bugün hangi bitkinin ilgiye ihtiyacı olduğunu gör, bakımını kaydet ve bahçenin zaman içindeki gelişimini takip et.

**Üyelik yok. Abonelik yok. Reklam yok. Analiz ve takip sistemi yok.** Bahçe verileri cihazında saklanır; temel özellikler çevrimdışı çalışır.

## Günlük kullanım

| Ekran | Yapabileceklerin |
| :--- | :--- |
| Bugün | Toprak kontrollerini, bakım görevlerini, sabitlenen bitkileri ve bahçe hareketlerini gör. |
| Bitkilerim | Odalara göre düzenle, ara, filtrele, favorile ve sabitle. |
| Bitki detayları | Sulama, fotoğraf, boy, not ve tekrarlanan bakımları kaydet; bildirimleri yönet. |
| Takvim | Planlanan ve tamamlanan bakımları tarihe göre incele. |
| Ayarlar | Dil ve ölçü birimini seç, bildirimleri düzenle, yedek al ve geri yükle. |

Nurturia doğrudan sulama emri değil, **toprağı kontrol etme hatırlatması** verir. Aralıkları bitkine ve ortamına göre değiştir; uyarlanabilir aralıklar kaydettiğin gözlemleri kullanır.

## Özellikler

### Bitki bakımı ve düzenleme
- Düzenlenebilir toprak kontrol aralıkları, uyarlanabilir planlama ve isteğe bağlı mevsimsel ayarlama.
- Gübreleme, budama, saksı değiştirme, temizleme, döndürme ve özel tekrarlanan görevler.
- Gruplandırılmış yerel bildirimler, bitkiye özel bildirimler, tatil modu ve geçici bakım duraklatma.
- Odalar, kişisel etiketler, favoriler, sabitlenen bitkiler, satın alma tarihi ve manuel sağlık gözlemleri.
- İstek listesi, arşiv, arama ve toplu toprak kontrolü planlama.
- **172 bitki kaydı** bulunan çevrimdışı kütüphane, bakım bilgileri ve yedi belirti için kontrol rehberi. Öneriler bilgilendirme amaçlıdır; teşhis veya tür bazında doğrulanmış bakım reçetesi değildir.

### Büyüme günlüğü ve istatistikler
- Sulama geçmişi, ölçülen su miktarları, boy ölçümleri ve düzenlenebilir bakım kayıtları.
- Kamera ve fotoğraf günlüğü, aylık filtre, yan yana fotoğraf karşılaştırma ve sessiz büyüme videoları.
- 7, 30, 90 gün veya tüm zamanlar için bahçe ve bitki bazında istatistikler.
- Bakım grafikleri, ölçülen su toplamları, oda dağılımları ve paylaşılabilir bahçe/bitki kartları.
- Eşleşen bitkiyi bulmak için yerel QR etiketleri; QR kodları bahçe kayıtlarını içermez.

### iPhone için tasarlandı
- Native SwiftUI, doğal renkli kartlar, açık/koyu görünüm ve titreşim geri bildirimi.
- iOS 26 ve üzerinde gerçek Liquid Glass navigasyon; eski sistemlerde materyal tabanlı görünüm.
- Koyu ve renk tonlu ikon varlıkları; destek iOS ve imzalama yöntemine bağlıdır.
- Metrik ve ABD ölçü birimi seçenekleri, uygulama içinden dil seçimi ve Arapça sağdan sola düzen.
- Fotoğraflı yerel JSON yedekleri, isteğe bağlı otomatik yerel yedek, CSV dışa aktarma ve aylık yedek hatırlatması.

## Desteklenen diller

Türkçe, İngilizce, Almanca, Fransızca, İspanyolca, İtalyanca, Portekizce, Rusça, Japonca, Korece, Çince ve Arapça.

12 dil seçeneği bulunur. Türkçe ve İngilizce ana dillerdir; diğer dillerde çevrilmemiş metinler İngilizce gösterilir.

## Sideloading (kurulum)

Nurturia iOS 17 ve üzeri iPhone'ları destekler. Native Liquid Glass için iOS 26 veya üzeri gerekir.

### Kaynağı ekle (önerilen)

AltStore Classic veya SideStore içinde **Sources / Kaynaklar → +** bölümüne aşağıdaki ortak **2xytalha** kaynak adresini ekle. SwipeClean, Nurturia ve ileride kataloğa eklenecek uygulamalar tek yerde görünür; yayınlanan yeni IPA sürümleri katalogda otomatik güncellenir.

```text
https://raw.githubusercontent.com/2xytalha/my-webpage/main/sideload/source.json
```

[Ortak kaynak dosyası](https://raw.githubusercontent.com/2xytalha/my-webpage/main/sideload/source.json) · [Katalog bilgileri](https://github.com/2xytalha/my-webpage/tree/main/sideload)

Daha önce yalnızca SwipeClean kaynağını eklediysen, yeni ortak kaynağa geçerken eski kaynağı kaldırabilirsin; uygulamayı silmen gerekmez. Bu kaynak AltStore PAL için değildir.

### IPA dosyasını manuel kur

1. [Son sürüm](https://github.com/2xytalha/Nurturia/releases/latest) sayfasından imzasız IPA dosyasını indir.
2. Geçerli sertifika ve uyumlu provisioning profiliyle imzala veya [AltStore Classic](https://altstore.io/) / [SideStore](https://sidestore.io/) gibi uygun bir sideloading aracıyla içe aktar.
3. iPhone'a kur. Bildirim ve kamera özelliklerini kullanmak istiyorsan gerekli izinleri ver.

IPA imzasızdır, ARM64 mimarisinde gerçek iPhone için derlenir; App Store veya simülatör paketi değildir. Güncellemelerde verilerin korunması için aynı Bundle ID ve uyumlu imzalama yapılandırmasını kullan.

## Yedekleme ve eski sürümden geçiş

**PlantCare 0.x kullanıyor musun?** Nurturia 1.x, `com.talhaates.nurturia` paket kimliğiyle eski uygulamadan ayrı kurulur.

1. Eski uygulamadan JSON yedeğini Dosyalar veya iCloud Drive'a kaydet.
2. Nurturia 1.0.2 veya üzerini kur ve yedekleme ekranını aç.
3. JSON dosyasını seç. Boş bahçeye geçerli gerçek bitki kayıtları otomatik aktarılır. Mevcut bahçede yeni kayıtları ekleyebilir, eşleşen kayıtları da geri yükleyebilir veya tüm bahçeyi değiştirmeyi onaylayabilirsin.
4. Bitkileri, bakım geçmişini ve fotoğrafları doğrulamadan eski uygulamayı silme.

Yedek bahçe kayıtlarını ve fotoğrafları içerir; tüm ayarları içermez. JSON şifrelenmez (100 MB sınırı); güvenli sakla. CSV tablolar içindir, geri yükleme için değildir. Eski yapay test kayıtları varsayılan olarak hariç tutulur; isteğe bağlı normal bitkiye dönüştürülerek aktarılabilir.

Dosyalar/iCloud Drive'a manuel yedekleme **otomatik bulut senkronizasyonu değildir**.

## Kaynak koddan derleme

Xcode 26 kurulu macOS ortamında:

```bash
git clone https://github.com/2xytalha/Nurturia.git
cd Nurturia
open PlantCare.xcodeproj
```

Gerçek cihazda kurulum için Xcode'da imzalama takımı ve provisioning ayarlarını seç. Proje ve scheme içinde tarihsel PlantCare adı korunmuştur.

Model testlerini çalıştırmak için:

```bash
swiftc PlantCare/Models.swift Tests/CoreTests.swift -o /tmp/nurturia-tests
/tmp/nurturia-tests
```

[GitHub Actions](.github/workflows/ios-build.yml) model testlerini, marka ve gizlilik kaynağı kontrollerini çalıştırır; iOS 26 SDK ile derler ve ARM64 imzasız IPA'yı doğrulayarak paketler. Otomatik testler gerçek cihaz testinin yerine geçmez.

## Gizlilik

Bahçe kayıtları, fotoğraflar ve ayarlar cihazda kalır. Uygulamanın sunucusu, reklam veya analiz hizmeti yoktur. Dış dosyalar ve bağlantılar hedef hizmetin ve sistemin ayarlarına tabidir. Paylaşım ve dışa aktarma senin kontrolündedir.

[Gizlilik politikası](PRIVACY.md) · [Kullanım rehberi](docs/USER-GUIDE.md) · [Bakım kaynakları](docs/CARE-SOURCES.md) · [Marka kimliği](docs/brand/README.md)

## Geri bildirim

Hataları ve önerileri [GitHub Issues](https://github.com/2xytalha/Nurturia/issues) üzerinden paylaş. iOS sürümünü, uygulama sürümünü ve sorunu tekrarlama adımlarını belirt. Özel bitki fotoğraflarını, yedek dosyalarını veya imzalama bilgilerini herkese açık olarak paylaşma.

## Geliştirici

**Talha Ateş**

[GitHub](https://github.com/2xytalha) · [Web sitesi](https://talhaates.qd.je)

---

<div align="center">iPhone için geliştirildi. Her gün biraz bakım. 🌿</div>
