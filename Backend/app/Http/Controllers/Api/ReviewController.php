<?php

namespace App\Http\Controllers\Api;

use App\Exceptions\ApiException;
use App\Http\Controllers\Controller;
use App\Http\Requests\StoreReviewRequest;
use App\Http\Resources\ReviewResource;
use App\Models\ClassSession;
use App\Models\Review;
use App\Models\User;
use Illuminate\Database\QueryException;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\DB;

class ReviewController extends Controller
{
    /**
     * Ulasan publik milik seorang tutor. Dipakai halaman profil tutor.
     */
    public function indexForTutor(User $user): JsonResponse
    {
        abort_unless($user->isApprovedTutor(), 404);

        $reviews = Review::query()
            ->whereHas(
                'classSession',
                fn ($query) => $query->where('tutor_id', $user->id),
            )
            ->with(['student:id,name', 'classSession:id,title'])
            ->orderByDesc('created_at')
            ->orderByDesc('id')
            ->paginate(10)
            ->withQueryString();

        $data = $reviews->getCollection()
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
            'data' => $data,
            'meta' => [
                'current_page' => $reviews->currentPage(),
                'per_page' => $reviews->perPage(),
                'total' => $reviews->total(),
                'last_page' => $reviews->lastPage(),
            ],
        ]);
    }

    /**
     * Hanya siswa dengan enrollment `confirmed`, sesi sudah `done`, dan satu
     * review per sesi. Setelah tersimpan, rating tutor dihitung ulang.
     */
    public function store(
        StoreReviewRequest $request,
        ClassSession $classSession,
    ): JsonResponse {
        $user = $request->user();

        if (! $user->isStudent()) {
            throw new ApiException(
                'Hanya siswa yang bisa memberi rating.',
                'students_only',
                403,
            );
        }

        $isConfirmed = $classSession->enrollments()
            ->where('student_id', $user->id)
            ->where('status', 'confirmed')
            ->exists();

        if (! $isConfirmed) {
            throw new ApiException(
                'Hanya peserta terdaftar yang bisa memberi rating.',
                'not_enrolled',
                403,
            );
        }

        if ($classSession->status !== 'done') {
            throw new ApiException(
                'Rating hanya bisa diberikan setelah sesi selesai.',
                'session_not_done',
                422,
            );
        }

        $alreadyReviewed = Review::query()
            ->where('class_session_id', $classSession->id)
            ->where('student_id', $user->id)
            ->exists();

        if ($alreadyReviewed) {
            throw new ApiException(
                'Kamu sudah memberi rating untuk sesi ini.',
                'already_reviewed',
                422,
            );
        }

        try {
            $review = DB::transaction(function () use ($request, $classSession, $user) {
                $review = Review::create([
                    'class_session_id' => $classSession->id,
                    'student_id' => $user->id,
                    'rating' => (int) $request->validated('rating'),
                    'comment' => $request->validated('comment'),
                ]);

                $stats = Review::query()
                    ->join('class_sessions', 'class_sessions.id', '=', 'reviews.class_session_id')
                    ->where('class_sessions.tutor_id', $classSession->tutor_id)
                    ->selectRaw('COUNT(*) as total, AVG(rating) as average')
                    ->first();

                User::query()
                    ->whereKey($classSession->tutor_id)
                    ->update([
                        'rating_avg' => round((float) ($stats->average ?? 0), 2),
                        'rating_count' => (int) ($stats->total ?? 0),
                    ]);

                return $review;
            });
        } catch (QueryException) {
            // Jaga-jaga bila dua request masuk bersamaan (unique constraint).
            throw new ApiException(
                'Kamu sudah memberi rating untuk sesi ini.',
                'already_reviewed',
                422,
            );
        }

        return response()->json([
            'data' => (new ReviewResource($review))->resolve(),
        ], 201);
    }
}
