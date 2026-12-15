<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Http\Requests\Admin\RejectTutorRequest;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class TutorVerificationController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'status' => ['sometimes', 'string', 'in:pending,approved,rejected'],
        ]);

        $status = $validated['status'] ?? User::TUTOR_PENDING;

        $tutors = User::query()
            ->where('role', User::ROLE_TUTOR)
            ->where('tutor_status', $status)
            ->with('userSubjects')
            ->orderBy('created_at')
            ->paginate(20)
            ->withQueryString();

        return response()->json([
            'data' => $tutors->getCollection()
                ->map(fn (User $tutor): array => $this->tutorPayload($request, $tutor))
                ->values()
                ->all(),
            'meta' => [
                'status' => $status,
                'current_page' => $tutors->currentPage(),
                'per_page' => $tutors->perPage(),
                'total' => $tutors->total(),
                'last_page' => $tutors->lastPage(),
            ],
        ]);
    }

    public function approve(Request $request, User $tutor): JsonResponse
    {
        abort_unless($tutor->isTutor(), 404);

        $tutor->update([
            'tutor_status' => User::TUTOR_APPROVED,
            'rejection_reason' => null,
            'verified_at' => now(),
            'verified_by' => $request->user()->id,
        ]);

        return response()->json([
            'data' => $this->tutorPayload($request, $tutor->fresh()->load('userSubjects')),
        ]);
    }

    public function reject(
        RejectTutorRequest $request,
        User $tutor,
    ): JsonResponse {
        abort_unless($tutor->isTutor(), 404);

        $tutor->update([
            'tutor_status' => User::TUTOR_REJECTED,
            'rejection_reason' => $request->validated('reason'),
            'verified_at' => now(),
            'verified_by' => $request->user()->id,
        ]);

        return response()->json([
            'data' => $this->tutorPayload($request, $tutor->fresh()->load('userSubjects')),
        ]);
    }

    /**
     * @return array<string, mixed>
     */
    private function tutorPayload(Request $request, User $tutor): array
    {
        return [
            'id' => $tutor->id,
            'name' => $tutor->name,
            'email' => $tutor->email,
            'avatar_url' => $tutor->avatarUrlForRequest($request),
            'institution' => $tutor->institution,
            'education' => $tutor->education,
            'bio' => $tutor->bio,
            'expertise_subjects' => $tutor->subjectValues('expertise'),
            'tutor_status' => $tutor->tutor_status,
            'rejection_reason' => $tutor->rejection_reason,
            'verified_at' => $tutor->verified_at?->toIso8601String(),
            'registered_at' => $tutor->created_at?->toIso8601String(),
        ];
    }
}
