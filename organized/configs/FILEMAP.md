# 🗂 Nodrium OS Dosya Haritası

Bu belge projenin **gerçek, çalışır** dosyalarını listeler.

```
nodrium-os/
├── profiledef.sh              # Archiso profili (NODRIUM_OS etiketi, izinler)
├── packages.x86_64            # Canlı ISO paket listesi (kategorili, 151 paket)
├── pacman.conf                # ISO derleme sırasındaki depo tanımları
├── build.sh                   # ISO derleme betiği
├── README.md / BUILDING.md / INSTALL.md
├── CUSTOMIZATION.md / CONTRIBUTING.md / TESTING.md / FILEMAP.md
│
├── efiboot/loader/entries/nodrium.conf   # UEFI önyükleme girdisi (linux-zen)
├── syslinux/syslinux.cfg                 # BIOS önyükleme menüsü (linux-zen)
├── grub/grub.cfg                         # ISO GRUB menüsü (linux-zen)
│
└── airootfs/
    ├── etc/
    │   ├── hostname                       # nodrium
    │   ├── hosts / locale.conf            # LANG=tr_TR.UTF-8
    │   ├── locale.gen                     # tr, en
    │   ├── vconsole.conf                  # KEYMAP=trq
    │   ├── os-release                     # Nodrium OS (tek doğruluk kaynağı)
    │   ├── lsb-release
    │   ├── mkinitcpio.conf                # zstd + archiso kancaları
    │   ├── pacman.d/mirrorlist
    │   ├── nodrium-pacman.conf            # [nodrium-local] deposu (hedef kurulum)
    │   ├── systemd/system/
    │   │   ├── systemd-firstboot.service   # /dev/null maskesi: canlı ISO'da "Initial Setup" sormasın
    │   │   └── getty@tty1.service.d/autologin.conf
    │   ├── skel/                          # Yeni kullanıcı iskeleti
    │   │   ├── .bashrc / .bash_profile
    │   │   ├── .config/{kdeglobals,kwinrc,plasmarc,...}
    │   │   ├── .config/autostart/nodrium-installer.desktop
    │   │   └── Desktop/nodrium-installer.desktop
    │   ├── fastfetch/config.jsonc
    │   └── sudoers.d/10-nodrium-live
    ├── usr/
    │   ├── bin/                           # (sihirbaz artık paketten gelir)
    │   ├── local/bin/
    │   │   ├── nodrium-deox-sync          # pacman → deox -Syu kancası (0755)
    │   │   ├── nodrium-dx-pkg             # dx_pkg dosyasındaki DEOX komutlarını uygular
    │   │   └── nodrium-first-run          # @first-run: yalnızca ilk oturumda bir kez aç
    │   ├── share/
    │   │   ├── libalpm/hooks/50-nodrium-deox-sync.hook
    │   │   ├── nodrium/cache/             # 52 yerel .pkg.tar.zst (DEOX, yay, cortab, sihirbaz, ...)
    │   │   ├── wallpapers/                # 5 duvar kağıdı
    │   │   ├── grub/themes/nodrium/       # GRUB teması (theme.txt + görseller)
    │   │   └── applications/              # (sihirbaz .desktop'u paketten gelir)
    │   └── lib/python*/site-packages/     # python-pyqt6 vb. (paketlerden)
    ├── etc/nodrium/dx_pkg                 # derlemede uygulanan DEOX paket listesi (build.sh kopyalar)
    ├── boot/grub/themes/nodrium/          # ISO içindeki GRUB teması
    └── root/customize_airootfs.sh         # ISO kurulum sonrası tüm ayarlar
```

### Kritik Dosya Amaçları

| Dosya | Amaç |
|---|---|
| `nodrium-installer` | 4 sayfalı PyQt6 sihirbaz: Disk → Sistem → Plan → Kurulum. Kurulumu `arch-chroot` ile hedefe yazar. |
| `customize_airootfs.sh` | ISO kökünü kurar: kullanıcı, yerel depo (`repo-add`), DEOX/yay/cortab kurulumu, linux-zen initramfs, GRUB, `deox -Syu` kancası. |
| `profiledef.sh` | `iso_name`, `NODRIUM_OS` etiketi, `bootmodes=(bios.syslinux uefi.grub)`, `file_permissions` (yabancı dosya sisteminde izinler burada kesinleşir). |
| `packages.x86_64` | Canlı ISO'nun paket listesi. Bağımlılık yorumlarıyla kategorilere ayrılmıştır. |
| `nodrium-pacman.conf` | Hedef kurulumda kullanılan pacman yapılandırması; `[nodrium-local]` deposu canlıdaki önbelleği gösterir. |
| `nodrium-deox-sync` | `pacman -Syu` sonrası "deox güncelleniyor" mesajını basar ve `deox -Syu` çalıştırır. |
| `50-nodrium-deox-sync.hook` | `Operation=Upgrade`, `Type=Package`, `Target=*` → `When=PostTransaction`. |
| `build.sh` | ISO derleme, üç seviyenin çekirdek paketlerini önbelleğe kopyalama, `out/` temizliği, sürümsüz adlandırma (`nodrium-os-x86_64.iso`), checksum üretimi. |

### Yerel Depo (nodrium-local)

`airootfs/usr/share/nodrium/cache/` altındaki paketler `repo-add` ile `[nodrium-local]` deposuna eklenir:

- Canlı ISO: `customize_airootfs.sh` → `pacman -U` (çevrimdışı)
- Hedef sistem: `nodrium-installer` → `pacstrap -K -C /etc/nodrium-pacman.conf`

Bu sayede DEOX, `yay` ve `cortab` resmi depolarda olmadıkları hâlde **ağ olmadan** kurulabilir.

### dx_pkg — derlemede uygulanan DEOX paketleri

Sisteme DEOX paketi eklemenin tek yolu depo kökündeki **`dx_pkg`** dosyasıdır.
Buraya yazılan satırlar **her derlemede** uygulanır:

| Biçim | Anlamı |
|---|---|
| `paket-adi` | `deox -S paket-adi` |
| `deox <komut>` | olduğu gibi çalıştırılır |
| `@first-run <komut>` | kurulumdan sonra **ilk oturumda bir kez** açılır |
| `# ...` | yorum |

Akış:

```
dx_pkg (depo kökü)
  └─ build.sh: setup_dx_pkg → airootfs/etc/nodrium/dx_pkg
       ├─ canlı ISO: customize_airootfs.sh → nodrium-dx-pkg
       └─ kurulum:   nodrium-installer → hedefe kopyalar → nodrium-dx-pkg
                                            └─ @first-run → ~/.config/autostart/nodrium-<ad>.desktop
                                                              → nodrium-first-run (ilk oturumda bir kez)
```

Ağ yoksa veya paket bulunamazsa **uyarı yazılır, derleme/kurulum durmaz**.

Hello uygulaması için `dx_pkg` içinde boş alan bırakılmıştır; hazır olduğunda
yalnızca şu iki satır eklenecek:

```
hello
@first-run hello
```

### Kurulum Sihirbazı Paketi

Sihirbaz artık `airootfs/` altında ham dosya değil, **kendi paketidir**:

```
packaging/nodrium-installer/
├── PKGBUILD
├── nodrium-installer            # PyQt6 sihirbazı (2.0.0)
├── nodrium-installer-launch     # sudo ile açan başlatıcı
├── nodrium-installer.desktop
└── nodrium-logo.png
```

- Üretim: `cd packaging/nodrium-installer && makepkg -f`
- Çıkan `.pkg.tar.zst` → `airootfs/usr/share/nodrium/cache/` (yerel depo)
- Aynı paket DEOX kataloğuna da yüklenir → `deox -S nodrium-installer` ile **güncelleme alır**
- `BASE_PACKAGES` içinde `nodrium-installer` vardır (hedef sistemde pacstrap ile kurulur)
