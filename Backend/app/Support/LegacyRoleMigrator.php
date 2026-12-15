<?php

namespace App\Support;

use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;

/**
 * Backfill peran dari data lama: user yang pernah membuat sesi menjadi tutor
 * approved, sisanya student. User dengan sesi DAN enrollment dilaporkan tetapi
 * seluruh datanya dipertahankan.
 */
class LegacyRoleMigrator
{
    /**
     * @return list<int> ID user yang memiliki sesi sekaligus enrollment
     */
    public function run(): array
    {
        $tutorIds = DB::table('class_sessions')
            ->select('tutor_id')
            ->distinct()
            ->pluck('tutor_id');

        if ($tutorIds->isNotEmpty()) {
            DB::table('users')
                ->whereIn('id', $tutorIds)
                ->update([
                    'role' => 'tutor',
                    'tutor_status' => 'approved',
                    'rejection_reason' => null,
                    'verified_at' => now(),
                ]);
        }

        DB::table('users')
            ->whereNotIn('id', $tutorIds)
            ->update([
                'role' => 'student',
                'tutor_status' => null,
                'rejection_reason' => null,
                'verified_at' => null,
            ]);

        $conflicts = DB::table('users')
            ->whereIn('id', $tutorIds)
            ->whereIn('id', DB::table('enrollments')->select('student_id')->distinct())
            ->pluck('id')
            ->map(fn ($id) => (int) $id)
            ->all();

        if ($conflicts !== []) {
            Log::warning('User memiliki sesi dan enrollment; data dipertahankan.', [
                'user_ids' => $conflicts,
            ]);
        }

        return $conflicts;
    }
}
