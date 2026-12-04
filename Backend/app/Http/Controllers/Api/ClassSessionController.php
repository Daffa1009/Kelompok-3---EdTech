<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\StoreClassSessionRequest;
use App\Http\Requests\UpdateClassSessionRequest;
use App\Http\Resources\ClassSessionDetailResource;
use App\Http\Resources\ClassSessionResource;
use App\Models\ClassSession;
use App\Models\Transaction;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;

class ClassSessionController extends Controller
{
    public function index(Request $request): AnonymousResourceCollection
    {
        $query = ClassSession::query()
            ->with('tutor')
            ->withCount([
                'enrollments as occupied_count' => fn ($enrollments) => $enrollments->active(),
            ])
            ->where('status', 'scheduled')
            ->where('start_time', '>', now())
            ->orderBy('start_time');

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

        return ClassSessionResource::collection(
            $query->paginate(12)->withQueryString(),
        );
    }

    public function store(StoreClassSessionRequest $request): JsonResponse
    {
        Gate::authorize('create', ClassSession::class);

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
            'tutor',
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
        abort_unless($request->user()->is_tutor, 403);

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
