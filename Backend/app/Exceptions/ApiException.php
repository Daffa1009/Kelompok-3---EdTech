<?php

namespace App\Exceptions;

use Exception;

/**
 * Error bisnis dengan kode stabil yang dipetakan Flutter ke pesan UI.
 * Lihat architecture.md §5.
 */
class ApiException extends Exception
{
    public function __construct(
        string $message,
        public readonly string $errorCode,
        public readonly int $status = 400,
    ) {
        parent::__construct($message);
    }
}
