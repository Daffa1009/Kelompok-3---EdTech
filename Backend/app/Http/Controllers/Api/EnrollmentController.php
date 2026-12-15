<?php

namespace App\Http\Controllers\Api;

use App\Exceptions\ApiException;
use App\Http\Controllers\Controller;
use App\Http\Resources\EnrollmentResource;
use App\Http\Resources\PaymentInfoResource;
use App\Models\ClassSession;
use App\Models\Enrollment;
use App\Models\Review;
use App\Services\EnrollmentService;
use App\Services\MidtransService;
use App\Services\PaymentService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

class EnrollmentController extends Controller
{
    public function store(
        Request $request,
        ClassSession $classSession,
        EnrollmentService $enrollments,
    ): JsonResponse {
        if (! $request->user()->isStudent()) {
            throw new ApiException(
                'Hanya siswa yang bisa mendaftar sesi.',
                'students_only',
                403,
            );
        }

        $validated = $request->validate([
            'payment_channel' => ['sometimes', 'string', 'in:web,mobile'],
        ]);

        $result = $enrollments->enroll(
            $request->user(),
            $classSession,
            $validated['payment_channel'] ?? 'web',
        );

        return response()->json([
            'data' => [
                'enrollment' => (new EnrollmentResource($result['enrollment']))->resolve(),
                'redirect_url' => $result['redirect_url'],
                'snap_token' => $result['snap_token'],
                'payment' => $result['transaction']
                    ? (new PaymentInfoResource($result['transaction']))->resolve()
                    : null,
                'reused' => $result['reused'],
            ],
        ], 201);
    }

    public function mine(Request $request): JsonResponse
    {
        $tab = (string) $request->string('tab');

        if (! in_array($tab, ['upcoming', 'done'], true)) {
            $tab = 'upcoming';
        }

        $now = now();

        $enrollments = Enrollment::query()
            ->with(['classSession.tutor.userSubjects', 'latestTransaction'])
            ->where('student_id', $request->user()->id)
            ->get()
            ->filter(fn (Enrollment $enrollment) => $enrollment->classSession !== null);

        $reviews = Review::query()
            ->where('student_id', $request->user()->id)
            ->whereIn('class_session_id', $enrollments->pluck('class_session_id'))
            ->pluck('rating', 'class_session_id');

        $enrollments->each(function (Enrollment $enrollment) use ($reviews) {
            $rating = $reviews->get($enrollment->class_session_id);
            $enrollment->setAttribute('reviewed', $rating !== null);
            $enrollment->setAttribute('review_rating', $rating);
        });

        [$upcoming, $done] = $enrollments->partition(
            fn (Enrollment $enrollment) => $this->isUpcoming($enrollment, $now),
        );

        $items = $tab === 'upcoming'
            ? $upcoming->sortBy(fn (Enrollment $e) => $e->classSession->start_time)->values()
            : $done->sortByDesc(fn (Enrollment $e) => $e->classSession->start_time)->values();

        return response()->json([
            'data' => EnrollmentResource::collection($items)->resolve(),
            'meta' => [
                'tab' => $tab,
                'server_time' => $now->toIso8601String(),
            ],
        ]);
    }

    public function show(Request $request, Enrollment $enrollment): EnrollmentResource
    {
        Gate::authorize('view', $enrollment);

        $enrollment->load(['classSession.tutor.userSubjects', 'latestTransaction']);

        return new EnrollmentResource($enrollment);
    }

    public function syncPayment(
        Request $request,
        Enrollment $enrollment,
        MidtransService $midtrans,
        PaymentService $payments,
    ): EnrollmentResource {
        Gate::authorize('view', $enrollment);

        $transaction = $enrollment->latestTransaction;

        if ($transaction === null) {
            throw new ApiException(
                'Transaksi pembayaran belum dibuat.',
                'not_found',
                404,
            );
        }

        if ($transaction->status !== 'paid') {
            $status = $midtrans->status($transaction->order_id);
            $payments->apply($transaction, $status);
        }

        $enrollment->refresh()->load(['classSession.tutor.userSubjects', 'latestTransaction']);

        return new EnrollmentResource($enrollment);
    }

    private function isUpcoming(Enrollment $enrollment, \DateTimeInterface $now): bool
    {
        $session = $enrollment->classSession;

        if ($enrollment->status === 'cancelled' || $session->status === 'cancelled') {
            return false;
        }

        $end = $session->start_time->copy()->addMinutes($session->duration_minutes);

        return $end->greaterThan($now);
    }
}
