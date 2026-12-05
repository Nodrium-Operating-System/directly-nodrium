#!/bin/bash
# Archiso hook: SquashFS olusturulmadan once calisir

# Live kullanici olustur (varsayilan kabuk: zsh + Powerlevel10k)
useradd -m -G wheel,video,audio,storage,network,users,lp,scanner,uucp -s /bin/zsh live 2>/dev/null || true

# Sifre ayarla
passwd --delete live 2>/dev/null || true
echo "live:live" | chpasswd

# Home izinleri
chown -R live:live /home/live
chmod 700 /home/live

# Home dizinine tum skel dosyalarini kopyala
cp -a /etc/skel/. /home/live/ 2>/dev/null || true
# XDG kullanici dizinleri (Masaüstü, İndirilenler, Belgeler …).
# DÜZELTME: Burada sabit İngilizce adlar (Documents/Downloads/Music …)
# olusturuluyordu; oysa skel'deki user-dirs.dirs Türkçe adlar tanimliyor.
# Sonuc: "desktop:/" (~/Masaüstü) bulunamiyor, KDE ev dizinine dusuyor ve
# masaüstunde Tum klasorler gorunuyordu. Artik adlar user-dirs.dirs'ten okunur.
HOME=/home/live xdg-user-dirs-update 2>/dev/null || true
# Varsayilan marka logosunu Resimler klasorune bagla.
PICTURES_DIR="$(HOME=/home/live xdg-user-dir PICTURES 2>/dev/null || echo /home/live/Resimler)"
mkdir -p "$PICTURES_DIR" 2>/dev/null || true
ln -sf /usr/share/nodrium/nodrium-logo.png "$PICTURES_DIR/nodrium-logo.png" 2>/dev/null || true

# KDE özelleştirmeleri kaldırıldı: skel'de panel/plasmoid/duvar kağıdı
# düzeni yok; Plasma ilk açılışta kendi varsayılan panelini ve duvar
# kağıdını oluşturur.
# DÜZELTME: Buradaki seçici kopyalamalar kaldırıldı. /etc/skel yukarıda
# ZATEN tamamıyla /home/live içine kopyalandı; `cp -a /etc/skel/.local
# /home/live/` gibi satırlar .local/.local, .config/gtk-3.0/gtk-3.0
# şeklinde iç içe yinelenen dizinler oluşturuyordu. Tek kaynak: skel.
# Canlı masaüstünde kurulum kısayolu (XDG masaüstü dizini = ~/Masaüstü).
DESKTOP_DIR="$(HOME=/home/live xdg-user-dir DESKTOP 2>/dev/null || echo /home/live/Masaüstü)"
mkdir -p "$DESKTOP_DIR" 2>/dev/null || true
if [ -f /etc/skel/Masaüstü/nodrium-installer.desktop ]; then
  cp -f /etc/skel/Masaüstü/nodrium-installer.desktop "$DESKTOP_DIR/nodrium-installer.desktop" 2>/dev/null || true
  chmod 755 "$DESKTOP_DIR/nodrium-installer.desktop" 2>/dev/null || true
fi
chmod 644 /home/live/.bash_profile 2>/dev/null || true
chmod 755 /home/live/.xinitrc 2>/dev/null || true
chown -R live:live /home/live

# /tmp izni
chmod 1777 /tmp

# D-Bus
dbus-uuidgen --ensure=/etc/machine-id 2>/dev/null || true

# systemd-firstboot canli ortamda soru sormasin.
# NOT: mkarchiso 91, customize_airootfs.sh'DEN SONRA (_cleanup_pacstrap_dir)
# /etc/machine-id dosyasini yeniden "uninitialized" yapar; yani buradaki
# duzeltme tek basina yetmez. Asil cozum: hizmet
# airootfs/etc/systemd/system/systemd-firstboot.service -> /dev/null
# baglantisiyla maskelenir. Buradaki kimlik yine de gercek bir deger olsun.
if [ ! -s /etc/machine-id ] || grep -q '^uninitialized$' /etc/machine-id 2>/dev/null; then
  dbus-uuidgen > /etc/machine-id 2>/dev/null || true
fi
chmod 444 /etc/machine-id 2>/dev/null || true

# Saat dilimi: canli ortamda da dogru saat ve yerellestirme.
ln -sf /usr/share/zoneinfo/Europe/Istanbul /etc/localtime 2>/dev/null || true
echo "Europe/Istanbul" > /etc/timezone 2>/dev/null || true

# Kalici journal: /var/log/journal mevcutsa journald Storage=auto ile diska yazar
# (yoksa yalnizca /run/log/journal - RAM, yeniden baslantida kaybolur).
# Resmi Arch kurulumunda da bu dizin acilir; iso derlemesinde de garantiye alinir.
mkdir -p /var/log/journal 2>/dev/null || true
chown root:systemd-journal /var/log/journal 2>/dev/null || true
chmod 2755 /var/log/journal 2>/dev/null || true

# Installer izinleri.
# Kurulum sihirbazı artık yerel depodaki bir paketten (nodrium-installer)
# gelir; dosya izinleri paketle birlikte doğru (755) kurulur. Burada yalnızca
# iskelet (skel) masaüstü kısayolunun izni kesinleştirilir: mkarchiso
# `file_permissions` adımı bu dosyayı 0644 bırakabildiği için kısayol
# "Erişim engellendi" ile açılmıyordu.
chmod 755 /etc/skel/Masaüstü/nodrium-installer.desktop 2>/dev/null || true
chown 0:0 /etc/skel/Masaüstü/nodrium-installer.desktop 2>/dev/null || true
# Kopya XDG masaüstü dizininde 0644 kaliyordu; Plasma bu durumda
# "guvenilmeyen uygulama" damgasi gosterip cift tiklamayi engelliyor.
LIVE_DESKTOP="$(HOME=/home/live xdg-user-dir DESKTOP 2>/dev/null || echo /home/live/Masaüstü)"
chmod 755 "$LIVE_DESKTOP/nodrium-installer.desktop" 2>/dev/null || true
chown live:live "$LIVE_DESKTOP/nodrium-installer.desktop" 2>/dev/null || true
# sudo, /etc/sudoers.d dosyalarini yalnizca root yazabiliyorsa kabul eder.
chmod 0440 /etc/sudoers.d/10-live 2>/dev/null || true
chown 0:0 /etc/sudoers.d/10-live 2>/dev/null || true

# glycin SVG loader bwrap sandbox live ortamda calismiyor
# Sadece sorunlu loader'lari ve icon temasini kaldir
rm -rf /usr/lib/glycin-loaders 2>/dev/null || true
pacman -Rns --noconfirm elementary-icon-theme 2>/dev/null || true
gdk-pixbuf-query-loaders --update-cache 2>/dev/null || true

# GTK3 varsayilan icon theme (SVG-crash olmasin)
mkdir -p /etc/gtk-3.0
cat > /etc/gtk-3.0/settings.ini <<'GTKEOF'
[Settings]
gtk-icon-theme-name=Adwaita
gtk-theme-name=Adwaita
GTKEOF

# glycin sandbox devre disi - asagida .bash_profile'in TAMAMI yeniden yazildigi icin
# buraya eklemek anlamsiz olurdu (export zaten orada mevcut).

# NetworkManager
systemctl enable NetworkManager.service 2>/dev/null || true
# NetworkManager-wait-online BILINCLI OLARAK KAPALIDIR (Arch varsayilida boyledir).
# Bir onceki surumde enable edilmisti; birim multi-user.target.wants altindaydi ve
# ag baglantisi olmadiginda NM'nin 90 sn'lik zaman asimina kadar acilisi bekletiyordu;
# yani internet yokken giris ekranina ~90 sn gecikiliyordu. Gerek olmadikca acilmaz.
systemctl disable NetworkManager-wait-online.service 2>/dev/null || true
rm -f /etc/systemd/system/multi-user.target.wants/NetworkManager-wait-online.service \
      /etc/systemd/system/network-online.target.wants/NetworkManager-wait-online.service 2>/dev/null || true

# sshd BILINCLI OLARAK KAPALI + openssh paketi kaldirildi (guvenlik).
# Canli kullanici sifresi herkeste bilinen "live" oldugu icin; sshd acikken
# LAN'daki herkes `ssh live@<ip>` ile parolayla oturum acabilir (sshd_config
# varsayilani PasswordAuthentication yes). Canli ortamda uzaktan erisim gerekmez:
# dosya transferi CAPTURE disk + rsync ile yapiliyor, kurulum yerel calisiyor.
systemctl disable sshd.service 2>/dev/null || true
rm -f /etc/systemd/system/multi-user.target.wants/sshd.service 2>/dev/null || true

# sched_ext (scx_lavd) KALDIRILDI: BORE zamanlayicisi kullaniliyor.

# Yerel paket onbellegi (airootfs/usr/share/nodrium/cache)
# DÜZELTME: Önceki yorum "Kurulumda pacstrap ile bu cache'den hızlı kurulur"
# diyordu; bu YANLIŞTI. Gerçek kurulum komutu:
#     pacstrap -K -C /etc/nodrium-pacman.conf
# Yani hedege paketler İNTERNETTEN indirilir; bu önbellek yalnızca
# /etc/pacman.conf'a kaydedilen yerel depoyu besler (aşağıda repo-add).

# --- Display Manager: getty autologin + .bash_profile (Wayland) ---
# NOT: nodrium-dm.service bilerek KALDIRILDI (gecersiz/yorum-icerikli bir unit idi ve
# graphical.target.wants ile her boot'ta deneniyordu). Oturum getty autologin ile
# /home/live/.bash_profile uzerinden baslatilir.
systemctl disable sddm.service 2>/dev/null || true
systemctl enable getty@tty1.service 2>/dev/null || true
systemctl set-default graphical.target 2>/dev/null || true
mkdir -p /etc/nodrium
echo "kde" > /etc/nodrium/selected-de 2>/dev/null || true
# live kullanici .bash_profile'i
mkdir -p /home/live
cat > /home/live/.bash_profile <<'BPROFILE'
if [ -z "$WAYLAND_DISPLAY" ] && [ "$XDG_VTNR" = "1" ]; then
    export XDG_SESSION_TYPE=wayland
    export XDG_SESSION_DESKTOP=KDE
    export GDK_DISABLE_SANDBOXED_LOADER=1
    SESSION="kde"
    [ -f /etc/nodrium/selected-de ] && SESSION=$(cat /etc/nodrium/selected-de | tr -d '[:space:]')
    case "$SESSION" in
        kde|plasma)  exec startplasma-wayland ;;
        lxqt)        exec startlxqt ;;
        *)           exec startplasma-wayland ;;
    esac
fi
BPROFILE
chmod 644 /home/live/.bash_profile
chown 1000:1000 /home/live/.bash_profile 2>/dev/null || true

# --- Nodrium OS Branding: tum Arch yazilarini Nodrium yap ---
# os-release
# NOT: airootfs/etc/os-release zaten dogru icerigi tasir. Sadece /usr/lib/os-release
# (base paketine ait) kaldirilir ve /etc/os-release airootfs ile birebir ayni
# icerikle yeniden yazilir - Boylece VERSION_CODENAME/ANSI_COLOR/CPE_NAME gibi
# alanlar kaybolmaz.
rm -f /etc/os-release /usr/lib/os-release 2>/dev/null || true
# CPU seviyesi yalnızca kurulan sistemde yazılır (sihirbaz algılar:
# v2|v3|v4). Canlı ISO'da bu dosya yoktur → düz "Nodrium OS".
_NODRIUM_LVL=""
if [ -r /etc/nodrium/cpu-level ]; then
  _NODRIUM_LVL=$(tr -d '[:space:]' < /etc/nodrium/cpu-level)
fi
case "$_NODRIUM_LVL" in v2|v3|v4) ;; *) _NODRIUM_LVL="" ;; esac
_NODRIUM_PRETTY="Nodrium OS"
[ -n "$_NODRIUM_LVL" ] && _NODRIUM_PRETTY="Nodrium OS $_NODRIUM_LVL"
cat > /etc/os-release << OSREL
NAME="Nodrium OS"
PRETTY_NAME="$_NODRIUM_PRETTY"
ID=nodrium
ID_LIKE=arch
BUILD_ID=rolling
VERSION_CODENAME=nodrium
NODRIUM_CPU=x86-64-${_NODRIUM_LVL:-generic}
HOME_URL="https://nodrium-os.org"
DOCUMENTATION_URL="https://wiki.nodrium-os.org"
SUPPORT_URL="https://nodrium-os.org/support"
BUG_REPORT_URL="https://github.com/nodrium-os/nodrium-os/issues"
PRIVACY_POLICY_URL="https://nodrium-os.org/privacy"
LOGO=nodrium-logo
ANSI_COLOR="1;34"
CPE_NAME="cpe:/o:nodrium-os:nodrium_os"
OSREL
# lsb-release
rm -f /etc/lsb-release 2>/dev/null || true
cat > /etc/lsb-release << 'LSB'
DISTRIB_ID=Nodrium
DISTRIB_RELEASE=rolling
DISTRIB_CODENAME=nodrium
DISTRIB_DESCRIPTION="Nodrium OS"
LSB

# Local pacman repo ekle (kurulumda paketler internetten inmesin)
# ONCE repo-add ile veritabani uret: aksi halde /usr/share/nodrium/cache icindeki
# .pkg.tar.zst dosyalari pacman tarafindan hic kullanilamaz (db yoksa repo "bos"
# gorunur ve nodrium-local deposu kayitli olsa bile paket cozumlenmez).
NODRIUM_CACHE=/usr/share/nodrium/cache
if [ -d "$NODRIUM_CACHE" ]; then
  shopt -s nullglob
  _pkgs=("$NODRIUM_CACHE"/*.pkg.tar.zst)
  shopt -u nullglob
  if [ ${#_pkgs[@]} -gt 0 ]; then
    repo-add "$NODRIUM_CACHE/nodrium-local.db.tar" "${_pkgs[@]}" >/dev/null 2>&1 \
      && echo "Local repo veritabani olusturuldu: ${#_pkgs[@]} paket" \
      || echo "UYARI: repo-add basarisiz - local repo kullanilamaz"
  else
    echo "Local repo bos - atlandi"
  fi
  unset _pkgs
fi

if [ -f "$NODRIUM_CACHE/nodrium-local.db" ]; then
  grep -q '^\[nodrium-local\]' /etc/pacman.conf 2>/dev/null || cat >> /etc/pacman.conf << 'REPO'

[nodrium-local]
SigLevel = Optional TrustAll
Server = file:///usr/share/nodrium/cache
REPO
  echo "Local repo eklendi: /etc/pacman.conf"
fi

# --- pacman -Syu sonrasi DEOX guncellemesi: izinler ONCE verilir ------------
# Kanca, pacman bir paketi kurdugunda/yukselttiginde calisir ve "deox -Syu" ile
# DEOX katalog paketlerini de gunceller. mkarchiso airootfs dosyalarini
# `cp --no-preserve=mode` ile 0644 kopyalar; izinler ASAGIDAKI pacman -U
# calismasindan ONCE verilmezse kanca "call to execv failed (Permission
# denied)" ile duser (build 17'de tam olarak bu yasandi).
chmod 755 /usr/local/bin/nodrium-deox-sync 2>/dev/null || true
chmod 644 /usr/share/libalpm/hooks/50-nodrium-deox-sync.hook 2>/dev/null || true
chown 0:0 /usr/local/bin/nodrium-deox-sync 2>/dev/null || true
chown 0:0 /usr/share/libalpm/hooks/50-nodrium-deox-sync.hook 2>/dev/null || true

# ALHP koruma kancasi da ayni nedenle calistirilabilir olmali. Bu izin
# verilmezse PreTransaction kancasi "call to execv failed (Permission denied)"
# ile duser; AbortOnFail nedeniyle HER pacman islemi iptal olur (build 20'de
# canli ortamdaki cortab kurulumu tam olarak bu yuzden basarisiz oldu).
chmod 755 /usr/local/bin/nodrium-alhp-guard 2>/dev/null || true
chmod 644 /usr/share/libalpm/hooks/40-nodrium-alhp-guard.hook 2>/dev/null || true
chown 0:0 /usr/local/bin/nodrium-alhp-guard 2>/dev/null || true
chown 0:0 /usr/share/libalpm/hooks/40-nodrium-alhp-guard.hook 2>/dev/null || true

# DEOX Desktop Uploader, AUR yardimcisi yay ve Cortab uygulamasini CANLI
# ortama kur.
# Hedef sisteme kurulum ise nodrium-installer tarafindan, ayni yerel depo
# (nodrium-pacman.conf icindeki [nodrium-local]) uzerinden yapilir.
if [ -f "$NODRIUM_CACHE/nodrium-local.db" ]; then
  # Once yerel paket dosyalarindan kur. NOT: customize chroot'unda airootfs
  # dizini bir baglama noktasi olmadigindan pacman'in CheckSpace'i
  # "not enough free disk space" hatasi verir; guvenle kapatilir.
  sed -i '/^[[:space:]]*CheckSpace/d' /etc/pacman.conf 2>/dev/null || true
  # Ayrica /etc/resolv.conf bulunmadigindan `pacman -Sy` (DNS) calismaz; DEOX
  # bagimliliklari packages.x86_64 ile canli ISO'da hazir gelir. Depodan
  # kurulum yalnizca yedek yoldur (ag varsa).
  #
  # Glob eslesmezse pacman'a HATALI dosya adi gecmesin diye her paket adi
  # ayri ayri kontrol edilir (yoksa pacman "hedef bulunamadi" ile butun
  # kurulumu reddeder).
  _local_pkgs=()
  for _lp_name in yay deox-desktop-uploader cortab zsh-theme-powerlevel10k nodrium-installer; do
    for _lp_file in "$NODRIUM_CACHE"/"${_lp_name}"-*.pkg.tar.zst; do
      if [ -f "$_lp_file" ]; then _local_pkgs+=("$_lp_file"); fi
    done
  done
  if [ ${#_local_pkgs[@]} -gt 0 ] && pacman -U --noconfirm "${_local_pkgs[@]}" 2>&1; then
    echo "DEOX + yay + cortab canli ortama kuruldu (yerel paket)"
  elif pacman -Sy --noconfirm >/dev/null 2>&1 && pacman -S --noconfirm --needed deox-desktop-uploader yay cortab 2>&1; then
    echo "DEOX + yay + cortab canli ortama kuruldu (depodan)"
  else
    echo "UYARI: DEOX/yay/cortab canli ortama kurulamadi (hedefe kurulum yine de denenir)"
  fi
  unset _local_pkgs _lp_name _lp_file
fi

# --- dx_pkg: derlemede uygulanacak DEOX paketleri --------------------------
# Depo kökündeki dx_pkg dosyası build.sh tarafından /etc/nodrium/dx_pkg
# konumuna kopyalanır. Buraya yazılan deox komutları HER DERLEMEDE canlı
# ISO hazırlanırken uygulanır; sisteme DEOX paketi eklemenin tek yolu budur.
# Ağ yoksa veya paket bulunamazsa uyarı yazılır, derleme durmaz.
#
# NOT: mkarchiso airootfs dosyalarını `cp --no-preserve=mode` ile kopyalar;
# betikler 0644 gelir. Bu yüzden çalıştırma izni ÖNCE verilir, sonra
# çalıştırılır (aksi hâlde "-x" denetimi başarısız olur).
chmod 755 /usr/local/bin/nodrium-dx-pkg 2>/dev/null || true
chown 0:0 /usr/local/bin/nodrium-dx-pkg 2>/dev/null || true
chmod 755 /usr/local/bin/nodrium-first-run 2>/dev/null || true
chown 0:0 /usr/local/bin/nodrium-first-run 2>/dev/null || true
chmod 644 /etc/nodrium/dx_pkg 2>/dev/null || true
chown 0:0 /etc/nodrium/dx_pkg 2>/dev/null || true

if [ -x /usr/local/bin/nodrium-dx-pkg ] && [ -f /etc/nodrium/dx_pkg ]; then
  echo "dx_pkg uygulanıyor (canlı ISO)..."
  /usr/local/bin/nodrium-dx-pkg /etc/nodrium/dx_pkg || true
else
  echo "dx_pkg atlandı (betik veya dosya yok)"
fi

# --- pacman -Syu sonrasi DEOX guncellemesi ---
# Betik izinleri yukarida, ilk pacman calismasindan once verildi.
if [ -f /usr/local/bin/nodrium-deox-sync ] && [ -f /usr/share/libalpm/hooks/50-nodrium-deox-sync.hook ]; then
  echo "pacman -Syu -> deox -Syu kancasi etkin"
fi

# Cortab (Electron) paketinin dosyalari 777 modda gelir. Uygulama yazilabilir
# dosya istemez; izinler daraltilir. Sandbox, SUID yardimcisi yerine kullanici
# ad alani (user namespace) ile calisir; setuid biti AÇILMAZ.
if [ -d /opt/cortab ]; then
  chmod -R go-w /opt/cortab 2>/dev/null || true
  chmod 755 /opt/cortab/cortab /opt/cortab/chrome-sandbox 2>/dev/null || true
  echo "Cortab uygulama izinleri duzeltildi"
fi

# Kernel + initramfs + GRUB kur (Docker post-install hook'lari calismiyor)
# Varsayilan cekirdek: linux-zen. Imaj adi /boot/vmlinuz-linux-zen'dir.
# /usr/lib/modules/<kver>/ altinda SADECE modul dosyalari ve build/ dizini vardir,
# kernel imaji orada bulunmaz; bu yuzden once /boot'a bakilir, sonra genis arama yapilir.
if [ ! -f /boot/vmlinuz-linux-zen ]; then
  _vm=$(find /boot /usr/lib/modules -maxdepth 3 -name 'vmlinuz*' -type f 2>/dev/null | head -1)
  if [ -n "$_vm" ]; then
    cp "$_vm" /boot/vmlinuz-linux-zen
    echo "vmlinuz kopyalandi: $_vm"
  else
    echo "UYARI: vmlinuz bulunamadi - mkinitcpio/GRUB adimi atlandi"
  fi
fi
# preset dosyasini her zaman olustur (mevcut olsa bile uzerine yaz)
if [ -f /boot/vmlinuz-linux-zen ]; then
  cat > /etc/mkinitcpio.d/linux-zen.preset << PRESET
ALL_kver=/boot/vmlinuz-linux-zen
PRESETS=('default' 'fallback')
default_image=/boot/initramfs-linux-zen.img
fallback_image=/boot/initramfs-linux-zen-fallback.img
fallback_options="-S autodetect"
PRESET
  echo "mkinitcpio preset yazildi"
fi
# initramfs olustur (proc/dev/sys mount gerekli)
mount -t proc proc /proc 2>/dev/null || true
mount -t sysfs sys /sys 2>/dev/null || true
mount --bind /dev /dev 2>/dev/null || true
mount --bind /dev/pts /dev/pts 2>/dev/null || true
mount --bind /dev/shm /dev/shm 2>/dev/null || true
echo "mount tamam, mkinitcpio baslatiliyor..."
mkinitcpio -P 2>&1 || true
echo "mkinitcpio tamamlandi"
umount /dev/shm /dev/pts /dev /sys /proc 2>/dev/null || true
# GRUB kur
if [ -f /boot/vmlinuz-linux-zen ]; then
  mkdir -p /boot/grub
  grub-install --target=x86_64-efi --efi-directory=/boot --bootloader-id=NODRIUM --recheck 2>&1 || true
  grub-mkconfig -o /boot/grub/grub.cfg 2>&1 || true
  echo "GRUB kuruldu"
fi

# KDE özelleştirmeleri (panel, plasmoidler, temalar, duvar kağıtları)
# kaldırıldı; skel stok KDE dosyaları taşımaz.

# prison paketi Docker'da hook hatasi veriyor - IgnorePkg'a ekle
sed -i '/\[options\]/a IgnorePkg = prison' /etc/pacman.conf 2>/dev/null || true

# pacman: renkli cikti + ILoveCandy (canli ortam).
# NOT: pacman paketi stok /etc/pacman.conf'u getirir; profil pacman.conf'u
# yalnizca DERLEME makinesinde kullanilir. Bu yuzden canli ortam icin burada
# duzenlenir. Ayni islem hedef sistemde sihirbaz tarafindan yapilir.
if [ -f /etc/pacman.conf ]; then
    sed -i -E 's/^[[:space:]]*#[[:space:]]*Color[[:space:]]*$/Color/' /etc/pacman.conf 2>/dev/null || true
    grep -qE '^[[:space:]]*Color[[:space:]]*$' /etc/pacman.conf 2>/dev/null \
        || sed -i '/^\[options\]/a Color' /etc/pacman.conf 2>/dev/null || true
    grep -qE '^[[:space:]]*ILoveCandy[[:space:]]*$' /etc/pacman.conf 2>/dev/null \
        || sed -i '/^[[:space:]]*Color[[:space:]]*$/a ILoveCandy' /etc/pacman.conf 2>/dev/null || true
    # DisableSandbox: indirme sandbox'i (Landlock/seccomp) kapali.
    # DisableDownloadTimeout: yavas baglantida "Operation too slow" hatasini engeller.
    for opt in DisableDownloadTimeout DisableSandbox; do
        grep -qE "^[[:space:]]*${opt}[[:space:]]*$" /etc/pacman.conf 2>/dev/null \
            || sed -i "/^[[:space:]]*ILoveCandy[[:space:]]*$/a ${opt}" /etc/pacman.conf 2>/dev/null || true
    done
    echo "pacman: Color + ILoveCandy + DisableDownloadTimeout + DisableSandbox etkin"
fi

# --- ALHP imza anahtari (canli ortam) ---------------------------------------
# ALHP depolarinin .db/.pkg imzalari bu anahtarla atilir. Anahtar keyring'e
# alinip lsign edilmezse pacman "signature ... is unknown trust" hatasi verir.
# Anahtar ISO'ya gomulu dosyadan alinir (/usr/share/nodrium/alhp-key.asc);
# boylece canli ortamda da keyserver'a baglilik yoktur. Dosya yoksa
# keyserver'lar yedek yoldur. Anahtar /etc/pacman.d/gnupg icinde kalir, yani
# ISO'ya gomulur ve kurulum sihirbazi ayni dosyayi hedef keyring'e aktarir.
ALHP_KEY_ID="BC3993A9EBDD40E5C242D72F0FE58E8D1B980E51"
ALHP_KEY_FILE="/usr/share/nodrium/alhp-key.asc"
if command -v pacman-key >/dev/null 2>&1; then
    pacman-key --init >/dev/null 2>&1 || true
    pacman-key --populate archlinux >/dev/null 2>&1 || true
    if ! pacman-key --list-keys "$ALHP_KEY_ID" >/dev/null 2>&1; then
        if [ -f "$ALHP_KEY_FILE" ]; then
            pacman-key --add "$ALHP_KEY_FILE" >/dev/null 2>&1 || true
        fi
        if ! pacman-key --list-keys "$ALHP_KEY_ID" >/dev/null 2>&1; then
            for _ks in keyserver.ubuntu.com keys.openpgp.org pgp.mit.edu; do
                pacman-key --recv-keys "$ALHP_KEY_ID" --keyserver "$_ks" >/dev/null 2>&1 && break
            done
        fi
    fi
    pacman-key --lsign-key "$ALHP_KEY_ID" >/dev/null 2>&1 || true
    if pacman-key --list-keys "$ALHP_KEY_ID" >/dev/null 2>&1; then
        echo "ALHP anahtari keyring'e alindi ve lsign edildi"
    else
        echo "UYARI: ALHP anahtari alinamadi; pacman imza hatasi verebilir"
    fi
fi

# --- Plymouth: Nodrium acilis temasi -------------------------------------
# Tema dosyalari airootfs/usr/share/plymouth/themes/nodrium altindan gelir
# (airootfs zaten / olarak kopyalanmistir). Burada yalnizca varsayilan tema
# secilir; boylece initramfs'te de dogru tema bulunur.
if [ -d /usr/share/plymouth/themes/nodrium ] && command -v plymouth-set-default-theme >/dev/null 2>&1; then
    plymouth-set-default-theme nodrium 2>/dev/null || {
        # FALLBACK DÜZELTMESİ: default.plymouth bir SYMLINK'tir
        # (ör. -> /etc/alternatives/default.plymouth), regular dosya DEĞİL.
        # Eski kod `echo "nodrium" > default.plymouth` ile symlink'i ezerek
        # regular dosya üretiyordu; plymouth-set-default-theme ise bu yolu
        # yalnızca `-L` (symlink) kontrolüyle okuduğu için tema bulunamıyordu.
        # Ayrıca okuma sırası önce /etc/plymouth/plymouthd.conf'a baktığı için
        # asıl güvence oradaki Theme= satırıdır; buraya yalnızca ikinci güvence
        # olarak symlink kurulur.
        ln -sfn nodrium/nodrium.plymouth /usr/share/plymouth/themes/default.plymouth 2>/dev/null || true
        printf '[Daemon]\nTheme=nodrium\nShowDelay=0\nDeviceTimeout=8\n' > /etc/plymouth/plymouthd.conf 2>/dev/null || true
    }
fi
# plymouthd yapilandirmasi (tema + gecikme) airootfs'ten gelir; yoksa yaz.
mkdir -p /etc/plymouth 2>/dev/null || true
if [ ! -f /etc/plymouth/plymouthd.conf ]; then
    printf '[Daemon]\nTheme=nodrium\nShowDelay=0\nDeviceTimeout=8\n' > /etc/plymouth/plymouthd.conf
fi
echo "Plymouth: nodrium temasi secildi"

# --- Türkçe klavye (canli ortam) --------------------------------------------
# vconsole.conf airootfs'ten KEYMAP=trq + Turkce konsol fontu (lat9w-16 /
# 8859-9) ile gelir. Burada yalniz KEYMAP satiri dogrulanir; FONT ve FONT_MAP
# korunur (ezilirse Turkce karakterler konsolda bozulur).
if [ -f /etc/vconsole.conf ]; then
    sed -i 's/^KEYMAP=.*/KEYMAP=trq/' /etc/vconsole.conf
else
    printf 'KEYMAP=trq\nFONT=lat9w-16\nFONT_MAP=8859-9\n' > /etc/vconsole.conf
fi
# KDE/Wayland ve X11 oturumlari icin Turkce Q klavye: kxkbrc skel'den gelir
# (canli kullaniciya kopyalanir), X11 dosyasi SDDM/X uygulamalari icindir.
echo "Klavye: Turkce Q (trq) ayarlandi"
