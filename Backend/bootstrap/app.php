<?php

use App\Exceptions\ApiException;
use App\Http\Middleware\EnsureRole;
use App\Services\RuntimeEnvironment;
use Illuminate\Auth\AuthenticationException;
use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;
use Illuminate\Http\Request;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpKernel\Exception\HttpExceptionInterface;

// Jalankan sebelum framework memuat konfigurasi, baik lewat FrankenPHP maupun
// CLI. Lihat App\Services\RuntimeEnvironment untuk detailnya.
RuntimeEnvironment::syncEnvironment();
RuntimeEnvironment::forgetStaleConfigCache(dirname(__DIR__).'/bootstrap/cache/config.php');

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        web: __DIR__.'/../routes/web.php',
        api: __DIR__.'/../routes/api.php',
        commands: __DIR__.'/../routes/console.php',
        health: '/up',
    )
    ->withMiddleware(function (Middleware $middleware): void {
        $middleware->alias([
            'role' => EnsureRole::class,
        ]);
    })
    ->withExceptions(function (Exceptions $exceptions): void {
        $exceptions->shouldRenderJsonWhen(
            fn (Request $request) => $request->is('api/*') || $request->expectsJson(),
        );

        $exceptions->render(function (ApiException $e, Request $request) {
            if (! $request->is('api/*') && ! $request->expectsJson()) {
                return null;
            }

            return response()->json([
                'message' => $e->getMessage(),
                'code' => $e->errorCode,
            ], $e->status);
        });

        $exceptions->render(function (ValidationException $e, Request $request) {
            if (! $request->is('api/*') && ! $request->expectsJson()) {
                return null;
            }

            return response()->json([
                'message' => $e->validator->errors()->first() ?: 'Data yang dikirim tidak valid.',
                'errors' => $e->errors(),
            ], $e->status);
        });

        $exceptions->render(function (AuthenticationException $e, Request $request) {
            if (! $request->is('api/*') && ! $request->expectsJson()) {
                return null;
            }

            return response()->json([
                'message' => 'Sesi berakhir. Silakan masuk kembali.',
                'code' => 'unauthenticated',
            ], 401);
        });

        $exceptions->render(function (HttpExceptionInterface $e, Request $request) {
            if (! $request->is('api/*') && ! $request->expectsJson()) {
                return null;
            }

            $status = $e->getStatusCode();

            $code = match ($status) {
                403 => 'forbidden',
                404 => 'not_found',
                405 => 'method_not_allowed',
                429 => 'too_many_requests',
                default => 'http_error',
            };

            $message = match ($status) {
                403 => 'Kamu tidak punya akses ke aksi ini.',
                404 => 'Data yang diminta tidak ditemukan.',
                405 => 'Metode permintaan tidak diizinkan.',
                429 => 'Terlalu banyak percobaan. Coba lagi beberapa saat lagi.',
                default => $e->getMessage() ?: 'Terjadi kesalahan pada server.',
            };

            return response()->json([
                'message' => $message,
                'code' => $code,
            ], $status, $e->getHeaders());
        });
    })->create();
