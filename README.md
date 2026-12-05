# Nodrium OS

**Proje Durumu:** Sonlandırıldı (Discontinued / Arşivlendi)  
**Web Sitesi:** [nodrium.vercel.app](https://nodrium.vercel.app)  
**Lisans:** GPL-3.0

Nodrium OS, Arch Linux temel alınarak geliştirilen; performans, esneklik ve donanıma özel optimizasyon sunmayı hedefleyen bağımsız bir masaüstü Linux dağıtımı projesiydi.

Projenin temel amacı; kullanıcının işlemci mimarisine (x86-64-v2/v3/v4) göre otomatik çekirdek ve depo seçimi yapan, gereksiz katmanlardan arındırılmış sade bir KDE Plasma deneyimi sunmaktı.

## Projenin Sonlandırılması

Nodrium OS, genel kullanıma sunulmadan geliştirme aşamasında sonlandırılmış ve salt okunur (read-only) arşiv statüsüne alınmıştır. Bu depo üzerinden **Pull Request veya hata bildirimi kabul edilmemektedir.**

Bu karar, proje sürecinde edinilen birikimi daha farklı ve yeni bir işletim sistemi projesine aktarma isteği doğrultusunda alınmıştır. Geliştirme süreci boyunca dağıtım mimarisi, Archiso ile canlı ortam oluşturma, özel kurulum sihirbazı geliştirme ve paket yönetimi konularında önemli deneyimler kazanılmıştır.

## Teknik Mimari ve Öne Çıkanlar

Projede geliştirilen ve arşivlenen temel bileşenler şunlardır:

* **Taban ve Depolar:** Arch Linux tabanı üzerine kurulu, işlemci yönerge setine göre otomatik yapılandırılan ALHP (`x86-64-v2/v3/v4`) depoları ve `DEOX` topluluk paket yöneticisi.
* **Çekirdek ve Performans:** Donanım seviyesine uygun kurulan `linux-zen` çekirdeği ve düşük gecikme odaklı BORE zamanlayıcı.
* **Masaüstü Ortamı:** Wayland tabanlı, özelleştirilmiş ve gereksiz bileşenlerden arındırılmış KDE Plasma.
* **Özel Kurulum Sihirbazı (`nodrium-installer`):** PyQt6 ile yazılmış, 4 adımlı (Disk, Sistem, Plan, Kurulum) dual-boot dostu kurulum arayüzü.

## Depo İçeriği ve Derleme

Bu depo, Nodrium OS'nin son çalışan geliştirme sürümünü ve ISO derleme altyapısını barındırır:

* İşletim sisteminin kaynak kodları ve sistem yapılandırmaları (`/etc/skel`, Pacman ayarları vb.)
* Archiso yapılandırmaları ve Live ISO oluşturma betikleri
* `nodrium-installer` kaynak kodları
* Derleme komutları ve otomasyon araçları

> **Not:** Kaynak kodların indirme boyutu yaklaşık 400-500 MB civarındadır; ancak ISO derleme ve önbellek (cache) işlemleri için sisteminizde en az 3-4 GB boş alan bulundurmanız önerilir. Projeyi GPL-3.0 lisansı kapsamında çatallayabilir (fork), adını/logosunu değiştirebilir ve kendi projelerinizde kullanabilirsiniz.
