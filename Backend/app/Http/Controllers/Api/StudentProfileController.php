<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\ClassSession;
use App\Models\Enrollment;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class StudentProfileController extends Controller
{
    /**
     * Profil siswa untuk tutor yang memiliki minimal satu sesi dengan siswa
     * tersebut. Tidak pernah menyertakan email atau data kontak.
     */
    public function show(Request $request, User $student): JsonResponse
    {
        $viewer = $request->user();

        abort_unless($student->isStudent(), 404);

        $allowed = $viewer->isAdmin()
            || ClassSession::query()
                ->where('tutor_id', $viewer->id)
                ->whereHas(
                    'enrollments',
                    fn ($query) => $query->where('student_id', $student->id),
                )
                ->exists();

        abort_unless($allowed, 403);

        $student->load('userSubjects');

        $classesCompleted = Enrollment::query()
            ->with('classSession')
            ->where('student_id', $student->id)
            ->where('status', 'confirmed')
            ->get()
            ->filter(
                fn (Enrollment $enrollment) => $enrollment->classSession !== null
                    && $enrollment->classSession->status === 'done',
            )
            ->count();

        return response()->json([
            'data' => [
                'id' => $student->id,
                'name' => $student->name,
                'avatar_url' => $student->avatarUrlForRequest($request),
                'institution' => $student->institution,
                'grade_level' => $student->grade_level,
                'bio' => $student->bio,
                'interest_subjects' => $student->subjectValues('interest'),
                'member_since' => $student->created_at?->year,
                'classes_completed' => $classesCompleted,
            ],
        ]);
    }
}
