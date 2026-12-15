<?php

namespace Tests\Feature;

use App\Models\ClassSession;
use App\Models\Enrollment;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class ClassSessionDetailTest extends TestCase
{
    use RefreshDatabase;

    private function student(): User
    {
        return User::factory()->student()->create();
    }

    public function test_detail_wajib_login(): void
    {
        $session = ClassSession::factory()->create();

        $this->getJson("/api/class-sessions/{$session->id}")
            ->assertUnauthorized();
    }

    public function test_detail_memuat_tutor_dan_kuota(): void
    {
        $student = $this->student();
        $tutor = User::factory()->create([
            'role' => User::ROLE_TUTOR,
            'tutor_status' => User::TUTOR_APPROVED,
            'name' => 'Nadia Putri',
            'bio' => 'Pengajar bahasa Inggris.',
            'institution' => 'SMA Negeri 3',
            'education' => 'S1 Sastra Inggris',
            'rating_avg' => 4.7,
        ]);
        $tutor->userSubjects()->create([
            'subject' => 'B. INGGRIS',
            'kind' => 'expertise',
        ]);
        $session = ClassSession::factory()->create([
            'tutor_id' => $tutor->id,
            'quota' => 8,
        ]);

        $this->actingAs($student, 'sanctum')
            ->getJson("/api/class-sessions/{$session->id}")
            ->assertOk()
            ->assertJsonPath('data.id', $session->id)
            ->assertJsonPath('data.tutor.name', 'Nadia Putri')
            ->assertJsonPath('data.tutor.bio', 'Pengajar bahasa Inggris.')
            ->assertJsonPath('data.tutor.institution', 'SMA Negeri 3')
            ->assertJsonPath('data.tutor.education', 'S1 Sastra Inggris')
            ->assertJsonPath('data.tutor.expertise_subjects', ['B. INGGRIS'])
            ->assertJsonPath('data.tutor.rating_avg', 4.7)
            ->assertJsonPath('data.quota', 8)
            ->assertJsonPath('data.enrolled_count', 0)
            ->assertJsonPath('data.sisa_kuota', 8)
            ->assertJsonPath('data.is_owner', false)
            ->assertJsonPath('data.enrollment', null);
    }

    public function test_detail_menampilkan_enrollment_milik_user_sendiri(): void
    {
        $tutor = User::factory()->tutor()->create();
        $studentA = $this->student();
        $studentB = $this->student();
        $studentC = $this->student();

        $session = ClassSession::factory()->create([
            'tutor_id' => $tutor->id,
            'quota' => 5,
        ]);

        Enrollment::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $studentA->id,
            'status' => 'confirmed',
        ]);
        Enrollment::factory()->pending()->create([
            'class_session_id' => $session->id,
            'student_id' => $studentB->id,
        ]);

        $this->actingAs($studentA, 'sanctum')
            ->getJson("/api/class-sessions/{$session->id}")
            ->assertOk()
            ->assertJsonPath('data.enrollment.status', 'confirmed')
            ->assertJsonPath('data.enrolled_count', 2)
            ->assertJsonPath('data.sisa_kuota', 3);

        $this->actingAs($studentB, 'sanctum')
            ->getJson("/api/class-sessions/{$session->id}")
            ->assertOk()
            ->assertJsonPath('data.enrollment.status', 'pending_payment');

        $this->actingAs($studentC, 'sanctum')
            ->getJson("/api/class-sessions/{$session->id}")
            ->assertOk()
            ->assertJsonPath('data.enrollment', null)
            ->assertJsonPath('data.enrolled_count', 2);
    }

    public function test_kursi_terisi_menghitung_confirmed_dan_pending_aktif_saja(): void
    {
        $tutor = User::factory()->tutor()->create();
        $student = $this->student();

        $session = ClassSession::factory()->create([
            'tutor_id' => $tutor->id,
            'quota' => 4,
        ]);

        Enrollment::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $student->id,
        ]);
        Enrollment::factory()->pending()->create([
            'class_session_id' => $session->id,
            'student_id' => $this->student()->id,
        ]);
        Enrollment::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $this->student()->id,
            'status' => 'pending_payment',
            'expires_at' => now()->subMinute(),
        ]);
        Enrollment::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $this->student()->id,
            'status' => 'cancelled',
        ]);

        $this->actingAs($student, 'sanctum')
            ->getJson("/api/class-sessions/{$session->id}")
            ->assertOk()
            ->assertJsonPath('data.enrolled_count', 2)
            ->assertJsonPath('data.sisa_kuota', 2);
    }

    public function test_is_owner_benar_untuk_tutor_pemilik(): void
    {
        $tutor = User::factory()->tutor()->create();
        $session = ClassSession::factory()->create(['tutor_id' => $tutor->id]);

        $this->actingAs($tutor, 'sanctum')
            ->getJson("/api/class-sessions/{$session->id}")
            ->assertOk()
            ->assertJsonPath('data.is_owner', true);
    }

    public function test_detail_sesi_cancelled_tetap_menampilkan_status_cancelled(): void
    {
        $student = $this->student();
        $session = ClassSession::factory()->create(['status' => 'cancelled']);

        $this->actingAs($student, 'sanctum')
            ->getJson("/api/class-sessions/{$session->id}")
            ->assertOk()
            ->assertJsonPath('data.status', 'cancelled');
    }

    public function test_detail_sesi_tidak_ditemukan(): void
    {
        $student = $this->student();

        $this->actingAs($student, 'sanctum')
            ->getJson('/api/class-sessions/99999')
            ->assertNotFound()
            ->assertJsonPath('code', 'not_found');
    }
}
