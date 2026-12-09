<?php

namespace App\Http\Controllers\Api;

use App\Exceptions\ApiException;
use App\Http\Controllers\Controller;
use App\Models\ClassSession;
use App\Models\Enrollment;
use App\Services\AgoraTokenService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class VideoTokenController extends Controller
{
    /**
     * Token Agora hanya untuk tutor pemilik atau siswa berstatus `confirmed`,
     * di dalam jendela [mulai - 10 menit, selesai + 15 menit].
     */
    public function store(
        Request $request,
        ClassSession $classSession,
        AgoraTokenService $agora,
    ): JsonResponse {
        $user = $request->user();

        if ($classSession->storedStatus() === 'cancelled') {
            throw new ApiException(
                'Sesi ini sudah dibatalkan.',
                'session_cancelled',
                422,
            );
        }

        $isTutor = $classSession->tutor_id === $user->id;

        if (! $isTutor) {
            $isConfirmed = $classSession->enrollments()
                ->where('student_id', $user->id)
                ->where('status', 'confirmed')
                ->exists();

            if (! $isConfirmed) {
                throw new ApiException(
                    'Kamu belum terdaftar di sesi ini.',
                    'not_enrolled',
                    403,
                );
            }
        }

        $windowStart = $classSession->start_time->copy()->subMinutes(10);
        $windowEnd = $classSession->start_time
            ->copy()
            ->addMinutes($classSession->duration_minutes + 15);

        $now = now();

        if ($now->lt($windowStart) || $now->gt($windowEnd)) {
            throw new ApiException(
                'Kelas live hanya bisa diakses mulai 10 menit sebelum jadwal '
                    .'sampai 15 menit setelah sesi berakhir.',
                'video_window_closed',
                422,
            );
        }

        $classSession->load([
            'tutor:id,name,avatar_path,updated_at',
            'enrollments' => fn ($enrollments) => $enrollments
                ->where('status', 'confirmed')
                ->with('student:id,name,avatar_path,updated_at')
                ->orderBy('id'),
        ]);

        $credentials = $agora->buildFor($classSession, $user);

        // Tandai kehadiran pertama siswa. Tutor tidak punya baris enrollment.
        if (! $isTutor) {
            $classSession->enrollments()
                ->where('student_id', $user->id)
                ->where('status', 'confirmed')
                ->whereNull('joined_at')
                ->update(['joined_at' => now()]);
        }

        return response()->json([
            'data' => [
                ...$credentials,
                'participants' => [
                    'tutor' => [
                        'id' => $classSession->tutor->id,
                        'name' => $classSession->tutor->name,
                        'avatar_url' => $classSession->tutor->avatarUrlForRequest($request),
                    ],
                    'students' => $classSession->enrollments
                        ->map(fn (Enrollment $enrollment): array => [
                            'id' => $enrollment->student->id,
                            'name' => $enrollment->student->name,
                            'avatar_url' => $enrollment->student->avatarUrlForRequest($request),
                        ])
                        ->values()
                        ->all(),
                ],
            ],
        ]);
    }
}
