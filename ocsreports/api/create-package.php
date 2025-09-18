<?php
// /api/create-package.php

// Set header untuk response JSON
header('Content-Type: application/json');

// Hanya izinkan metode POST
if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    http_response_code(405); // Method Not Allowed
    echo json_encode(['status' => 'error', 'message' => 'Hanya metode POST yang diizinkan.']);
    exit();
}

// Ambil raw input JSON dari body request
$json_data = file_get_contents('php://input');
$data = json_decode($json_data);

// Validasi input
if (empty($data->url) || empty($data->packageName) || !isset($data->args)) {
    http_response_code(400); // Bad Request
    echo json_encode(['status' => 'error', 'message' => 'Input tidak lengkap. Pastikan url, packageName, dan args ada.']);
    exit();
}

// 1. Ambil data dari JSON
$url = $data->url;
$packageName = $data->packageName;
$args = $data->args;

// 2. Tentukan path absolut ke script shell Anda
//    PASTIKAN PATH INI BENAR!
$scriptPath = "/usr/share/ocsinventory-reports/myscripts/create_ocs_package.sh"; // Ganti dengan path absolut ke script Anda

// 3. Keamanan: Gunakan escapeshellarg untuk mencegah command injection
$safe_url = escapeshellarg($url);
$safe_packageName = escapeshellarg($packageName);
$safe_args = escapeshellarg($args);

// 4. Bangun perintah untuk dieksekusi di background
//    ' > /dev/null 2>&1 &' adalah kunci untuk menjalankannya di background
$command = "sudo {$scriptPath} {$safe_url} {$safe_packageName} {$safe_args} > /dev/null 2>&1 &";

// 5. Eksekusi perintah
shell_exec($command);

// 6. Berikan response sukses
//    Gunakan status code 202 Accepted, karena proses berjalan di background (asynchronous)
http_response_code(202);
echo json_encode([
    'status' => 'success',
    'message' => 'Proses pembuatan paket telah dimulai di background. Paket akan muncul di daftar beberapa saat lagi.'
]);

exit();
?>
