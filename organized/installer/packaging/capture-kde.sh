#!/usr/bin/env bash
# capture-kde.sh — Kurulu bir Nodrium/KDE disk imajındaki TÜM kişisel KDE
# özelleştirmelerini alıp ISO iskeletine (airootfs/etc/skel) kopyalar.
#
# Kullanım:
#   sudo ./packaging/capture-kde.sh <disk-imaji.qcow2|/dev/sdX> [kullanici]
#
# Örnek:
#   sudo ./packaging/capture-kde.sh /mnt/nodrium-build/disk-final.qcow2 nodrium
#
# Kopyalananlar (kullanıcı evinden, birebir):
#   .config/  (plasma-org.kde.plasma.desktop-appletsrc, kwinrc, kdeglobals,
#              plasmarc, plasmashellrc, kglobalshortcutsrc, dolphinrc, katerc …)
#   .local/   (plasmoidler, global tema, ikonlar, imleçler, renk şemaları)
#   .gtkrc-2.0, .gtkrc-2.0-kde4, .xinitrc, .bash_profile, .bashrc,
#   .zshrc, .zprofile, .p10k.zsh
#   Desktop/  (kısayollar)
#
# /usr/share içinden yalnızca görsel varlıklar (şişirmemek için seçili):
#   wallpapers, plasma/{desktoptheme,look-and-feel,shelltheme},
#   color-schemes, aurorae, sddm/themes, fonts (varsa)
#
# Paket olarak kurulmuş tema/ikon/font paketleri kopyalanmaz (ISO'ya paket
# olarak eklenmeleri gerekir); betik bunları listeler.
set -euo pipefail

IMG="${1:-}"
USER_NAME="${2:-nodrium}"
PROFILE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SKEL="$PROFILE_DIR/airootfs/etc/skel"

if [[ -z "$IMG" ]]; then
    echo "Kullanım: sudo $0 <disk-imaji.qcow2|/dev/sdX> [kullanici]" >&2
    exit 2
fi
if [[ $EUID -ne 0 ]]; then
    echo "Bu betik root (sudo) ile çalışmalıdır." >&2
    exit 2
fi
[[ -d "$SKEL" ]] || { echo "airootfs/etc/skel bulunamadı: $SKEL" >&2; exit 2; }

MNT="$(mktemp -d /tmp/capture-kde.XXXXXX)"
NBD=""
LOOP=""
cleanup() {
    if mountpoint -q "$MNT"; then umount -l "$MNT" || true; fi
    if [[ -n "$NBD" ]]; then qemu-nbd --disconnect "$NBD" >/dev/null 2>&1 || true; fi
    if [[ -n "$LOOP" ]]; then losetup -d "$LOOP" >/dev/null 2>&1 || true; fi
    rmdir "$MNT" 2>/dev/null || true
}
trap cleanup EXIT

# --- Kaynağı bağla ---
if [[ -b "$IMG" ]]; then
    SRC_DISK="$IMG"
elif [[ -f "$IMG" ]]; then
    modprobe nbd max_part=16 2>/dev/null || true
    NBD=""
    for dev in /dev/nbd*; do
        [[ -b "$dev" ]] || continue
        if qemu-nbd --connect="$dev" --read-only "$IMG" 2>/dev/null; then
            NBD="$dev"
            break
        fi
    done
    [[ -n "$NBD" ]] || { echo "Boş nbd aygıtı bulunamadı (modprobe nbd)." >&2; exit 1; }
    SRC_DISK="$NBD"
else
    echo "Kaynak bulunamadı: $IMG" >&2
    exit 1
fi
udevadm settle 2>/dev/null || sleep 1

# --- Kök bölümü bul (en büyük ext4/btrfs/xfs) ---
# DİKKAT: büyük/soğuk qcow2 imajlarında nbd üzerinden bölüm tablosu hemen
# görünmeyebiliyor. Tek denemede pes etmek yerine partprobe + kısa bekleme
# ile 30 saniyeye kadar yeniden denenir (daha önce "kök bölüm bulunamadı"
# hatası bu yüzden alınıyordu).
find_root_part() {
    lsblk -lnpo NAME,FSTYPE,SIZE "$SRC_DISK" 2>/dev/null \
    | awk '$2 ~ /^(ext4|btrfs|xfs)$/ {print $3, $1}' \
    | sort -nr | head -1 | awk '{print $2}'
}

ROOT_PART=""
for deneme in $(seq 1 30); do
    ROOT_PART="$(find_root_part)"
    if [[ -n "$ROOT_PART" ]]; then break; fi
    if [[ -b "$SRC_DISK" ]]; then partprobe "$SRC_DISK" 2>/dev/null || true; fi
    udevadm settle 2>/dev/null || true
    sleep 1
done
if [[ -z "$ROOT_PART" ]] && blkid -o value -s TYPE "$SRC_DISK" 2>/dev/null | grep -qE '^(ext4|btrfs|xfs)$'; then
    ROOT_PART="$SRC_DISK"
fi
[[ -n "$ROOT_PART" ]] || { echo "Kök bölümü (ext4/btrfs/xfs) bulunamadı." >&2; exit 1; }
echo "Kök bölüm: $ROOT_PART"
# Temiz kapanmamış imajlarda journal replay gerektiği için ilk deneme
# başarısız olabilir; noload ile salt okunur bağlanır (imaja YAZILMAZ).
mount -o ro "$ROOT_PART" "$MNT" 2>/dev/null \
    || mount -o ro,noload "$ROOT_PART" "$MNT"

HOME_DIR="$MNT/home/$USER_NAME"
[[ -d "$HOME_DIR" ]] || { echo "Kullanıcı evi yok: /home/$USER_NAME" >&2; exit 1; }
echo "Kullanıcı evi: $USER_NAME"

# --- Kişisel dosyalar: birebir ---
# NOT: Masaüstü klasörü (Desktop / Masaüstü) BİLİNÇLİ OLARAK kopyalanmaz.
# Buraya konan kısayollar (özellikle nodrium-installer.desktop) yalnız canlı
# ortam içindir; ayrıca eski "Desktop" adlı klasörün iskelete geri gelmesi
# masaüstünde klasör karmaşasına yol açıyordu. XDG adları user-dirs.dirs'ten
# gelir, iskelet klasörleri Türkçedir.
for item in .config .local .gtkrc-2.0 .gtkrc-2.0-kde4 .xinitrc \
            .bash_profile .bashrc .zshrc .zprofile .p10k.zsh; do
    if [[ -e "$HOME_DIR/$item" ]]; then
        mkdir -p "$(dirname "$SKEL/$item")"
        rm -rf "${SKEL:?}/$item"
        cp -a "$HOME_DIR/$item" "$SKEL/$item"
        echo "  + $item"
    fi
done

# İskelette İngilizce klasör kalıntısı olmasın (masaüstünde klasör yağmuru).
rm -rf "$SKEL/Desktop" "$SKEL/Documents" "$SKEL/Downloads" "$SKEL/Music" \
       "$SKEL/Pictures" "$SKEL/Public" "$SKEL/Templates" "$SKEL/Videos"

# --- Sistem geneli görsel varlıklar ---
# Yalnızca PAKETLERE AİT OLMAYAN dosyalar kopyalanır. Depodan gelen bir dosyayı
# airootfs'e koymak mkarchiso sırasında pacman'de "exists in filesystem"
# hatasına yol açar (o dosyalar zaten pacstrap ile kurulur). Kullanıcının sonradan
# eklediği duvar kağıtları/temalar/ikonlar ise paket veritabanında yoktur → kopyalanır.
OWNED="$(mktemp /tmp/capture-owned.XXXXXX)"
CAND="$(mktemp /tmp/capture-cand.XXXXXX)"
NEWF="$(mktemp /tmp/capture-new.XXXXXX)"
if compgen -G "$MNT/var/lib/pacman/local/*/files" >/dev/null 2>&1; then
    for db in "$MNT"/var/lib/pacman/local/*/files; do
        awk 'f{print} /^%FILES%$/{f=1}' "$db"
    done | LC_ALL=C sort -u > "$OWNED"
fi
for item in usr/share/wallpapers \
            usr/share/plasma/desktoptheme \
            usr/share/plasma/look-and-feel \
            usr/share/plasma/shelltheme \
            usr/share/color-schemes \
            usr/share/aurorae \
            usr/share/sddm/themes \
            usr/share/fonts; do
    [[ -d "$MNT/$item" ]] || continue
    ( cd "$MNT" && find "$item" \( -type f -o -type l \) -print ) | LC_ALL=C sort -u > "$CAND"
    LC_ALL=C comm -23 "$CAND" "$OWNED" > "$NEWF"
    n=0
    while IFS= read -r rel; do
        mkdir -p "$PROFILE_DIR/airootfs/$(dirname "$rel")"
        cp -a "$MNT/$rel" "$PROFILE_DIR/airootfs/$rel"
        n=$((n + 1))
    done < "$NEWF"
    [[ $n -gt 0 ]] && echo "  + /$item ($n paket-dışı dosya)"
done
rm -f "$OWNED" "$CAND" "$NEWF"

# --- Paket olarak kurulmuş tema/ikon/font paketlerini raporla ---
echo
echo "Paket olarak kurulu görsel bileşenler (ISO'ya paket olarak eklenmeli):"
ls "$MNT/var/lib/pacman/local" 2>/dev/null \
    | grep -Ei 'theme|icon|font|papirus|breeze|sddm|aurorae|kvantum|latte|plasma' \
    | sed 's/-[0-9].*//' | sort -u | sed 's/^/  - /' || true

# --- İzin/sahiplik düzeltmesi ---
chown -R "$(id -u):$(id -g)" "$SKEL" 2>/dev/null || true
find "$SKEL" -type d -exec chmod 755 {} + 2>/dev/null || true
find "$SKEL" -type f -exec chmod 644 {} + 2>/dev/null || true
find "$SKEL" -type f -name '*.sh' -exec chmod 755 {} + 2>/dev/null || true

echo
echo "Tamamlandı. Özelleştirmeler: $SKEL"
du -sh "$SKEL" 2>/dev/null | sed 's/^/  boyut: /'
