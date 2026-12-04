<?php

namespace Tests\Feature;

use App\Models\ClassSession;
use App\Models\Enrollment;
use App\Models\Transaction;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Tests\TestCase;

class MyEnrollmentTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();

        Carbon::setTestNow('2026-12-10 12:00:00');
    }

    protected function tearDown(): void
    {
        Carbon::setTestNow();

        parent::tearDown();
    }

    public function test_daftar_jadwal_wajib_login(): void
    {
        $this->getJson('/api/me/enrollments')
            ->assertUnauthorized()
            ->assertJsonPath('code', 'unauthenticated');
    }

    public function test_tab_upcoming_hanya_sesi_aktif_yang_belum_selesai(): void
    {
        $student = User::factory()->create(['is_tutor' => false]);
        $tutor = User::factory()->create(['is_tutor' => true]);

        $upcoming = ClassSession::factory()->create([
            'tutor_id' => $tutor->id,
            'title' => 'Sesi Akan Datang',
            'start_time' => Carbon::parse('2026-12-11 10:00:00'),
            'duration_minutes' => 60,
        ]);

        $pendingSession = ClassSession::factory()->create([
            'tutor_id' => $tutor->id,
            'title' => 'Sesi Menunggu Bayar',
            'price' => 50000,
            'start_time' => Carbon::parse('2026-12-14 10:00:00'),
        ]);

        $done = ClassSession::factory()->create([
            'tutor_id' => $tutor->id,
            'start_time' => Carbon::parse('2026-12-08 10:00:00'),
        ]);

        $cancelledSession = ClassSession::factory()->create([
            'tutor_id' => $tutor->id,
            'start_time' => Carbon::parse('2026-12-12 10:00:00'),
            'status' => 'cancelled',
        ]);

        $cancelledEnrollmentSession = ClassSession::factory()->create([
            'tutor_id' => $tutor->id,
            'start_time' => Carbon::parse('2026-12-13 10:00:00'),
        ]);

        Enrollment::factory()->create([
            'class_session_id' => $upcoming->id,
            'student_id' => $student->id,
            'status' => 'confirmed',
        ]);
        Enrollment::factory()->create([
            'class_session_id' => $done->id,
            'student_id' => $student->id,
            'status' => 'confirmed',
        ]);
        Enrollment::factory()->create([
            'class_session_id' => $cancelledSession->id,
            'student_id' => $student->id,
            'status' => 'confirmed',
        ]);
        Enrollment::factory()->create([
            'class_session_id' => $cancelledEnrollmentSession->id,
            'student_id' => $student->id,
            'status' => 'cancelled',
        ]);

        $pending = Enrollment::factory()->pending()->create([
            'class_session_id' => $pendingSession->id,
            'student_id' => $student->id,
        ]);

        Transaction::factory()->create([
            'enrollment_id' => $pending->id,
            'amount' => 50000,
            'redirect_url' => 'https://app.sandbox.midtrans.com/snap/v4/redirection/uji',
        ]);

        $response = $this->actingAs($student, 'sanctum')
            ->getJson('/api/me/enrollments?tab=upcoming')
            ->assertOk()
            ->assertJsonCount(2, 'data')
            ->assertJsonPath('meta.tab', 'upcoming')
            ->assertJsonPath('data.0.class_session.id', $upcoming->id)
            ->assertJsonPath('data.1.id', $pending->id)
            ->assertJsonPath('data.1.status', 'pending_payment')
            ->assertJsonPath('data.1.class_session.id', $pendingSession->id)
            ->assertJsonPath('data.1.class_session.tutor.name', $tutor->name)
            ->assertJsonPath(
                'data.1.transaction.redirect_url',
                'https://app.sandbox.midtrans.com/snap/v4/redirection/uji',
            );

        $this->assertNotNull($response->json('meta.server_time'));
        $this->assertStringContainsString('2026-12-10T12:00:00', $response->json('meta.server_time'));
    }

    public function test_tab_done_berisi_sesi_selesai_dan_dibatalkan(): void
    {
        $student = User::factory()->create(['is_tutor' => false]);
        $tutor = User::factory()->create(['is_tutor' => true]);

        $done = ClassSession::factory()->create([
            'tutor_id' => $tutor->id,
            'start_time' => Carbon::parse('2026-12-08 10:00:00'),
        ]);
        $cancelledSession = ClassSession::factory()->create([
            'tutor_id' => $tutor->id,
            'start_time' => Carbon::parse('2026-12-12 10:00:00'),
            'status' => 'cancelled',
        ]);
        $cancelledEnrollmentSession = ClassSession::factory()->create([
            'tutor_id' => $tutor->id,
            'start_time' => Carbon::parse('2026-12-13 10:00:00'),
        ]);

        $doneEnrollment = Enrollment::factory()->create([
            'class_session_id' => $done->id,
            'student_id' => $student->id,
            'status' => 'confirmed',
        ]);
        $cancelledSessionEnrollment = Enrollment::factory()->create([
            'class_session_id' => $cancelledSession->id,
            'student_id' => $student->id,
            'status' => 'confirmed',
        ]);
        $cancelledEnrollment = Enrollment::factory()->create([
            'class_session_id' => $cancelledEnrollmentSession->id,
            'student_id' => $student->id,
            'status' => 'cancelled',
        ]);

        $response = $this->actingAs($student, 'sanctum')
            ->getJson('/api/me/enrollments?tab=done')
            ->assertOk()
            ->assertJsonCount(3, 'data')
            ->assertJsonPath('meta.tab', 'done');

        $this->assertSame(
            [$cancelledEnrollment->id, $cancelledSessionEnrollment->id, $doneEnrollment->id],
            array_column($response->json('data'), 'id'),
        );
    }

    public function test_tab_tidak_valid_dianggap_upcoming(): void
    {
        $student = User::factory()->create(['is_tutor' => false]);
        $tutor = User::factory()->create(['is_tutor' => true]);
        $session = ClassSession::factory()->create([
            'tutor_id' => $tutor->id,
            'start_time' => Carbon::parse('2026-12-11 10:00:00'),
        ]);

        Enrollment::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $student->id,
            'status' => 'confirmed',
        ]);

        $this->actingAs($student, 'sanctum')
            ->getJson('/api/me/enrollments?tab=ngawur')
            ->assertOk()
            ->assertJsonPath('meta.tab', 'upcoming')
            ->assertJsonCount(1, 'data');
    }

    public function test_tidak_menampilkan_enrollment_milik_siswa_lain(): void
    {
        $student = User::factory()->create(['is_tutor' => false]);
        $other = User::factory()->create(['is_tutor' => false]);
        $tutor = User::factory()->create(['is_tutor' => true]);
        $session = ClassSession::factory()->create([
            'tutor_id' => $tutor->id,
            'start_time' => Carbon::parse('2026-12-11 10:00:00'),
        ]);

        Enrollment::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $other->id,
            'status' => 'confirmed',
        ]);

        $this->actingAs($student, 'sanctum')
            ->getJson('/api/me/enrollments?tab=upcoming')
            ->assertOk()
            ->assertJsonCount(0, 'data');
    }
}
