<?php

namespace App\Services;

use App\Models\ClassSession;
use App\Models\Enrollment;
use App\Models\User;

class TutorStatsService
{
    /**
     * Statistik tutor yang dipakai bersama oleh `GET /me/stats` dan profil
     * publik agar angkanya selalu konsisten.
     *
     * @return array{rating_avg: float, rating_count: int, sessions_completed: int, total_students: int}
     */
    public function forTutor(User $tutor): array
    {
        $completedSessions = ClassSession::query()
            ->where('tutor_id', $tutor->id)
            ->where('status', '!=', 'cancelled')
            ->get()
            ->filter(fn (ClassSession $session) => $session->status === 'done');

        $sessionIds = $completedSessions->pluck('id');

        $totalStudents = $sessionIds->isEmpty()
            ? 0
            : (int) Enrollment::query()
                ->whereIn('class_session_id', $sessionIds)
                ->where('status', 'confirmed')
                ->distinct()
                ->count('student_id');

        return [
            'rating_avg' => (float) $tutor->rating_avg,
            'rating_count' => (int) $tutor->rating_count,
            'sessions_completed' => $completedSessions->count(),
            'total_students' => $totalStudents,
        ];
    }
}
