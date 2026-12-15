<?php

namespace Tests\Feature;

use App\Models\ClassSession;
use App\Models\Enrollment;
use App\Models\User;
use App\Support\LegacyRoleMigrator;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class LegacyRoleMigrationTest extends TestCase
{
    use RefreshDatabase;

    public function test_backfill_peran_dan_data_lama_dipertahankan(): void
    {
        $sessionOwner = User::factory()->student()->create();
        $plainStudent = User::factory()->student()->create();
        $otherTutor = User::factory()->tutor()->create();

        $ownSession = ClassSession::factory()->create([
            'tutor_id' => $sessionOwner->id,
        ]);

        Enrollment::factory()->create([
            'class_session_id' => $ownSession->id,
            'student_id' => $sessionOwner->id,
        ]);

        $otherSession = ClassSession::factory()->create([
            'tutor_id' => $otherTutor->id,
        ]);
        $plainEnrollment = Enrollment::factory()->create([
            'class_session_id' => $otherSession->id,
            'student_id' => $plainStudent->id,
        ]);

        $conflicts = (new LegacyRoleMigrator)->run();

        $sessionOwner->refresh();
        $plainStudent->refresh();

        $this->assertSame(User::ROLE_TUTOR, $sessionOwner->role);
        $this->assertSame(User::TUTOR_APPROVED, $sessionOwner->tutor_status);
        $this->assertNotNull($sessionOwner->verified_at);
        $this->assertSame(User::ROLE_STUDENT, $plainStudent->role);
        $this->assertNull($plainStudent->tutor_status);

        $this->assertContains($sessionOwner->id, $conflicts);
        $this->assertDatabaseHas('enrollments', [
            'id' => $plainEnrollment->id,
            'student_id' => $plainStudent->id,
        ]);
        $this->assertDatabaseHas('enrollments', [
            'class_session_id' => $ownSession->id,
            'student_id' => $sessionOwner->id,
        ]);
    }
}
