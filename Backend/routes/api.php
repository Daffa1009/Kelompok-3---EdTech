<?php

use App\Http\Controllers\Api\AccountController;
use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\AvatarController;
use App\Http\Controllers\Api\ClassMessageController;
use App\Http\Controllers\Api\ClassSessionController;
use App\Http\Controllers\Api\EnrollmentController;
use App\Http\Controllers\Api\PaymentController;
use App\Http\Controllers\Api\PingController;
use App\Http\Controllers\Api\ReviewController;
use App\Http\Controllers\Api\SubjectController;
use App\Http\Controllers\Api\TutorController;
use App\Http\Controllers\Api\VideoTokenController;
use Illuminate\Support\Facades\Route;

Route::get('/ping', PingController::class);
Route::get('/avatars/{user}', [AvatarController::class, 'show'])->name('avatars.show');

Route::middleware('throttle:60,1')->group(function () {
    Route::post('/auth/register', [AuthController::class, 'register'])
        ->middleware('throttle:5,1,auth');
    Route::post('/auth/login', [AuthController::class, 'login'])
        ->middleware('throttle:5,1,auth');

    Route::get('/subjects', SubjectController::class);
    Route::get('/tutors/{user}/reviews', [ReviewController::class, 'indexForTutor']);

    Route::post('/payments/midtrans/notification', [PaymentController::class, 'notification']);

    Route::middleware('auth:sanctum')->group(function () {
        Route::post('/auth/logout', [AuthController::class, 'logout']);
        Route::get('/me', [AuthController::class, 'me']);
        Route::patch('/me', [AuthController::class, 'updateMe']);
        Route::get('/tutors/{user}', [TutorController::class, 'show']);
        Route::get('/me/stats', [AccountController::class, 'stats']);
        Route::get('/me/activity', [AccountController::class, 'activity']);
        Route::post('/me/avatar', [AvatarController::class, 'store'])
            ->middleware('throttle:avatar-upload');
        Route::delete('/me/avatar', [AvatarController::class, 'destroy']);

        Route::post('/class-sessions', [ClassSessionController::class, 'store']);
        Route::patch('/class-sessions/{classSession}', [ClassSessionController::class, 'update']);
        Route::post('/class-sessions/{classSession}/cancel', [ClassSessionController::class, 'cancel']);
        Route::post('/class-sessions/{classSession}/enroll', [EnrollmentController::class, 'store']);
        Route::post('/class-sessions/{classSession}/video-token', [VideoTokenController::class, 'store']);
        Route::get('/class-sessions/{classSession}/messages', [ClassMessageController::class, 'index']);
        Route::post('/class-sessions/{classSession}/messages', [ClassMessageController::class, 'store'])
            ->middleware('throttle:live-chat');
        Route::post('/class-sessions/{classSession}/hand', [ClassMessageController::class, 'hand'])
            ->middleware('throttle:live-hand');
        Route::post('/class-sessions/{classSession}/reviews', [ReviewController::class, 'store']);
        Route::get('/me/class-sessions', [ClassSessionController::class, 'mine']);
        Route::get('/me/enrollments', [EnrollmentController::class, 'mine']);
        Route::get('/class-sessions', [ClassSessionController::class, 'index']);
        Route::get('/class-sessions/{classSession}', [ClassSessionController::class, 'show']);

        Route::get('/enrollments/{enrollment}', [EnrollmentController::class, 'show']);
        Route::post('/enrollments/{enrollment}/sync-payment', [EnrollmentController::class, 'syncPayment']);
    });
});
