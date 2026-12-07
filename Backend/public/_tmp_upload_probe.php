<?php

header('Content-Type: application/json');

$dir = sys_get_temp_dir();

$result = [
    'tmp' => $dir,
    'realpath' => realpath($dir),
    'writable' => is_writable($dir),
    'upload_tmp_dir' => ini_get('upload_tmp_dir'),
    'sys_temp_env' => getenv('TEMP'),
    'files' => array_map(static function (array $file): array {
        return [
            'name' => $file['name'] ?? null,
            'error' => $file['error'] ?? null,
            'size' => $file['size'] ?? null,
            'tmp_name' => $file['tmp_name'] ?? null,
            'is_uploaded' => isset($file['tmp_name']) && is_uploaded_file($file['tmp_name']),
        ];
    }, $_FILES),
];

echo json_encode($result, JSON_PRETTY_PRINT);
