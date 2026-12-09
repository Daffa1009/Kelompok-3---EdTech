<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\ClassSession;
use App\Models\Enrollment;
use App\Models\Review;
use App\Services\TutorStatsService;
use App\Support\Subjects;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Collection;

class AccountController extends Controller
{
    private const PER_PAGE = 10;

    public function __construct(private readonly TutorStatsService $tutorStats) {}

    /**
     * Statistik akun untuk mode tutor dan siswa sekaligus.
     */
    public function stats(Request $request): JsonResponse
    {
        $user = $request->user();

        $tutorStats = $this->tutorStats->forTutor($user);

        $completedEnrollments = Enrollment::query()
            ->with('classSession')
            ->where('student_id', $user->id)
            ->where('status', 'confirmed')
            ->whereNotNull('joined_at')
            ->get()
            ->filter(
                fn (Enrollment $enrollment) => $enrollment->classSession !== null
                    && $enrollment->classSession->status === 'done',
            );

        $learningMinutes = $completedEnrollments->sum(
            fn (Enrollment $enrollment) => (int) $enrollment->classSession->duration_minutes,
        );

        return response()->json([
            'data' => [
                'tutor' => $tutorStats,
                'student' => [
                    'classes_completed' => $completedEnrollments->count(),
                    'total_learning_hours' => round($learningMinutes / 60, 1),
                    'top_subject' => $this->topSubject($completedEnrollments),
                ],
            ],
        ]);
    }

    /**
     * Aktivitas terbaru sesuai mode yang dipilih.
     */
    public function activity(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'mode' => ['sometimes', 'string', 'in:tutor,student'],
            'page' => ['sometimes', 'integer', 'min:1'],
        ], [
            'mode.in' => 'Mode aktivitas harus tutor atau student.',
            'page.integer' => 'Halaman aktivitas harus berupa angka.',
            'page.min' => 'Halaman aktivitas minimal 1.',
        ]);

        $user = $request->user();
        $mode = $validated['mode']
            ?? ((bool) $user->is_tutor ? 'tutor' : 'student');
        $page = (int) ($validated['page'] ?? $request->query('page', 1));

        if ($mode === 'tutor') {
            return $this->tutorActivity($user->id, $page);
        }

        return $this->studentActivity($user->id, $page);
    }

    private function tutorActivity(int $tutorId, int $page): JsonResponse
    {
        $sessionsQuery = ClassSession::query()
            ->where('tutor_id', $tutorId)
            ->withCount([
                'enrollments as participants_count' => fn ($query) => $query
                    ->where('status', 'confirmed'),
            ])
            ->orderByDesc('start_time')
            ->orderByDesc('id');

        $sessionsTotal = (clone $sessionsQuery)->count();

        $sessions = $sessionsQuery
            ->forPage($page, self::PER_PAGE)
            ->get()
            ->map(fn (ClassSession $session): array => [
                'id' => $session->id,
                'title' => $session->title,
                'subject' => $session->subject,
                'start_time' => $session->start_time?->toIso8601String(),
                'status' => $session->status,
                'participants_count' => (int) $session->participants_count,
            ])
            ->values()
            ->all();

        $reviewsQuery = Review::query()
            ->whereHas(
                'classSession',
                fn ($query) => $query->where('tutor_id', $tutorId),
            )
            ->with(['student:id,name', 'classSession:id,title'])
            ->orderByDesc('created_at')
            ->orderByDesc('id');

        $reviewsTotal = (clone $reviewsQuery)->count();

        $reviews = $reviewsQuery
            ->forPage($page, self::PER_PAGE)
            ->get()
            ->map(fn (Review $review): array => [
                'id' => $review->id,
                'class_session_id' => $review->class_session_id,
                'class_session_title' => $review->classSession?->title,
                'student_first_name' => $review->student?->firstName(),
                'rating' => (int) $review->rating,
                'comment' => $review->comment,
                'created_at' => $review->created_at?->toIso8601String(),
            ])
            ->values()
            ->all();

        return response()->json([
            'data' => [
                'sessions' => $sessions,
                'reviews' => $reviews,
            ],
            'meta' => [
                'mode' => 'tutor',
                'page' => $page,
                'per_page' => self::PER_PAGE,
                'sessions_total' => $sessionsTotal,
                'reviews_total' => $reviewsTotal,
                'sessions_last_page' => $this->lastPage($sessionsTotal),
                'reviews_last_page' => $this->lastPage($reviewsTotal),
            ],
        ]);
    }

    private function studentActivity(int $studentId, int $page): JsonResponse
    {
        $completed = Enrollment::query()
            ->with('classSession.tutor')
            ->where('student_id', $studentId)
            ->where('status', 'confirmed')
            ->get()
            ->filter(
                fn (Enrollment $enrollment) => $enrollment->classSession !== null
                    && $enrollment->classSession->status === 'done',
            )
            ->sortByDesc(
                fn (Enrollment $enrollment) => $enrollment->classSession->start_time?->timestamp ?? 0,
            )
            ->values();

        $total = $completed->count();
        $pageItems = $completed->forPage($page, self::PER_PAGE)->values();

        $reviews = Review::query()
            ->where('student_id', $studentId)
            ->whereIn('class_session_id', $pageItems->pluck('class_session_id'))
            ->get()
            ->keyBy('class_session_id');

        $data = $pageItems
            ->map(function (Enrollment $enrollment) use ($reviews): array {
                $session = $enrollment->classSession;
                $review = $reviews->get($session->id);

                return [
                    'class_session_id' => $session->id,
                    'title' => $session->title,
                    'subject' => $session->subject,
                    'tutor_name' => $session->tutor?->name,
                    'start_time' => $session->start_time?->toIso8601String(),
                    'my_review' => $review === null
                        ? null
                        : [
                            'id' => $review->id,
                            'rating' => (int) $review->rating,
                            'comment' => $review->comment,
                            'created_at' => $review->created_at?->toIso8601String(),
                        ],
                ];
            })
            ->values()
            ->all();

        return response()->json([
            'data' => $data,
            'meta' => [
                'mode' => 'student',
                'page' => $page,
                'per_page' => self::PER_PAGE,
                'total' => $total,
                'last_page' => $this->lastPage($total),
            ],
        ]);
    }

    /**
     * Mapel terbanyak dari kelas yang sudah selesai. Null jika belum ada.
     *
     * @param  Collection<int, Enrollment>  $enrollments
     */
    private function topSubject(Collection $enrollments): ?string
    {
        $counts = [];

        foreach ($enrollments as $enrollment) {
            $subject = trim((string) $enrollment->classSession->subject);

            if ($subject === '') {
                continue;
            }

            $label = Subjects::canonical($subject) ?? $subject;
            $counts[$label] = ($counts[$label] ?? 0) + 1;
        }

        if ($counts === []) {
            return null;
        }

        $max = max($counts);
        $labels = array_keys(array_filter(
            $counts,
            fn (int $count) => $count === $max,
        ));

        sort($labels);

        return $labels[0];
    }

    private function lastPage(int $total): int
    {
        return max(1, (int) ceil($total / self::PER_PAGE));
    }
}
