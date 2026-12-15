<?php

namespace Tests\Feature;

use App\Models\ClassSession;
use App\Models\Enrollment;
use App\Models\Transaction;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class SessionParticipantsTest extends TestCase
{
    use RefreshDatabase;

    public function test_tutor_pemilik_melihat_peserta_dan_ringkasan_tanpa_email(): void
    {
        $tutor = User::factory()->tutor()->create();
        $session = ClassSession::factory()->create([
            'tutor_id' => $tutor->id,
            'quota' => 5,
        ]);

        $confirmed = User::factory()->student()->create(['name' => 'Siswa Lunas']);
        $pending = User::factory()->student()->create(['name' => 'Siswa Menunggu']);

        $confirmedEnrollment = Enrollment::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $confirmed->id,
            'status' => 'confirmed',
        ]);
        Transaction::factory()->paid()->create([
            'enrollment_id' => $confirmedEnrollment->id,
        ]);

        Enrollment::factory()->pending()->create([
            'class_session_id' => $session->id,
            'student_id' => $pending->id,
        ]);

        $response = $this->actingAs($tutor, 'sanctum')
            ->getJson("/api/class-sessions/{$session->id}/participants")
            ->assertOk()
            ->assertJsonPath('summary.terdaftar', 1)
            ->assertJsonPath('summary.menunggu_bayar', 1)
            ->assertJsonPath('summary.kuota', 5)
            ->assertJsonPath('summary.sisa', 3);

        $rows = $response->json('data');
        $this->assertCount(2, $rows);
        $this->assertArrayHasKey('id', $rows[0]);
        $this->assertArrayHasKey('avatar_url', $rows[0]);
        $this->assertArrayHasKey('institution', $rows[0]);
        $this->assertArrayHasKey('grade_level', $rows[0]);
        $this->assertArrayHasKey('registered_at', $rows[0]);
        $this->assertArrayNotHasKey('email', $rows[0]);

        $first = collect($rows)->firstWhere('id', $confirmed->id);
        $second = collect($rows)->firstWhere('id', $pending->id);

        $this->assertSame('confirmed', $first['status']);
        $this->assertTrue($first['paid']);
        $this->assertSame('pending_payment', $second['status']);
        $this->assertFalse($second['paid']);
    }

    public function test_non_pemilik_dan_tutor_lain_ditolak(): void
    {
        $owner = User::factory()->tutor()->create();
        $otherTutor = User::factory()->tutor()->create();
        $student = User::factory()->student()->create();
        $session = ClassSession::factory()->create(['tutor_id' => $owner->id]);

        $this->actingAs($otherTutor, 'sanctum')
            ->getJson("/api/class-sessions/{$session->id}/participants")
            ->assertForbidden();

        $this->actingAs($student, 'sanctum')
            ->getJson("/api/class-sessions/{$session->id}/participants")
            ->assertForbidden();
    }

    public function test_sesi_dibatalkan_tetap_menampilkan_peserta_sebelumnya(): void
    {
        $tutor = User::factory()->tutor()->create();
        $session = ClassSession::factory()->create([
            'tutor_id' => $tutor->id,
            'quota' => 4,
        ]);

        $student = User::factory()->student()->create(['name' => 'Peserta Historis']);

        $enrollment = Enrollment::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $student->id,
            'status' => 'cancelled',
            'expires_at' => null,
        ]);
        Transaction::factory()->paid()->create([
            'enrollment_id' => $enrollment->id,
            'status' => 'refund_pending',
        ]);

        $session->update(['status' => 'cancelled']);

        $this->actingAs($tutor, 'sanctum')
            ->getJson("/api/class-sessions/{$session->id}/participants")
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.id', $student->id)
            ->assertJsonPath('data.0.status', 'confirmed')
            ->assertJsonPath('data.0.paid', true)
            ->assertJsonPath('summary.terdaftar', 1)
            ->assertJsonPath('summary.kuota', 4)
            ->assertJsonPath('summary.sisa', 3);
    }
}
