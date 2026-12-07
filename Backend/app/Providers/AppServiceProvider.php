<?php

namespace App\Providers;

use App\Services\RuntimeEnvironment;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Foundation\Console\ServeCommand;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    /**
     * Register any application services.
     */
    public function register(): void
    {
        // Jaring pengaman terakhir bila config cache basi tidak bisa dihapus
        // (mis. filesystem read-only): isi kembali config layanan dari env.
        RuntimeEnvironment::applyConfigFallbacks();
    }

    /**
     * Bootstrap any application services.
     */
    public function boot(): void
    {
        /*
         * Laravel 13 hanya meneruskan variabel environment tertentu ke proses
         * `php artisan serve`. Di Windows, TEMP/TMP ikut terhapus sehingga
         * PHP memakai C:\WINDOWS sebagai folder sementara dan upload file
         * gagal dengan UPLOAD_ERR_NO_TMP_DIR. Teruskan keduanya agar unggah
         * foto profil (dan file lain) tetap bekerja di server pengembangan.
         */
        if (PHP_OS_FAMILY === 'Windows') {
            ServeCommand::$passthroughVariables = array_values(array_unique([
                ...ServeCommand::$passthroughVariables,
                'TEMP',
                'TMP',
            ]));
        }

        RateLimiter::for('live-chat', function (Request $request): Limit {
            return Limit::perMinute(30)
                ->by($request->user()?->getAuthIdentifier() ?? $request->ip());
        });

        RateLimiter::for('live-hand', function (Request $request): Limit {
            return Limit::perMinute(20)
                ->by($request->user()?->getAuthIdentifier() ?? $request->ip());
        });

        RateLimiter::for('avatar-upload', function (Request $request): Limit {
            return Limit::perMinute(10)
                ->by($request->user()?->getAuthIdentifier() ?? $request->ip());
        });
    }
}
