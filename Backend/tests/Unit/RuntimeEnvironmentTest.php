<?php

namespace Tests\Unit;

use App\Services\RuntimeEnvironment;
use Illuminate\Support\Env;
use Tests\TestCase;

class RuntimeEnvironmentTest extends TestCase
{
    /**
     * Environment variable yang dipakai sebagai sampel uji.
     *
     * @var list<string>
     */
    private const SERVICE_KEYS = [
        'MIDTRANS_SERVER_KEY',
        'MIDTRANS_CLIENT_KEY',
        'MIDTRANS_IS_PRODUCTION',
        'MIDTRANS_FINISH_REDIRECT_URL',
        'AGORA_APP_ID',
        'AGORA_APP_CERTIFICATE',
    ];

    public function test_sync_menyalin_environment_proses_ke_env_yang_kosong(): void
    {
        $originalEnv = $_ENV;
        $originalValue = getenv('AJARIN_ENV_SYNC_TEST');

        try {
            $_ENV = [];
            putenv('AJARIN_ENV_SYNC_TEST=nilai-uji');

            RuntimeEnvironment::syncEnvironment();

            $this->assertSame('nilai-uji', $_ENV['AJARIN_ENV_SYNC_TEST'] ?? null);
            $this->assertSame('nilai-uji', Env::get('AJARIN_ENV_SYNC_TEST'));
        } finally {
            $_ENV = $originalEnv;
            $this->restoreProcessVariable('AJARIN_ENV_SYNC_TEST', $originalValue);
        }
    }

    public function test_sync_tidak_menimpa_env_yang_sudah_ada(): void
    {
        $originalEnv = $_ENV;
        $originalValue = getenv('AJARIN_ENV_SYNC_TEST');

        try {
            putenv('AJARIN_ENV_SYNC_TEST=nilai-proses');
            $_ENV['AJARIN_ENV_SYNC_TEST'] = 'nilai-lokal';

            RuntimeEnvironment::syncEnvironment();

            $this->assertSame('nilai-lokal', $_ENV['AJARIN_ENV_SYNC_TEST']);
        } finally {
            $_ENV = $originalEnv;
            $this->restoreProcessVariable('AJARIN_ENV_SYNC_TEST', $originalValue);
        }
    }

    public function test_config_cache_basi_dihapus_saat_environment_tersedia(): void
    {
        $path = tempnam(sys_get_temp_dir(), 'ajarin-config-');

        $this->assertIsString($path);

        $cached = [
            'services' => [
                'midtrans' => [
                    'server_key' => '',
                    'client_key' => '',
                    'is_production' => false,
                    'finish_redirect_url' => '',
                ],
                'agora' => [
                    'app_id' => '',
                    'app_certificate' => '',
                ],
            ],
        ];

        file_put_contents($path, '<?php return '.var_export($cached, true).';');

        $originalEnv = $_ENV;

        try {
            foreach (self::SERVICE_KEYS as $key) {
                $_ENV[$key] = $key === 'MIDTRANS_IS_PRODUCTION' ? 'true' : 'nilai-'.$key;
            }

            $this->assertTrue(RuntimeEnvironment::forgetStaleConfigCache($path));
            $this->assertFileDoesNotExist($path);
        } finally {
            $_ENV = $originalEnv;
            @unlink($path);
        }
    }

    public function test_config_cache_tidak_dihapus_saat_file_tidak_ada(): void
    {
        $this->assertFalse(
            RuntimeEnvironment::forgetStaleConfigCache(sys_get_temp_dir().'/ajarin-config-tidak-ada.php'),
        );
    }

    public function test_config_layanan_kosong_diisi_dari_environment(): void
    {
        $originalEnv = $_ENV;
        $originalAppId = config('services.agora.app_id');

        try {
            $_ENV['AGORA_APP_ID'] = 'app-id-runtime';
            config(['services.agora.app_id' => '']);

            RuntimeEnvironment::applyConfigFallbacks();

            $this->assertSame('app-id-runtime', config('services.agora.app_id'));
        } finally {
            $_ENV = $originalEnv;
            config(['services.agora.app_id' => $originalAppId]);
        }
    }

    private function restoreProcessVariable(string $name, string|false $value): void
    {
        if ($value === false) {
            putenv($name);

            return;
        }

        putenv($name.'='.$value);
    }
}
