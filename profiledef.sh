#!/usr/bin/env bash
# shellcheck disable=SC2034

# Nodrium OS - profiledef.sh
# Archiso profil tanımlaması
# https://wiki.archlinux.org/title/Archiso

iso_name="nodrium-os"
iso_label="NODRIUM_OS"
iso_publisher="Nodrium OS Project"
iso_application="Nodrium OS"
iso_version="rolling"
install_dir="arch"
buildmodes=('iso')
bootmodes=('bios.syslinux' 'uefi.grub')
arch="x86_64"
pacman_conf="pacman.conf"
airootfs_image_type="squashfs"
airootfs_image_tool_options=('-comp' 'zstd' '-b' '1M' '-Xcompression-level' '19')

# Canlı ortam boot parametreleri.
# splash YOKSA plymouth animasyon moduna girmez (initramfs'te plymouth hook'u
# ve tema olsa bile boot'ta düz metin görünür). quiet: dmesg'yi gizler.
# Kurulan sistemde aynisi GRUB'a sihirbazdan (PLYMOUTH_CMDLINE) yazilir.
kernel_params=("quiet" "splash" "rd.udev.log_level=3" "kblayout=tr")

# GRUB temasi: archiso 92'de canli ISO'nun /boot dizinine yalnizca profil
# kokundeki grub/ icerigi kopyalanir (_make_bootmode_uefi.grub ->
# `grub/*.cfg` + `grub/!(*.cfg)`). Bu yuzden canli tema
# grub/themes/nodrium/ altinda durur. airootfs/boot ise squashfs'e girmeden
# once _cleanup_pacstrap_dir tarafindan silinir; oraya tema koymak ise yaramaz.
# Kurulum sonrasi tema ayrica airootfs/usr/share/grub/themes/nodrium/ altinda
# durur (installer hedefe kopyalar, grub-mkconfig GRUB_THEME ile kullanir).

# NOT: Nodrium dönemi ek araçlarının (tema yöneticisi, güncelleme, snapshot,
# yedekleme, bölüm düzenleyici, sürücü yöneticisi, flatpak, tweaks, welcome,
# neofetch, tarayıcı, özel display manager) tamamı kaldırıldı. Geriye kurulum
# sihirbazı (nodrium-installer) ve launcher'ı kaldı. DEOX Desktop Uploader ile
# AUR yardımcısı yay ise airootfs'e elle açılmaz; yerel depodaki
# (airootfs/usr/share/nodrium/cache) .pkg.tar.zst paketleri olarak hem canlı
# ortama hem de kurulan sisteme pacman ile kurulur.
declare -A file_permissions=(
  ["/etc/shadow"]="0:0:400"
  ["/etc/gshadow"]="0:0:400"
  ["/root"]="0:0:750"

  # --- Nodrium kurulum sihirbazi ---
  # Sihirbaz artik yerel depodaki bir paketten (nodrium-installer) kurulur;
  # dosya izinleri paketin kendisinden gelir. file_permissions adimi paket
  # kurulumundan ONCE calistigi icin buraya yazmak yalnizca "dosya yok"
  # uyarisi uretir. Yalnizca iskelet masaustu kisayolu airootfs'te kalir.
  ["/etc/skel/Masaüstü/nodrium-installer.desktop"]="0:0:755"

  # --- DEOX Desktop Uploader ---
  # DEOX paketi yerel depodan (airootfs/usr/share/nodrium/cache) pacman ile
  # kurulur; uygulama --no-sandbox ile calistigi icin ozel izin gerekmez ve
  # dosya izinleri paketin kendisinden gelir. (Archiso file_permissions adimi
  # paket kurulumundan ONCE calistigi icin buraya yazmak yalnizca "dosya yok"
  # uyarisi uretir.)

  # --- pacman -Syu sonrasi DEOX guncellemesi ---
  # Kanca betigi calistirilabilir olmali.
  ["/usr/local/bin/nodrium-deox-sync"]="0:0:755"
  ["/usr/share/libalpm/hooks/50-nodrium-deox-sync.hook"]="0:0:644"

  # --- ALHP kismi guncelleme korumasi ---
  # PreTransaction kancasi; betik 1 donerse pacman islemi iptal edilir.
  ["/usr/local/bin/nodrium-alhp-guard"]="0:0:755"
  ["/usr/share/libalpm/hooks/40-nodrium-alhp-guard.hook"]="0:0:644"

  ["/etc/sudoers.d/10-live"]="0:0:0440"
)