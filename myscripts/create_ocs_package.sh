#!/bin/bash

# =================================================================
# Script untuk membuat OCS Inventory Package secara otomatis (VERSI FINAL AKURAT)
# =================================================================

# --- Konfigurasi ---
OCS_DOWNLOAD_DIR="/var/lib/ocsinventory-reports/download"
DB_USER="ocsuser"
DB_PASS="ocspass"
DB_NAME="ocsweb"
DB_HOST="ocsinventory-db"
WWW_USER="www-data"

# --- Validasi Input ---
if [ "$#" -ne 3 ]; then
    echo "Usage: $0 <URL_FILE_EXE> \"<NAMA_PAKET>\" \"<PARAMETER_INSTALASI>\""
    exit 1
fi

# --- Pengecekan Dependency ---
for cmd in wget zip md5sum mysql stat; do
  if ! command -v $cmd &> /dev/null; then
    echo "❌ Error: Perintah '$cmd' tidak ditemukan. Mohon install terlebih dahulu."
    exit 1
  fi
done

EXE_URL="$1"
PACKAGE_NAME="$2"
INSTALL_PARAMS="$3"
EXE_FILENAME=$(basename "$EXE_URL")

# --- 1. Persiapan dan Download ---
echo "⚙️  1. Membuat direktori kerja sementara..."
TMP_DIR=$(mktemp -d)
cd "$TMP_DIR" || exit

echo "⚙️  2. Mengunduh file dari $EXE_URL..."
wget -q -O "$EXE_FILENAME" "$EXE_URL"
if [ $? -ne 0 ]; then
    echo "❌ Error: Gagal mengunduh file."
    rm -rf "$TMP_DIR"
    exit 1
fi
echo "✅ File berhasil diunduh: $EXE_FILENAME"

# --- 2. Membuat Struktur Package ---
PACKAGE_ID=$(date +%s)
PACKAGE_DIR="$OCS_DOWNLOAD_DIR/$PACKAGE_ID"
PAYLOAD_ZIP_NAME="$PACKAGE_ID-1.zip"
INFO_FILE_NAME="info"

echo "⚙️  3. Membuat struktur package dengan ID: $PACKAGE_ID"
mkdir -p "$PACKAGE_DIR"

echo "⚙️  4. Mengompres payload menjadi $PAYLOAD_ZIP_NAME..."
zip -qj "$PAYLOAD_ZIP_NAME" "$EXE_FILENAME"
if [ ! -f "$PAYLOAD_ZIP_NAME" ]; then
    echo "❌ Error: Gagal membuat file Zip."
    rm -rf "$TMP_DIR"
    exit 1
fi

# --- 3. Menghitung Hash, Ukuran, dan Membuat File Info ---
echo "⚙️  5. Menghitung MD5 hash dan ukuran file Zip..."
MD5_HASH=$(md5sum "$PAYLOAD_ZIP_NAME" | awk '{print $1}')
# ===== BARIS BARU: Menghitung ukuran file dalam byte =====
ZIP_FILE_SIZE=$(stat -c%s "$PAYLOAD_ZIP_NAME")
echo "   -> Hash: $MD5_HASH"
echo "   -> Ukuran: $ZIP_FILE_SIZE bytes"

echo "⚙️  6. Membuat file 'info' XML..."
LAUNCH_COMMAND="$EXE_FILENAME $INSTALL_PARAMS"

cat << EOF > "$INFO_FILE_NAME"
<?xml version="1.0" encoding="UTF-8"?>
<DOWNLOAD ID="$PACKAGE_ID" PRI="5" ACT="LAUNCH" DIGEST="$MD5_HASH" PROTO="HTTPS" FRAGS="1" DIGEST_ALGO="MD5" DIGEST_ENCODE="Hexa" NAME="$LAUNCH_COMMAND" NOTIFY_USER="0" NOTIFY_TEXT="" NOTIFY_COUNTDOWN="" NOTIFY_CAN_ABORT="0" NOTIFY_CAN_DELAY="0" NEED_DONE_ACTION="0" NEED_DONE_ACTION_TEXT="" GARDEFOU="rien" />
EOF

# --- 4. Finalisasi dan Memasukkan ke Database ---
echo "⚙️  7. Memindahkan file package ke direktori OCS..."
mv "$PAYLOAD_ZIP_NAME" "$PACKAGE_DIR/"
mv "$INFO_FILE_NAME" "$PACKAGE_DIR/"

echo "⚙️  8. Mengubah kepemilikan file ke $WWW_USER..."
chown -R $WWW_USER:$WWW_USER "$PACKAGE_DIR"

echo "⚙️  9. Memasukkan entri ke database '$DB_NAME'..."
# ===== QUERY SQL FINAL YANG DISESUAIKAN DENGAN SKEMA ANDA =====
SQL_QUERY="INSERT INTO download_available (FILEID, NAME, PRIORITY, FRAGMENTS, SIZE, OSNAME, COMMENT) VALUES ('$PACKAGE_ID', '$PACKAGE_NAME', '5', '1', '$ZIP_FILE_SIZE', 'ALL', 'info');"

mysql -u"$DB_USER" -p"$DB_PASS" -h "$DB_HOST" "$DB_NAME" -e "$SQL_QUERY"
if [ $? -ne 0 ]; then
    echo "❌ Error: Gagal memasukkan data ke database. Cek kredensial dan query SQL."
    rm -rf "$PACKAGE_DIR"
    rm -rf "$TMP_DIR"
    exit 1
fi

# --- 5. Cleanup ---
echo "⚙️ 10. Membersihkan direktori sementara..."
rm -rf "$TMP_DIR"

echo "========================================================"
echo "✅ SUKSES! Package '$PACKAGE_NAME' telah dibuat."
echo "   ID Paket: $PACKAGE_ID"
echo "   Silakan buka Web GUI OCS untuk mengaktifkan dan mendeploy paket ini."
echo "========================================================"
