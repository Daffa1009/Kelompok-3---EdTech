<?php

namespace Tests\Feature;

use App\Models\ClassSession;
use App\Models\Enrollment;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class StudentProfileTest extends TestCase
{
    use RefreshDatabase;

    public function test_tutor_yang_pernah_sesi_dengan_siswa_bisa_melihat_profil_tanpa_email(): void
    {
        $tutor = User::factory()->tutor()->create();
        $student = User::factory()->student()->create([
            'name' => 'Salsabila Rahma',
            'institution' => 'SMAN 1 Jakarta',
            'grade_level' => 'Kelas 12',
            'bio' => 'Sedang mempersiapkan UTBK.',
        ]);
        $student->userSubjects()->createMany([
            ['subject' => 'MATEMATIKA', 'kind' => 'interest'],
            ['subject' => 'FISIKA', 'kind' => 'interest'],
        ]);

        $done = ClassSession::factory()->create([
            'tutor_id' => $tutor->id,
            'start_time' => now()->subHours(2),
            'duration_minutes' => 60,
        ]);

        Enrollment::factory()->create([
            'class_session_id' => $done->id,
            'student_id' => $student->id,
            'status' => 'confirmed',
        ]);

        $response = $this->actingAs($tutor, 'sanctum')
            ->getJson("/api/students/{$student->id}")
            ->assertOk()
            ->assertJsonPath('data.name', 'Salsabila Rahma')
            ->assertJsonPath('data.institution', 'SMAN 1 Jakarta')
            ->assertJsonPath('data.grade_level', 'Kelas 12')
            ->assertJsonPath('data.interest_subjects', ['MATEMATIKA', 'FISIKA'])
            ->assertJsonPath('data.classes_completed', 1);

        $payload = $response->json('data');
        $this->assertArrayNotHasKey('email', $payload);
        $this->assertArrayHasKey('member_since', $payload);
    }

    public function test_tutor_lain_dan_siswa_ditolak(): void
    {
        $owner = User::factory()->tutor()->create();
        $otherTutor = User::factory()->tutor()->create();
        $student = User::factory()->student()->create();
        $viewer = User::factory()->student()->create();

        $session = ClassSession::factory()->create(['tutor_id' => $owner->id]);
        Enrollment::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $student->id,
        ]);

        $this->actingAs($otherTutor, 'sanctum')
            ->getJson("/api/students/{$student->id}")
            ->assertForbidden();

        $this->actingAs($viewer, 'sanctum')
            ->getJson("/api/students/{$student->id}")
            ->assertForbidden();
    }

    public function test_admin_bisa_melihat_profil_siswa(): void
    {
        $admin = User::factory()->admin()->create();
        $student = User::factory()->student()->create();

        $this->actingAs($admin, 'sanctum')
            ->getJson("/api/students/{$student->id}")
            ->assertOk()
            ->assertJsonPath('data.id', $student->id);
    }
}
