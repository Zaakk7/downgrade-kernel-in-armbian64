#!/usr/bin/env bash
#
# Downgrade Armbian/OpenHub kernel to 5.15.201-ophub
# Target: STB HG680P / B860H (Armbian 64-bit, OpenHub boot layout)
#
# IMPORTANT:
# 1. Edit GITHUB_USER, GITHUB_REPO, and GITHUB_BRANCH below.
# 2. Put both DTB files in the repository root.
# 3. Put 5.15.201.tar.gz in GitHub Releases (tag: v5.15.201).
# 4. Run as root: sudo bash script.sh

set -Eeuo pipefail

# =========================
# GitHub repository settings
# =========================
GITHUB_USER="Zaakk7"
GITHUB_REPO="downgrade-kernel-in-armbian64"
GITHUB_BRANCH="main"

RELEASE_TAG="v5.15.201"
KERNEL_ARCHIVE="5.15.201.tar.gz"
KERNEL_URL="https://github.com/${GITHUB_USER}/${GITHUB_REPO}/releases/download/${RELEASE_TAG}/${KERNEL_ARCHIVE}"

DTB_FILES=(
    "meson-gxl-s905x-b860h.dtb"
    "meson-gxl-s905x-p212.dtb"
)

KERNEL_VERSION="5.15.201-ophub"

BOOT_DIR="/boot"
DTB_DIR="/boot/dtb/amlogic"
MODULES_DIR="/lib/modules"
UENV_FILE="/boot/uEnv.txt"

# =========================
# Helper functions
# =========================
log()  { echo -e "\n[INFO] $*"; }
warn() { echo -e "\n[PERINGATAN] $*" >&2; }
die()  { echo -e "\n[ERROR] $*" >&2; exit 1; }

cleanup() {
    if [[ -n "${WORK_DIR:-}" && -d "${WORK_DIR:-}" ]]; then
        rm -rf "$WORK_DIR"
    fi
}
trap cleanup EXIT

on_error() {
    local line="${1:-unknown}"
    echo -e "\n[ERROR] Proses gagal pada baris ${line}."
    echo "Periksa pesan error di atas. Backup tersedia di: ${BACKUP_DIR:-belum dibuat}"
    exit 1
}
trap 'on_error $LINENO' ERR

# =========================
# Pre-install checks
# =========================
[[ $EUID -eq 0 ]] || die "Jalankan script sebagai root: sudo bash script.sh"

[[ "$GITHUB_USER" != "GANTI_USERNAME" && "$GITHUB_REPO" != "GANTI_NAMA_REPO" ]] || \
    die "Edit GITHUB_USER dan GITHUB_REPO di bagian atas script.sh terlebih dahulu."

[[ -d "$BOOT_DIR" ]] || die "Folder /boot tidak ditemukan."
[[ -d "$DTB_DIR" ]] || die "Folder $DTB_DIR tidak ditemukan. Pastikan DTB directory tersedia."

ARCH="$(dpkg --print-architecture 2>/dev/null || true)"
[[ "$ARCH" == "arm64" ]] || warn "Arsitektur terdeteksi '$ARCH', bukan arm64. Pastikan image sesuai perangkat."

if [[ -f /etc/armbian-release ]]; then
    log "Armbian terdeteksi."
else
    warn "File /etc/armbian-release tidak ditemukan. Melanjutkan dengan asumsi layout OpenHub."
fi

command -v curl >/dev/null 2>&1 || die "curl belum terpasang. Install dengan: apt update && apt install curl -y"
command -v tar  >/dev/null 2>&1 || die "tar tidak ditemukan."

BASE_URL="https://raw.githubusercontent.com/${GITHUB_USER}/${GITHUB_REPO}/${GITHUB_BRANCH}"
WORK_DIR="$(mktemp -d /tmp/hg680p-kernel-XXXXXX)"
BACKUP_DIR="/root/kernel-backup-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BACKUP_DIR"

log "Repository: https://github.com/${GITHUB_USER}/${GITHUB_REPO}"
log "Backup konfigurasi dan kernel saat ini ke: $BACKUP_DIR"

# =========================
# Backup current boot files
# =========================
for file in zImage uInitrd uEnv.txt; do
    if [[ -f "$BOOT_DIR/$file" ]]; then
        cp -a "$BOOT_DIR/$file" "$BACKUP_DIR/"
    fi
done

if [[ -d "$DTB_DIR" ]]; then
    cp -a "$DTB_DIR" "$BACKUP_DIR/dtb-amlogic"
fi

# =========================
# Download kernel and DTB
# =========================
log "Mengunduh arsip kernel dari GitHub..."
curl -fL --retry 3 \
    "$KERNEL_URL" \
    -o "$WORK_DIR/$KERNEL_ARCHIVE"

log "Mengunduh kedua DTB dari GitHub..."

for DTB_FILE in "${DTB_FILES[@]}"; do
    log "Mengunduh $DTB_FILE..."

    curl -fL --retry 3 --connect-timeout 20 \
        "$BASE_URL/$DTB_FILE" \
        -o "$WORK_DIR/$DTB_FILE"

    [[ -s "$WORK_DIR/$DTB_FILE" ]] || die "File DTB $DTB_FILE kosong atau gagal diunduh."
done

[[ -s "$WORK_DIR/$KERNEL_ARCHIVE" ]] || die "Arsip kernel kosong atau gagal diunduh."

# =========================
# Extract outer archive
# =========================
log "Mengekstrak arsip kernel..."
tar -xzf "$WORK_DIR/$KERNEL_ARCHIVE" -C "$WORK_DIR"

BOOT_ARCHIVE="$(find "$WORK_DIR" -type f -name 'boot-5.15.201-ophub.tar.gz' -print -quit)"
MODULES_ARCHIVE="$(find "$WORK_DIR" -type f -name 'modules-5.15.201-ophub.tar.gz' -print -quit)"

[[ -n "$BOOT_ARCHIVE" ]] || die "boot-5.15.201-ophub.tar.gz tidak ditemukan di dalam arsip."
[[ -n "$MODULES_ARCHIVE" ]] || die "modules-5.15.201-ophub.tar.gz tidak ditemukan di dalam arsip."

# =========================
# Extract boot and modules
# =========================
EXTRACT_DIR="$WORK_DIR/extracted"
mkdir -p "$EXTRACT_DIR"

log "Mengekstrak boot kernel..."
tar -xzf "$BOOT_ARCHIVE" -C "$EXTRACT_DIR"

log "Mengekstrak modules kernel..."
tar -xzf "$MODULES_ARCHIVE" -C "$EXTRACT_DIR"

# Locate required kernel files
KERNEL_IMAGE="$(find "$EXTRACT_DIR" -type f -name 'vmlinuz-5.15.201-ophub' -print -quit)"
INITRD_IMAGE="$(find "$EXTRACT_DIR" -type f -name 'uInitrd-5.15.201-ophub' -print -quit)"
MODULES_SOURCE="$(find "$EXTRACT_DIR" -type d -name '5.15.201-ophub' -print -quit)"
CONFIG_FILE="$(find "$EXTRACT_DIR" -type f -name 'config-5.15.201-ophub' -print -quit)"
SYSTEM_MAP="$(find "$EXTRACT_DIR" -type f -name 'System.map-5.15.201-ophub' -print -quit)"

[[ -n "$KERNEL_IMAGE" ]] || die "File vmlinuz-5.15.201-ophub tidak ditemukan."
[[ -n "$INITRD_IMAGE" ]] || die "File uInitrd-5.15.201-ophub tidak ditemukan."
[[ -n "$MODULES_SOURCE" ]] || die "Folder modules 5.15.201-ophub tidak ditemukan."

# =========================
# Install kernel and initrd
# =========================
log "Memasang kernel ke /boot/zImage..."
install -m 0644 "$KERNEL_IMAGE" "$BOOT_DIR/zImage"

log "Memasang initrd ke /boot/uInitrd..."
install -m 0644 "$INITRD_IMAGE" "$BOOT_DIR/uInitrd"

# =========================
# Install modules
# =========================
log "Memasang modules ke $MODULES_DIR/..."
mkdir -p "$MODULES_DIR"
rm -rf "$MODULES_DIR/$KERNEL_VERSION"
cp -a "$MODULES_SOURCE" "$MODULES_DIR/"

# =========================
# Optional config and System.map
# =========================
if [[ -n "$CONFIG_FILE" ]]; then
    install -m 0644 "$CONFIG_FILE" "$BOOT_DIR/"
fi

if [[ -n "$SYSTEM_MAP" ]]; then
    install -m 0644 "$SYSTEM_MAP" "$BOOT_DIR/"
fi

# =========================
# Install DTB
# =========================
log "Memasang kedua DTB..."

for DTB_FILE in "${DTB_FILES[@]}"; do
    install -m 0644 "$WORK_DIR/$DTB_FILE" "$DTB_DIR/$DTB_FILE"
    log "DTB berhasil dipasang: $DTB_FILE"
done

# =========================
# Configure uEnv.txt
# =========================
log "Memeriksa konfigurasi $UENV_FILE..."

if [[ ! -f "$UENV_FILE" ]]; then
    warn "$UENV_FILE belum tersedia. Konfigurasi DTB perlu diperiksa secara manual."
else
    log "Mempertahankan konfigurasi DTB yang sudah ada di uEnv.txt."
fi

# =========================
# Cleanup kernel installation leftovers in /root
# =========================
# Hapus hanya nama yang spesifik agar file pengguna lainnya tetap aman.
log "Membersihkan arsip dan folder kernel sementara di /root..."

if [[ -f /root/5.15.201.tar.gz ]]; then
    rm -f -- /root/5.15.201.tar.gz
    log "Dihapus: /root/5.15.201.tar.gz"
fi

if [[ -d /root/5.15.201 ]]; then
    rm -rf -- /root/5.15.201
    log "Dihapus: /root/5.15.201/"
fi

# =========================
# Verify installation
# =========================
log "Memeriksa file hasil instalasi..."

[[ -s "$BOOT_DIR/zImage" ]] || die "/boot/zImage tidak ditemukan atau kosong."
[[ -s "$BOOT_DIR/uInitrd" ]] || die "/boot/uInitrd tidak ditemukan atau kosong."
[[ -d "$MODULES_DIR/$KERNEL_VERSION" ]] || die "Modules $KERNEL_VERSION tidak ditemukan."
for DTB_FILE in "${DTB_FILES[@]}"; do
    [[ -s "$DTB_DIR/$DTB_FILE" ]] || die "DTB $DTB_FILE tidak ditemukan."
done

echo
echo "=========================================="
echo " INSTALASI KERNEL SELESAI"
echo "=========================================="
echo "Kernel target : $KERNEL_VERSION"
echo "Kernel image  : $BOOT_DIR/zImage"
echo "Initrd        : $BOOT_DIR/uInitrd"
echo "Modules       : $MODULES_DIR/$KERNEL_VERSION"
echo "DTB           :"
for DTB_FILE in "${DTB_FILES[@]}"; do
    echo "                $DTB_DIR/$DTB_FILE"
done
echo "Konfigurasi   : $UENV_FILE"
echo "Backup        : $BACKUP_DIR"
echo
echo "Kernel yang sedang berjalan saat ini:"
uname -r
echo
warn "Kernel baru akan aktif setelah perangkat di-reboot."
echo "Setelah reboot, verifikasi dengan perintah: uname -r"
echo "Output yang diharapkan: $KERNEL_VERSION"
echo
read -r -p "Reboot sekarang? [y/N]: " answer
if [[ "$answer" =~ ^[Yy]$ ]]; then
    reboot
else
    echo "Reboot dibatalkan. Silakan reboot secara manual setelah siap."
fi
