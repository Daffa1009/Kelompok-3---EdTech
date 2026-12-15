<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\SessionParticipantResource;
use App\Models\ClassSession;
use App\Models\Enrollment;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

class SessionParticipantController extends Controller
{
    public function index(Request $request, ClassSession $classSession): JsonResponse
    {
        Gate::authorize('viewParticipants', $classSession);

        $isCancelled = $classSession->storedStatus() === 'cancelled';

        $enrollments = $classSession->enrollments()
            ->with(['student:id,name,avatar_path,institution,grade_level,updated_at', 'latestTransaction'])
            ->when(
                ! $isCancelled,
                fn ($query) => $query->where(function ($inner) {
                    $inner->where('status', 'confirmed')
                        ->orWhere(function ($pending) {
                            $pending->where('status', 'pending_payment')
                                ->where('expires_at', '>', now());
                        });
                }),
            )
            ->orderBy('created_at')
            ->orderBy('id')
            ->get();

        $enrollments->each(function (Enrollment $enrollment) use ($isCancelled): void {
            $transactionStatus = $enrollment->latestTransaction?->status;

            $paid = in_array($transactionStatus, ['paid', 'refund_pending', 'refunded'], true);

            $status = match (true) {
                $enrollment->status === 'confirmed', $paid => 'confirmed',
                $isCancelled && $enrollment->joined_at !== null => 'confirmed',
                default => 'pending_payment',
            };

            $enrollment->setAttribute('participant_status', $status);
            $enrollment->setAttribute('participant_paid', $paid);
        });

        $registered = $enrollments
            ->where('participant_status', 'confirmed')
            ->count();
        $waiting = $enrollments
            ->where('participant_status', 'pending_payment')
            ->count();
        $quota = (int) $classSession->quota;

        return response()->json([
            'data' => SessionParticipantResource::collection($enrollments)->resolve($request),
            'summary' => [
                'terdaftar' => $registered,
                'menunggu_bayar' => $waiting,
                'kuota' => $quota,
                'sisa' => max(0, $quota - $registered - $waiting),
            ],
            'meta' => [
                'session_status' => $classSession->status,
            ],
        ]);
    }
}
