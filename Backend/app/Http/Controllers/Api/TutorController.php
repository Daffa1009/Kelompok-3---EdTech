<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\ClassSessionResource;
use App\Models\ClassSession;
use App\Models\User;
use App\Services\TutorStatsService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class TutorController extends Controller
{
    public function __construct(private readonly TutorStatsService $stats) {}

    /**
     * Profil publik tutor. Hanya untuk user yang berstatus tutor atau pernah
     * memiliki sesi; selain itu dianggap tidak ada (404).
     */
    public function show(Request $request, User $user): JsonResponse
    {
        abort_unless(
            $user->is_tutor || $user->classSessions()->exists(),
            404,
        );

        $stats = $this->stats->forTutor($user);

        $upcomingSessions = ClassSession::query()
            ->where('tutor_id', $user->id)
            ->where('status', '!=', 'cancelled')
            ->where('start_time', '>', now())
            ->withCount([
                'enrollments as occupied_count' => fn ($query) => $query->active(),
            ])
            ->orderBy('start_time')
            ->orderBy('id')
            ->limit(10)
            ->get();

        $user->load('userSubjects');

        return response()->json([
            'data' => [
                'id' => (int) $user->id,
                'name' => $user->name,
                'avatar_url' => $user->avatarUrlForRequest($request),
                'institution' => $user->institution,
                'education' => $user->education,
                'bio' => $user->bio,
                'expertise_subjects' => $user->subjectValues('expertise'),
                'rating_avg' => $stats['rating_avg'],
                'rating_count' => $stats['rating_count'],
                'sessions_completed' => $stats['sessions_completed'],
                'total_students' => $stats['total_students'],
                'member_since' => $user->created_at?->year,
                'upcoming_sessions' => ClassSessionResource::collection($upcomingSessions)
                    ->resolve($request),
            ],
        ]);
    }
}
