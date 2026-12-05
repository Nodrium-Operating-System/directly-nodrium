# nodrium-installer — kurulum sihirbazı paketi

Nodrium OS kurulum sihirbazı (PyQt6) burada **paket** olarak durur; `airootfs/`
altında ham dosya olarak tutulmaz. Nedeni:

- Sihirbazın DEOX kataloğundan **güncelleme alabilmesi** için gerçek bir
  `.pkg.tar.zst` olması gerekir.
- `pacman`, aynı dosya hem airootfs'te hem pakette varsa
  "exists in filesystem" hatası verir.

## Dosyalar

| Dosya | Kurulduğu yer |
|---|---|
| `nodrium-installer` | `/usr/bin/nodrium-installer` |
| `nodrium-installer-launch` | `/usr/bin/nodrium-installer-launch` |
| `nodrium-installer.desktop` | `/usr/share/applications/nodrium-installer.desktop` |
| `nodrium-logo.png` | `/usr/share/pixmaps/` + `/usr/share/icons/hicolor/256x256/apps/` |

## Paket üretimi

```bash
cd packaging/nodrium-installer
makepkg -f
cp nodrium-installer-*.pkg.tar.zst ../../airootfs/usr/share/nodrium/cache/
```

Önbellekteki paket `repo-add` ile `[nodrium-local]` deposuna girer:

- **Canlı ISO**: `customize_airootfs.sh` → `pacman -U` (çevrimdışı)
- **Hedef sistem**: `nodrium-installer` → `pacstrap` + `BASE_PACKAGES`
- **Güncelleme**: DEOX kataloğu → `deox -S nodrium-installer`

## Bağımlılıklar

`depends=('glibc' 'python')`. PyQt6/Qt6 kütüphaneleri **optdepend**'dir:
DEOX kurulumu `pacman -U` ile çalışır ve pacman eksik bağımlılıkta kurulumu
tümüyle reddeder. Nodrium'un kendi sisteminde bu kütüphaneler `BASE_PACKAGES`
ve `packages.x86_64` ile zaten kuruludur.

## dx_pkg ile ilişki

Depo kökündeki `dx_pkg` dosyasında `nodrium-installer` satırı vardır. Bu satır
her derlemede uygulanır; yeni sürüm DEOX'a yüklendiğinde güncelleme kendiliğinden
alınır.

## Sürüm yükseltme

1. `nodrium-installer` içindeki `VERSION` sabitini artırın.
2. `PKGBUILD` içindeki `pkgver` değerini aynı yapın.
3. `makepkg -f` → çıkan paketi önbelleğe ve DEOX yükleme klasörüne kopyalayın.
