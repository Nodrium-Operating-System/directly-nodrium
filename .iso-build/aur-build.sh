#!/usr/bin/env bash
# Nodrium OS ISO için AUR'dan derlenen paketler.
# Root OLMAYAN (builder) kullanıcı olarak çalıştırılır: runuser -u builder -- bash aur-build.sh /localrepo
#
# DURUM (2026-10): bu script HIC BIR YERDEN CAGRILMIYOR. entrypoint.sh aur-build.sh'i
# calistirmiyor, dolayisiyla host-run.sh'in `docker cp nodrium-iso-build:/localrepo/.`
# satiri da her zaman bos bir dizi kopyalamaya calisir. Ayrica ne ckbcomp ne de
# mkinitcpio-openswap packages.x86_64 icinde yer aliyor, yani su an ISO derlemesi
# bunlara ihtiyac duymuyor. Ya entrypoint.sh'e baglanmali ya da tamamen
# kaldirilmali; su haliyle calistirilirsa asagidaki guard'lar olmadan
# "unbound variable" / "No such file or directory" ile hicbir sey yapmadan cokuyor.
set -euo pipefail

REPO="${1:-/localrepo}"
AUR_DIR="${AUR_DIR:-/home/builder/aur}"
export HOME="${HOME:-/home/builder}"

if [[ ! -d "$AUR_DIR" ]]; then
    echo "[AUR] HATA: AUR calisma dizini yok: $AUR_DIR" >&2
    echo "       (once 'mkdir -p $AUR_DIR' ve builder kullanicisi olusturun)" >&2
    exit 1
fi
mkdir -p "$REPO"
cd "$AUR_DIR"

# Bazi paketler resmi Arch depolarinda yok (yalniz AUR).
# neofetch da AUR'a taşındı; fastfetch yanında opsiyonel olarak ekliyoruz.
AUR_PKGS=(ckbcomp mkinitcpio-openswap)

for p in "${AUR_PKGS[@]}"; do
    if compgen -G "$REPO/$p-*.pkg.tar.zst" >/dev/null 2>&1; then
        echo "[AUR] $p zaten derlenmis, atlaniyor"
        continue
    fi
    if ! command -v makepkg >/dev/null 2>&1; then
        echo "[AUR] HATA: makepkg bulunamadi (base-devel gerekli)" >&2
        exit 1
    fi
    echo "[AUR] $p indiriliyor..."
    curl -fsSLo "$p.tar.gz" "https://aur.archlinux.org/cgit/aur.git/snapshot/$p.tar.gz"
    rm -rf "$p"
    mkdir "$p"
    tar -xzf "$p.tar.gz" -C "$p" --strip-components=1
    cd "$p"
    echo "[AUR] $p derleniyor (makepkg)..."
    # --skippgpcheck: bazi AUR PKGBUILD'larinda git kaynagi icin GPG anahtari dogrulanamiyor
    makepkg -s --noconfirm -f --skippgpcheck
    cp ./*.pkg.tar.zst "$REPO"/
    cd "$AUR_DIR"
done

# Derlenen paketleri pacman'in gorebilecegi tek bir veritabanina bagla.
# repo-add calistirilmazsa .pkg.tar.zst dosyalari pacman tarafindan cozumlenemez
# (airootfs'te ayni sorun vardi, orada customize_airootfs.sh icinde duzeltildi).
if command -v repo-add >/dev/null 2>&1; then
    shopt -s nullglob
    _pkgs=("$REPO"/*.pkg.tar.zst)
    shopt -u nullglob
    if [[ ${#_pkgs[@]} -gt 0 ]]; then
        repo-add "$REPO/localrepo.db.tar" "${_pkgs[@]}" >/dev/null 2>&1 \
            && echo "[AUR] Veritabani olusturuldu: ${#_pkgs[@]} paket"
    fi
    unset _pkgs
fi

echo "[AUR] Tum paketler derlendi -> $REPO"
ls -lh "$REPO"
