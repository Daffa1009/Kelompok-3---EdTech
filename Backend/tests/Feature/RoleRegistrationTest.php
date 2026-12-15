<?php

namespace Tests\Feature;

use App\Models\ClassSession;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class RoleRegistrationTest extends TestCase
{
    use RefreshDatabase;

    public function test_registrasi_siswa_selalu_role_student(): void
    {
        $this->postJson('/api/auth/register/student', [
            'name' => 'Siti Rahma',
            'email' => 'siti@example.com',
            'password' => 'rahasia123',
            'role' => 'admin',
        ])
            ->assertCreated()
            ->assertJsonPath('user.role', 'student')
            ->assertJsonPath('user.tutor_status', null)
            ->assertJsonPath('user.verified', false);

        $this->assertDatabaseHas('users', [
            'email' => 'siti@example.com',
            'role' => 'student',
        ]);
    }

    public function test_registrasi_tutor_baru_pending_dan_mapel_tersimpan(): void
    {
        $this->postJson('/api/auth/register/tutor', [
            'name' => 'Nadia Putri',
            'email' => 'nadia@example.com',
            'password' => 'rahasia123',
            'institution' => 'Universitas Indonesia',
            'education' => 'S1 Pendidikan Matematika',
            'bio' => 'Saya mengajar matematika dengan pendekatan latihan bertahap.',
            'expertise_subjects' => ['MATEMATIKA', 'FISIKA'],
        ])
            ->assertCreated()
            ->assertJsonPath('user.role', 'tutor')
            ->assertJsonPath('user.tutor_status', 'pending')
            ->assertJsonPath('user.verified', false)
            ->assertJsonPath('user.expertise_subjects', ['MATEMATIKA', 'FISIKA']);

        $this->assertDatabaseHas('users', [
            'email' => 'nadia@example.com',
            'role' => 'tutor',
            'tutor_status' => 'pending',
            'verified_at' => null,
        ]);
    }

    public function test_validasi_tutor_memakai_pesan_indonesia(): void
    {
        $this->postJson('/api/auth/register/tutor', [
            'name' => 'Nadia',
            'email' => 'nadia@example.com',
            'password' => 'rahasia123',
            'institution' => 'UI',
            'education' => 'S1',
            'bio' => 'Terlalu singkat.',
            'expertise_subjects' => [],
        ])
            ->assertStatus(422)
            ->assertJsonPath('errors.bio.0', 'Bio minimal 20 karakter.')
            ->assertJsonPath(
                'errors.expertise_subjects.0',
                'Pilih minimal satu mata pelajaran keahlian.',
            );
    }

    public function test_tutor_ditolak_bisa_ajukan_ulang_menjadi_pending(): void
    {
        $tutor = User::factory()->tutor(User::TUTOR_REJECTED)->create();

        $this->actingAs($tutor, 'sanctum')
            ->postJson('/api/me/resubmit')
            ->assertOk()
            ->assertJsonPath('data.tutor_status', 'pending')
            ->assertJsonPath('data.rejection_reason', null);

        $this->assertDatabaseHas('users', [
            'id' => $tutor->id,
            'tutor_status' => 'pending',
            'rejection_reason' => null,
        ]);
    }

    public function test_tutor_approved_tidak_bisa_resubmit(): void
    {
        $tutor = User::factory()->tutor()->create();

        $this->actingAs($tutor, 'sanctum')
            ->postJson('/api/me/resubmit')
            ->assertStatus(422);
    }

    public function test_hanya_tutor_approved_yang_boleh_membuat_sesi(): void
    {
        $payload = [
            'title' => 'Kelas Matematika',
            'subject' => 'MATEMATIKA',
            'description' => 'Latihan soal.',
            'start_time' => now()->addDays(2)->toIso8601String(),
            'duration_minutes' => 60,
            'quota' => 10,
            'price' => 0,
        ];

        foreach ([User::TUTOR_PENDING, User::TUTOR_REJECTED] as $status) {
            $tutor = User::factory()->tutor($status)->create();

            $this->actingAs($tutor, 'sanctum')
                ->postJson('/api/class-sessions', $payload)
                ->assertForbidden()
                ->assertJsonPath('code', 'tutor_not_verified');
        }

        $approved = User::factory()->tutor()->create();

        $this->actingAs($approved, 'sanctum')
            ->postJson('/api/class-sessions', $payload)
            ->assertCreated();
    }

    public function test_tutor_pending_tidak_tampil_di_beranda_dan_profil_publik(): void
    {
        $pending = User::factory()->tutor(User::TUTOR_PENDING)->create();
        $session = ClassSession::factory()->create([
            'tutor_id' => $pending->id,
            'start_time' => now()->addDay(),
        ]);

        $student = User::factory()->student()->create();

        $this->actingAs($student, 'sanctum')
            ->getJson('/api/class-sessions')
            ->assertOk()
            ->assertJsonMissing(['id' => $session->id]);

        $this->actingAs($student, 'sanctum')
            ->getJson("/api/tutors/{$pending->id}")
            ->assertNotFound();

        $this->actingAs($student, 'sanctum')
            ->getJson("/api/tutors/{$pending->id}/reviews")
            ->assertNotFound();
    }

    public function test_hanya_siswa_yang_boleh_enroll_dan_memberi_rating(): void
    {
        $tutor = User::factory()->tutor()->create();
        $session = ClassSession::factory()->create([
            'tutor_id' => $tutor->id,
            'start_time' => now()->subHours(2),
            'duration_minutes' => 60,
        ]);

        $this->actingAs($tutor, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/enroll")
            ->assertForbidden()
            ->assertJsonPath('code', 'students_only');

        $this->actingAs($tutor, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/reviews", [
                'rating' => 5,
            ])
            ->assertForbidden()
            ->assertJsonPath('code', 'students_only');
    }
}
