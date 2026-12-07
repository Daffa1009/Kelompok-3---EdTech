<?php

namespace App\Providers;

use App\Services\RuntimeEnvironment;
use Illuminate\Cache\RateLimiting\Limit;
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
