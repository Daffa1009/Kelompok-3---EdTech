<?php

namespace App\Http\Controllers\Api;

use App\Exceptions\ApiException;
use App\Http\Controllers\Controller;
use App\Http\Requests\StoreClassSessionRequest;
use App\Http\Requests\UpdateClassSessionRequest;
use App\Http\Resources\ClassSessionDetailResource;
use App\Http\Resources\ClassSessionResource;
use App\Models\ClassSession;
use App\Models\Transaction;
use App\Support\Subjects;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;

class ClassSessionController extends Controller
{
    public function index(Request $request): AnonymousResourceCollection
    {
        $interests = $request->user()->subjectValues('interest');

        $query = ClassSession::query()
            ->with('tutor.userSubjects')
            ->whereHas(
                'tutor',
                fn ($tutor) => $tutor->where('role', 'tutor')
                    ->where('tutor_status', 'approved'),
            )
            ->withCount([
                'enrollments as occupied_count' => fn ($enrollments) => $enrollments->active(),
            ])
            ->where('status', 'scheduled')
            ->where('start_time', '>', now());

        if ($request->filled('subject')) {
            $query->whereRaw(
                'LOWER(subject) = ?',
                [mb_strtolower((string) $request->string('subject'))],
            );
        }

        if ($request->filled('q')) {
            $search = trim((string) $request->string('q'));

            $query->where(function ($inner) use ($search) {
                $inner->where('title', 'like', "%{$search}%")
                    ->orWhere('subject', 'like', "%{$search}%");
            });
        }

        // Sesi yang mapelnya cocok dengan minat user tampil lebih dulu, lalu
        // tetap diurutkan berdasarkan waktu mulai.
        $aliases = Subjects::aliasesFor($interests);

        if ($aliases !== []) {
            $placeholders = implode(', ', array_fill(0, count($aliases), '?'));

            $query->orderByRaw(
                "CASE WHEN REPLACE(TRIM(UPPER(subject)), '.', '') IN ({$placeholders}) THEN 0 ELSE 1 END",
                $aliases,
            );
        }

        $query->orderBy('start_time')->orderBy('id');

        $sessions = $query->paginate(12)->withQueryString();

        if ($interests !== []) {
            $sessions->getCollection()->each(
                fn (ClassSession $session) => $session->setAttribute(
                    'recommended',
                    Subjects::matches($session->subject, $interests),
                ),
            );
        }

        return ClassSessionResource::collection($sessions);
    }

    public function store(StoreClassSessionRequest $request): JsonResponse
    {
        if (! $request->user()->isApprovedTutor()) {
            throw new ApiException(
                'Akun tutor belum terverifikasi. Tunggu persetujuan admin.',
                'tutor_not_verified',
                403,
            );
        }

        $session = $request->user()
            ->classSessions()
            ->create($request->validated());

        return (new ClassSessionResource($session))
            ->response()
            ->setStatusCode(201);
    }

    public function show(
        Request $request,
        ClassSession $classSession,
    ): ClassSessionDetailResource {
        $classSession->load([
            'tutor.userSubjects',
            'enrollments' => fn ($enrollments) => $enrollments
                ->where('student_id', $request->user()->id),
        ]);

        return new ClassSessionDetailResource($classSession);
    }

    public function update(
        UpdateClassSessionRequest $request,
        ClassSession $classSession,
    ): ClassSessionResource {
        Gate::authorize('update', $classSession);

        $classSession->update($request->validated());

        return new ClassSessionResource($classSession->fresh());
    }

    public function cancel(
        Request $request,
        ClassSession $classSession,
    ): ClassSessionResource {
        Gate::authorize('cancel', $classSession);

        DB::transaction(function () use ($classSession) {
            $locked = ClassSession::query()
                ->whereKey($classSession->id)
                ->lockForUpdate()
                ->firstOrFail();

            if ($locked->storedStatus() === 'cancelled') {
                return;
            }

            $locked->update(['status' => 'cancelled']);

            $enrollmentIds = $locked->enrollments()->pluck('id');

            $locked->enrollments()->update([
                'status' => 'cancelled',
                'expires_at' => null,
            ]);

            if ($enrollmentIds->isNotEmpty()) {
                Transaction::query()
                    ->whereIn('enrollment_id', $enrollmentIds)
                    ->where('status', 'paid')
                    ->update(['status' => 'refund_pending']);
            }
        });

        return new ClassSessionResource($classSession->fresh());
    }

    public function mine(Request $request): JsonResponse
    {
        abort_unless($request->user()->isTutor(), 403);

        $sessions = $request->user()
            ->classSessions()
            ->orderBy('start_time')
            ->get();

        return response()->json([
            'data' => ClassSessionResource::collection($sessions)->resolve(),
            'meta' => [
                'server_time' => now()->toIso8601String(),
            ],
        ]);
    }
}
