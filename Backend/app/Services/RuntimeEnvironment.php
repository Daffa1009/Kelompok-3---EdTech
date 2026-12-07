<?php

namespace App\Services;

use Throwable;

/**
 * Menjaga environment variable tetap terbaca di runtime.
 *
 * Container PHP dapat berjalan dengan `variables_order` tanpa `E` (mis.
 * `GPCS`). Dalam kondisi itu `$_ENV` kosong sehingga adapter Dotenv milik
 * Laravel tidak menemukan nilai dari proses. Kelas ini menyalin nilai dari
 * `getenv()` dan `$_SERVER` ke `$_ENV`, lalu membuang config cache yang sudah
 * basi agar `env()` dan `config()` kembali memakai nilai runtime.
 */
final class RuntimeEnvironment
{
    /**
     * Pemetaan config layanan ke environment variable-nya.
     *
     * @var array<string, array{env: string, type: 'string'|'bool'}>
     */
    private const SERVICE_CONFIG = [
        'services.midtrans.server_key' => ['env' => 'MIDTRANS_SERVER_KEY', 'type' => 'string'],
        'services.midtrans.client_key' => ['env' => 'MIDTRANS_CLIENT_KEY', 'type' => 'string'],
        'services.midtrans.is_production' => ['env' => 'MIDTRANS_IS_PRODUCTION', 'type' => 'bool'],
        'services.midtrans.finish_redirect_url' => ['env' => 'MIDTRANS_FINISH_REDIRECT_URL', 'type' => 'string'],
        'services.agora.app_id' => ['env' => 'AGORA_APP_ID', 'type' => 'string'],
        'services.agora.app_certificate' => ['env' => 'AGORA_APP_CERTIFICATE', 'type' => 'string'],
    ];

    /**
     * Salin environment proses ke `$_ENV` tanpa menimpa nilai yang sudah ada.
     */
    public static function syncEnvironment(): void
    {
        $variables = getenv();

        if (! is_array($variables)) {
            $variables = [];
        }

        foreach ($_SERVER as $name => $value) {
            if (is_string($name) && ! array_key_exists($name, $variables)) {
                $variables[$name] = $value;
            }
        }

        foreach ($variables as $name => $value) {
            if (
                ! is_string($name)
                || preg_match('/^[A-Z][A-Z0-9_]*$/', $name) !== 1
                || array_key_exists($name, $_ENV)
                || ! is_scalar($value)
            ) {
                continue;
            }

            $_ENV[$name] = self::stringify($value);
        }
    }

    /**
     * Hapus `bootstrap/cache/config.php` bila isinya tidak cocok dengan
     * environment variable yang sedang tersedia.
     */
    public static function forgetStaleConfigCache(string $path): bool
    {
        if (! is_file($path)) {
            return false;
        }

        try {
            $cached = @include $path;
        } catch (Throwable) {
            $cached = null;
        }

        if (is_array($cached) && ! self::cachedConfigIsStale($cached)) {
            return false;
        }

        if (! @unlink($path)) {
            return false;
        }

        if (function_exists('opcache_invalidate')) {
            @opcache_invalidate($path, true);
        }

        return true;
    }

    /**
     * Isi config layanan yang kosong/basi dari environment variable.
     */
    public static function applyConfigFallbacks(): void
    {
        foreach (self::SERVICE_CONFIG as $configKey => $definition) {
            $environmentValue = self::environmentValue($definition['env']);

            if ($environmentValue === null || $environmentValue === '') {
                continue;
            }

            $expected = self::cast($environmentValue, $definition['type']);

            if (self::configValue($configKey) === $expected) {
                continue;
            }

            config([$configKey => $expected]);
        }
    }

    /**
     * @param  array<string, mixed>  $cached
     */
    private static function cachedConfigIsStale(array $cached): bool
    {
        foreach (self::SERVICE_CONFIG as $configKey => $definition) {
            $environmentValue = self::environmentValue($definition['env']);

            if ($environmentValue === null || $environmentValue === '') {
                continue;
            }

            if (self::configValue($configKey, $cached) !== self::cast($environmentValue, $definition['type'])) {
                return true;
            }
        }

        return false;
    }

    /**
     * @param  array<string, mixed>|null  $config
     */
    private static function configValue(string $key, ?array $config = null): mixed
    {
        if ($config === null) {
            return config($key);
        }

        $value = $config;

        foreach (explode('.', $key) as $segment) {
            if (! is_array($value) || ! array_key_exists($segment, $value)) {
                return null;
            }

            $value = $value[$segment];
        }

        return $value;
    }

    private static function environmentValue(string $name): ?string
    {
        foreach ([$_ENV, $_SERVER] as $source) {
            if (array_key_exists($name, $source) && is_scalar($source[$name])) {
                return self::stringify($source[$name]);
            }
        }

        $value = getenv($name);

        return is_string($value) ? $value : null;
    }

    private static function cast(string $value, string $type): string|bool
    {
        if ($type === 'bool') {
            return match (strtolower($value)) {
                'true', '(true)', '1', 'yes', 'on' => true,
                'false', '(false)', '0', 'no', 'off', '' => false,
                default => (bool) $value,
            };
        }

        return $value;
    }

    private static function stringify(mixed $value): string
    {
        if (is_bool($value)) {
            return $value ? 'true' : 'false';
        }

        return (string) $value;
    }
}
