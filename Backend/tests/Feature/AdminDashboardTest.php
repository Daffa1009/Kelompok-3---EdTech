<?php

namespace Tests\Feature;

use App\Models\ClassSession;
use App\Models\Enrollment;
use App\Models\Review;
use App\Models\Transaction;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AdminDashboardTest extends TestCase
{
    use RefreshDatabase;

    public function test_summary_menghitung_metrik_utama(): void
    {
        $admin = User::factory()->admin()->create();
        $approved = User::factory()->tutor()->create();
        User::factory()->tutor(User::TUTOR_PENDING)->create();
        User::factory()->tutor(User::TUTOR_REJECTED)->create();

        $studentA = User::factory()->student()->create();
        $studentB = User::factory()->student()->create();

        $done = ClassSession::factory()->create([
            'tutor_id' => $approved->id,
            'subject' => 'MATEMATIKA',
            'quota' => 2,
            'start_time' => now()->subHours(2),
            'duration_minutes' => 60,
        ]);
        $scheduled = ClassSession::factory()->create([
            'tutor_id' => $approved->id,
            'subject' => 'MATEMATIKA',
            'start_time' => now()->addDay(),
        ]);
        $live = ClassSession::factory()->create([
            'tutor_id' => $approved->id,
            'subject' => 'FISIKA',
            'start_time' => now()->subMinutes(10),
            'duration_minutes' => 60,
        ]);
        $cancelled = ClassSession::factory()->create([
            'tutor_id' => $approved->id,
            'subject' => 'CODING',
            'status' => 'cancelled',
            'start_time' => now()->addDays(2),
        ]);

        $doneA = Enrollment::factory()->create([
            'class_session_id' => $done->id,
            'student_id' => $studentA->id,
        ]);
        Enrollment::factory()->create([
            'class_session_id' => $done->id,
            'student_id' => $studentB->id,
        ]);
        Enrollment::factory()->create([
            'class_session_id' => $scheduled->id,
            'student_id' => $studentA->id,
        ]);
        Enrollment::factory()->create([
            'class_session_id' => $live->id,
            'student_id' => $studentB->id,
        ]);
        Enrollment::factory()->create([
            'class_session_id' => $cancelled->id,
            'student_id' => $studentA->id,
        ]);

        Transaction::factory()->paid()->create([
            'enrollment_id' => $doneA->id,
            'amount' => 100000,
            'platform_fee' => 15000,
        ]);
        Transaction::factory()->create([
            'enrollment_id' => $doneA->id,
            'amount' => 40000,
            'platform_fee' => 6000,
            'status' => 'refunded',
        ]);
        Transaction::factory()->create([
            'enrollment_id' => $doneA->id,
            'amount' => 20000,
            'platform_fee' => 3000,
            'status' => 'refund_pending',
        ]);

        Review::factory()->create([
            'class_session_id' => $done->id,
            'student_id' => $studentA->id,
            'rating' => 4,
        ]);

        $this->actingAs($admin, 'sanctum')
            ->getJson('/api/admin/summary?range=7d')
            ->assertOk()
            ->assertJsonPath('data.pengguna.siswa', 2)
            ->assertJsonPath('data.pengguna.tutor_approved', 1)
            ->assertJsonPath('data.pengguna.tutor_pending', 1)
            ->assertJsonPath('data.pengguna.tutor_rejected', 1)
            ->assertJsonPath('data.sesi.terjadwal', 1)
            ->assertJsonPath('data.sesi.berlangsung', 1)
            ->assertJsonPath('data.sesi.selesai', 1)
            ->assertJsonPath('data.sesi.dibatalkan', 1)
            ->assertJsonPath('data.sesi_terlaksana', 1)
            ->assertJsonPath('data.pendaftaran_confirmed', 5)
            ->assertJsonPath('data.rata_rata_isi_kursi', 100)
            ->assertJsonPath('data.rating_rata_rata', 4)
            ->assertJsonPath('data.transaksi_paid', 1)
            ->assertJsonPath('data.pendapatan_kotor', 60000)
            ->assertJsonPath('data.komisi_platform', 15000)
            ->assertJsonPath('data.bagian_tutor', 45000)
            ->assertJsonPath('data.refund_pending.jumlah', 1)
            ->assertJsonPath('data.refund_pending.nilai', 20000)
            ->assertJsonPath('data.tutor_menunggu_verifikasi', 1);
    }

    public function test_series_menghasilkan_deret_harian(): void
    {
        $admin = User::factory()->admin()->create();
        $tutor = User::factory()->tutor()->create();
        $student = User::factory()->student()->create();
        $session = ClassSession::factory()->create([
            'tutor_id' => $tutor->id,
            'start_time' => now()->subHours(2),
        ]);
        $enrollment = Enrollment::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $student->id,
        ]);
        Transaction::factory()->paid()->create([
            'enrollment_id' => $enrollment->id,
            'amount' => 50000,
        ]);

        $response = $this->actingAs($admin, 'sanctum')
            ->getJson('/api/admin/series?range=7d')
            ->assertOk();

        $rows = collect($response->json('data'));

        $this->assertCount(7, $rows);
        $this->assertSame(50000, (int) $rows->sum('pendapatan'));
        $this->assertSame(1, (int) $rows->sum('sesi_selesai'));
    }

    public function test_top_menampilkan_tutor_dan_mapel(): void
    {
        $admin = User::factory()->admin()->create();
        $tutor = User::factory()->tutor()->create(['rating_avg' => 4.8]);
        $student = User::factory()->student()->create();
        $session = ClassSession::factory()->create([
            'tutor_id' => $tutor->id,
            'subject' => 'MATEMATIKA',
            'start_time' => now()->subHours(2),
        ]);
        Enrollment::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $student->id,
        ]);

        $this->actingAs($admin, 'sanctum')
            ->getJson('/api/admin/top?range=30d')
            ->assertOk()
            ->assertJsonPath('data.tutors.0.id', $tutor->id)
            ->assertJsonPath('data.tutors.0.sessions_completed', 1)
            ->assertJsonPath('data.subjects.0.subject', 'MATEMATIKA')
            ->assertJsonPath('data.subjects.0.enrollments', 1);
    }

    public function test_range_tidak_valid_ditolak(): void
    {
        $admin = User::factory()->admin()->create();

        $this->actingAs($admin, 'sanctum')
            ->getJson('/api/admin/summary?range=1y')
            ->assertStatus(422);
    }
}
