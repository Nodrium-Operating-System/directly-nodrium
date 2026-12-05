#!/usr/bin/env bash
# Nodrium OS - ISO Derleme Scripti
# Nodrium OS - Archiso tabanlı
# Kullanım: sudo ./build.sh
# Gereksinimler: archiso, squashfs-tools, grub, edk2-ovmf, dosfstools, erofs-utils

set -euo pipefail

# Renkler
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PINK='\033[1;35m'
NC='\033[0m'

PROFILE_DIR="$(cd "$(dirname "$0")" && pwd)"
# Calisma/onbellek dizini ve cikti dizini ortam degiskenleriyle degistirilebilir
# (or. /tmp kucukse veya baska bir diskte derlemek isterseniz):
#   NODRIUM_WORK_DIR=/mnt/build NODRIUM_OUT_DIR=/mnt/build/out sudo ./build.sh
WORK_DIR="${NODRIUM_WORK_DIR:-/tmp/nodrium-build-work}"
OUT_DIR="${NODRIUM_OUT_DIR:-$PROFILE_DIR/out}"
ISO_NAME="nodrium-os-x86_64.iso"

log() { echo -e "${PINK}[Nodrium]${NC} $*"; }
ok() { echo -e "${GREEN}[OK]${NC} $*"; }
warn() { echo -e "${YELLOW}[UYARI]${NC} $*"; }
err() { echo -e "${RED}[HATA]${NC} $*"; }

check_root() {
    if [[ $EUID -ne 0 ]]; then
        err "Bu script root olarak çalıştırılmalı: sudo ./build.sh"
        exit 1
    fi
}

check_deps() {
    log "Bağımlılıklar kontrol ediliyor..."
    local deps=(mkarchiso mksquashfs grub-mkstandalone xorriso)
    local missing=()
    for dep in "${deps[@]}"; do
        if ! command -v "$dep" >/dev/null 2>&1; then
            missing+=("$dep")
        fi
    done
    if [[ ${#missing[@]} -gt 0 ]]; then
        err "Eksik bağımlılıklar: ${missing[*]}"
        echo "Kurmak için: pacman -S archiso squashfs-tools grub edk2-ovmf dosfstools erofs-utils"
        exit 1
    fi
    # archiso sürüm kontrol
    if ! pacman -Q archiso >/dev/null 2>&1; then
        warn "archiso paketi yüklü değil gibi görünüyor"
    fi
    ok "Bağımlılıklar tamam"
}

prepare_workdir() {
    log "Çalışma dizini hazırlanıyor: $WORK_DIR"
    # GÜVENLİK 1: WORK_DIR makul, mutlak bir alt dizin olmalı (asla "/" olmasın).
    if [[ -z "$WORK_DIR" || "$WORK_DIR" == "/" || "$WORK_DIR" != /* || "$WORK_DIR" != */* ]]; then
        err "Geçersiz WORK_DIR: '$WORK_DIR' (mutlak bir alt dizin olmalı)"
        exit 1
    fi
    # GÜVENLİK 2: Önceki derlemeden kalan bind-mount'lar (ör. airootfs/dev -> host
    # /dev) açıkken `rm -rf`, bağlı GERÇEK host dizinlerine sızıp düğüm siler
    # (bir kez /dev/null'ı sildi). Bu yüzden rm'den ÖNCE WORK_DIR altındaki TÜM
    # mount'ları en derinden başlayarak sök.
    if [[ -d "$WORK_DIR" ]]; then
        if command -v findmnt >/dev/null 2>&1; then
            while IFS= read -r _mnt; do
                [[ -n "$_mnt" ]] || continue
                umount -l "$_mnt" 2>/dev/null || true
            done < <(findmnt -Rno TARGET -- "$WORK_DIR" 2>/dev/null | sort -r)
        fi
        # findmnt olsa da olmasa da bilinen archiso mount noktalarını dene
        for _m in "$WORK_DIR"/*/airootfs/dev/pts \
                  "$WORK_DIR"/*/airootfs/dev/shm \
                  "$WORK_DIR"/*/airootfs/dev/mqueue \
                  "$WORK_DIR"/*/airootfs/dev/hugepages \
                  "$WORK_DIR"/*/airootfs/dev \
                  "$WORK_DIR"/*/airootfs/proc \
                  "$WORK_DIR"/*/airootfs/sys \
                  "$WORK_DIR"/*/airootfs/run \
                  "$WORK_DIR"/*/airootfs/tmp; do
            if mountpoint -q "$_m" 2>/dev/null; then
                umount -l "$_m" 2>/dev/null || true
            fi
        done
    fi
    rm -rf "$WORK_DIR"
    mkdir -p "$WORK_DIR" "$OUT_DIR"
    ok "Çalışma dizini hazır"
}

copy_profile() {
    log "Archiso profil dosyaları kopyalanıyor..."
    # Nodrium OS profilini çalışma dizinine kopyala (kendisi hariç out ve work)
    # mkarchiso doğrudan profil dizinini kullanır, bu yüzden sadece doğrulama yapıyoruz
    if [[ ! -f "$PROFILE_DIR/profiledef.sh" ]]; then
        err "profiledef.sh bulunamadı! Profil dizini hatalı"
        exit 1
    fi
    if [[ ! -f "$PROFILE_DIR/packages.x86_64" ]]; then
        err "packages.x86_64 bulunamadı!"
        exit 1
    fi
    ok "Profil dosyaları doğrulandı"
}

validate_packages() {
    log "Paket listesi doğrulanıyor..."
    # Paket listesinde yorum ve boş satırları sayma
    local count
    count=$(grep -v "^#" "$PROFILE_DIR/packages.x86_64" | grep -v "^$" | wc -l)
    log "Paket sayısı: $count"
    if [[ $count -lt 50 ]]; then
        warn "Paket sayısı düşük görünüyor ($count), liste eksik olabilir"
    fi
    # pacman.conf kontrol
    if ! grep -q "^\[multilib\]" "$PROFILE_DIR/pacman.conf"; then
        warn "pacman.conf içinde multilib deposu etkin değil"
    else
        ok "multilib etkin"
    fi
}

configure_pacman() {
    log "pacman.conf yapılandırılıyor (multilib dahil)..."
    # Zaten profil içinde var, sadece bilgi ver
    ok "pacman.conf hazır"
}

setup_airootfs() {
    log "airootfs dosya sistemi kontrol ediliyor..."
    local scripts=(
        "airootfs/usr/local/bin/nodrium-dx-pkg"
        "airootfs/usr/local/bin/nodrium-deox-sync"
        "airootfs/usr/local/bin/nodrium-alhp-guard"
        "airootfs/usr/local/bin/nodrium-first-run"
    )
    for s in "${scripts[@]}"; do
        if [[ -f "$PROFILE_DIR/$s" ]]; then
            chmod +x "$PROFILE_DIR/$s"
            ok "Çalıştırılabilir: $s"
        else
            warn "Bulunamadı: $s"
        fi
    done
}

setup_dx_pkg() {
    # dx_pkg — derlemede uygulanacak DEOX paketleri.
    #
    # Tek kaynak depo kökündeki dx_pkg dosyasıdır; derleme sırasında
    # profilin içine (airootfs/etc/nodrium/dx_pkg) kopyalanır ki canlı
    # sistemde ve kurulumda okunabilsin.
    log "dx_pkg (DEOX paket listesi) hazırlanıyor..."
    if [[ ! -f "$PROFILE_DIR/dx_pkg" ]]; then
        warn "dx_pkg bulunamadı: $PROFILE_DIR/dx_pkg"
        return 0
    fi
    mkdir -p "$PROFILE_DIR/airootfs/etc/nodrium"
    cp -f "$PROFILE_DIR/dx_pkg" "$PROFILE_DIR/airootfs/etc/nodrium/dx_pkg"
    chmod 644 "$PROFILE_DIR/airootfs/etc/nodrium/dx_pkg"
    local count
    count=$(grep -vcE '^[[:space:]]*(#|$)' "$PROFILE_DIR/dx_pkg" 2>/dev/null || echo 0)
    ok "dx_pkg: $count satır (airootfs/etc/nodrium/dx_pkg)"
}

setup_themes() {
    log "Nodrium tema dosyaları kontrol ediliyor..."
    local theme_files=(
        "airootfs/usr/share/themes/Nodrium-Dark/gtk-3.0/gtk.css"
        "airootfs/usr/share/icons/Nodrium-Icons/index.theme"
        "grub/themes/nodrium/theme.txt"
        "airootfs/usr/share/grub/themes/nodrium/theme.txt"
        "airootfs/usr/share/nodrium/nodrium-logo.png"
    )
    for f in "${theme_files[@]}"; do
        if [[ -f "$PROFILE_DIR/$f" ]]; then
            ok "Tema: $f"
        else
            warn "Eksik tema: $f"
        fi
    done
}

setup_deox() {
    log "DEOX Desktop Uploader kontrol ediliyor..."
    # DEOX artik airootfs'e elle acilmaz; yerel depodaki .pkg.tar.zst olarak
    # gelir ve hem canli ortama (customize_airootfs.sh) hem hedefe (installer)
    # pacman ile kurulur.
    if compgen -G "$PROFILE_DIR/airootfs/usr/share/nodrium/cache/deox-desktop-uploader-*.pkg.tar.zst" >/dev/null; then
        ok "DEOX paketi önbellekte mevcut"
    else
        warn "DEOX paketi önbellekte bulunamadı: airootfs/usr/share/nodrium/cache/deox-desktop-uploader-*.pkg.tar.zst"
    fi
    if compgen -G "$PROFILE_DIR/airootfs/usr/share/nodrium/cache/yay-*.pkg.tar.zst" >/dev/null; then
        ok "yay paketi önbellekte mevcut"
    else
        warn "yay paketi önbellekte bulunamadı: airootfs/usr/share/nodrium/cache/yay-*.pkg.tar.zst"
    fi
}

setup_custom_tools() {
    log "Özel araçlar kontrol ediliyor..."
    # Nodrium OS'ta kalan uygulamalar: kurulum sihirbazı (artık yerel
    # depodaki bir .pkg.tar.zst) + DEOX yükleyici ve yay (yerel depodaki
    # paketler).
    if compgen -G "$PROFILE_DIR/airootfs/usr/share/nodrium/cache/nodrium-installer-*.pkg.tar.zst" >/dev/null; then
        ok "Paket: nodrium-installer"
    else
        warn "Eksik paket: nodrium-installer (packaging/nodrium-installer ile üretin)"
    fi
    if compgen -G "$PROFILE_DIR/airootfs/usr/share/nodrium/cache/deox-desktop-uploader-*.pkg.tar.zst" >/dev/null; then
        ok "Paket: deox-desktop-uploader"
    else
        warn "Eksik paket: deox-desktop-uploader"
    fi
    if compgen -G "$PROFILE_DIR/airootfs/usr/share/nodrium/cache/yay-*.pkg.tar.zst" >/dev/null; then
        ok "Paket: yay"
    else
        warn "Eksik paket: yay"
    fi
}

stage_kernels() {
    # Çekirdek paketleri ISO'ya gömülmez: kurulum sırasında ALHP
    # x86-64-vN depoları etkinleştirilir ve pacstrap linux-zen'i
    # o seviyeye göre derlenmiş halinden indirir (v2/v3/v4).
    # Saf-bore çekirdekleri ve repack-kernels.sh kaldırıldı.
    log "Çekirdek paketleri yerel depoya gömülmez (ALHP linux-zen akışı)..."
    ok "Çekirdek akışı hazır"
}

setup_systemd() {
    log "systemd servisleri yapılandırılıyor (live oturum için)..."
    # Live oturum için servislerin airootfs içinde var olduğunu varsay
    # NetworkManager, LightDM vb. zaten packages.x86_64 ile gelecek
    # Burada ek servis override'ları oluşturulabilir
    mkdir -p "$PROFILE_DIR/airootfs/etc/systemd/system" 2>/dev/null || true
    ok "systemd hazır"
}

setup_live_user() {
    log "Live kullanıcısı yapılandırılıyor (live / live)..."
    # Live user: live, otomatik giriş
    # Archiso varsayılan olarak live kullanıcı oluşturur, biz Nodrium için özelleştiriyoruz
    # /etc/passwd ve /etc/shadow archiso tarafından yönetilir.
    # NOT: live autologin getty@tty1.service.d/autologin.conf ile yapilir
    # (SDDM canli ortamda devre disi birakildi); lightdm kullanilmaz.
    ok "Live kullanıcı: live (otomatik giriş)"
}

build_squashfs() {
    log "squashfs sıkıştırması mkarchiso tarafından yapılacak..."
    ok "SquashFS ayarları profiledef.sh içinde tanımlı (zstd, compression-level 8)"
}

build_iso() {
    log "ISO dosyası oluşturuluyor... (bu işlem uzun sürebilir)"
    log "Profil: $PROFILE_DIR"
    log "Çıktı: $OUT_DIR"
    # Eski ISO'ları temizle
    rm -f "$OUT_DIR"/*.iso "$OUT_DIR"/*.sha256 "$OUT_DIR"/*.md5 2>/dev/null || true

    # mkarchiso çalıştır
    # Not: Bu komut temiz bir Arch Linux ortamında çalıştırılmalı
    if command -v mkarchiso >/dev/null 2>&1; then
        mkarchiso -v -w "$WORK_DIR" -o "$OUT_DIR" "$PROFILE_DIR" || {
            err "mkarchiso başarısız! Log: $WORK_DIR"
            exit 1
        }
        # Sürüm numarası yok (rolling): mkarchiso çıktısını düz
        # "nodrium-os-x86_64.iso" adına çevir.
        shopt -s nullglob
        for _iso in "$OUT_DIR"/nodrium-os-*.iso; do
            if [[ -e "$_iso" && "$(basename "$_iso")" != "$ISO_NAME" ]]; then
                mv -f "$_iso" "$OUT_DIR/$ISO_NAME"
            fi
        done
        shopt -u nullglob
        ok "ISO oluşturuldu"
        ls -lh "$OUT_DIR"/
    else
        warn "mkarchiso bulunamadı — simülasyon modunda çalışıyor"
        log "Gerçek derleme için Arch Linux'ta çalıştırın: sudo mkarchiso -v -w /tmp/nodrium-work -o ./out ./"
        # Simülasyon: sahte ISO oluştur
        mkdir -p "$OUT_DIR"
        echo "Nodrium OS - Simülasyon ISO (gerçek derleme Arch Linux gerektirir)" > "$OUT_DIR/$ISO_NAME.info"
        log "Simülasyon dosyası: $OUT_DIR/$ISO_NAME.info"
    fi
}

verify_live_image() {
    log "Canlı sistem kritik izinleri doğrulanıyor..."
    local sfs="$WORK_DIR/iso/arch/x86_64/airootfs.sfs"
    if [[ ! -f "$sfs" ]]; then
        warn "SquashFS bulunamadı; canlı izin doğrulaması atlandı"
        return 0
    fi
    if ! command -v unsquashfs >/dev/null 2>&1; then
        warn "unsquashfs bulunamadı; canlı izin doğrulaması atlandı"
        return 0
    fi
    local failed=0 rel expected line mode
    while IFS='|' read -r rel expected; do
        [[ -n "$rel" ]] || continue
        line="$(unsquashfs -ll "$sfs" "$rel" 2>/dev/null | grep -F "squashfs-root/${rel}" | head -1)"
        if [[ -z "$line" ]]; then
            err "ISO içinde yok: /$rel"
            failed=1
            continue
        fi
        mode="${line%% *}"
        if [[ "$mode" != "$expected" ]]; then
            err "ISO izni yanlış: /$rel → $mode (beklenen $expected)"
            failed=1
        fi
    done <<'EOF'
usr/local/bin/nodrium-alhp-guard|-rwxr-xr-x
usr/share/libalpm/hooks/40-nodrium-alhp-guard.hook|-rw-r--r--
usr/local/bin/nodrium-deox-sync|-rwxr-xr-x
EOF
    if (( failed )); then
        err "Canlı sistem izin doğrulaması BAŞARISIZ — bu ISO kullanılmamalı"
        exit 1
    fi
    ok "Canlı sistem izinleri doğru (kancalar çalıştırılabilir)"
}

generate_checksums() {
    log "Checksum dosyaları oluşturuluyor..."
    cd "$OUT_DIR"
    for iso in *.iso; do
        if [[ -f "$iso" ]]; then
            sha256sum "$iso" > "$iso.sha256" && ok "SHA256: $iso.sha256"
            md5sum "$iso" > "$iso.md5" && ok "MD5: $iso.md5"
            # Detaylı bilgi
            echo "ISO: $iso" > "$iso.info"
            echo "Boyut: $(du -h "$iso" | cut -f1)" >> "$iso.info"
            echo "Tarih: $(date -Iseconds)" >> "$iso.info"
            echo "Profil: Nodrium OS" >> "$iso.info"
            cat "$iso.info"
        fi
    done
    cd - >/dev/null
}

final_info() {
    echo ""
    echo -e "${PINK}═══════════════════════════════════════════${NC}"
    echo -e "${PINK}  Nodrium OS — Derleme Tamamlandı${NC}"
    echo -e "${PINK}═══════════════════════════════════════════${NC}"
    echo -e "  Çıktı dizini: ${GREEN}$OUT_DIR${NC}"
    ls -lh "$OUT_DIR"/ 2>/dev/null || echo "  (henüz ISO yok - simülasyon)"
    echo ""
    echo -e "  Kurulum için:"
    echo -e "    ${YELLOW}dd if=$OUT_DIR/nodrium-os-*.iso of=/dev/sdX bs=4M status=progress oflag=sync${NC}"
    echo -e "  veya Ventoy / Etcher ile yazdırın"
    echo ""
    echo -e "  Test:"
    echo -e "    ${YELLOW}qemu-system-x86_64 -enable-kvm -m 2048 -cdrom $OUT_DIR/nodrium-os-*.iso -boot d${NC}"
    echo ""
}

# --- ANA AKIŞ ---
main() {
    echo -e "${PINK}"
    cat <<'EOS'
  _   _ _           _    _    ___  ____
 | | | (_)_ __ ___ | | _(_)_ / _ \/ ___|
 | |_| | | '__/ _ \| |/ / / | | | \___ \
 |  _  | | | | (_) |   <| | |_| |___) |
 |_| |_|_|_|  \___/|_|\_\_|\___/|____/

  Nodrium OS — ISO Derleme Aracı
  Arch Linux tabanlı • Nodrium Installer • Nodrium gibi zarif
EOS
    echo -e "${NC}"

    check_root
    check_deps
    prepare_workdir
    copy_profile
    validate_packages
    configure_pacman
    setup_airootfs
    setup_dx_pkg
    setup_themes
    setup_deox
    setup_custom_tools
    stage_kernels
    setup_systemd
    setup_live_user
    build_squashfs
    build_iso
    verify_live_image
    generate_checksums
    final_info
}

main "$@"
