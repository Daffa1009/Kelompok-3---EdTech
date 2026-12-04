<?php

use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\ClassSessionController;
use App\Http\Controllers\Api\EnrollmentController;
use App\Http\Controllers\Api\PaymentController;
use App\Http\Controllers\Api\PingController;
use App\Http\Controllers\Api\ReviewController;
use App\Http\Controllers\Api\VideoTokenController;
use Illuminate\Support\Facades\Route;

Route::get('/ping', PingController::class);

Route::middleware('throttle:60,1')->group(function () {
    Route::post('/auth/register', [AuthController::class, 'register'])
        ->middleware('throttle:5,1,auth');
    Route::post('/auth/login', [AuthController::class, 'login'])
        ->middleware('throttle:5,1,auth');

    Route::post('/payments/midtrans/notification', [PaymentController::class, 'notification']);

    Route::middleware('auth:sanctum')->group(function () {
        Route::post('/auth/logout', [AuthController::class, 'logout']);
        Route::get('/me', [AuthController::class, 'me']);
        Route::patch('/me', [AuthController::class, 'updateMe']);

        Route::post('/class-sessions', [ClassSessionController::class, 'store']);
        Route::patch('/class-sessions/{classSession}', [ClassSessionController::class, 'update']);
        Route::post('/class-sessions/{classSession}/cancel', [ClassSessionController::class, 'cancel']);
        Route::post('/class-sessions/{classSession}/enroll', [EnrollmentController::class, 'store']);
        Route::post('/class-sessions/{classSession}/video-token', [VideoTokenController::class, 'store']);
        Route::post('/class-sessions/{classSession}/reviews', [ReviewController::class, 'store']);
        Route::get('/me/class-sessions', [ClassSessionController::class, 'mine']);
        Route::get('/me/enrollments', [EnrollmentController::class, 'mine']);
        Route::get('/class-sessions', [ClassSessionController::class, 'index']);
        Route::get('/class-sessions/{classSession}', [ClassSessionController::class, 'show']);

        Route::get('/enrollments/{enrollment}', [EnrollmentController::class, 'show']);
        Route::post('/enrollments/{enrollment}/sync-payment', [EnrollmentController::class, 'syncPayment']);
    });
});
