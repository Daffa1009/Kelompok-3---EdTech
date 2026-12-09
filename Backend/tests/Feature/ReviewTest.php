<?php

namespace Tests\Feature;

use App\Models\ClassSession;
use App\Models\Enrollment;
use App\Models\Review;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Tests\TestCase;

class ReviewTest extends TestCase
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

    private function tutor(): User
    {
        return User::factory()->create(['is_tutor' => true]);
    }

    private function student(): User
    {
        return User::factory()->create(['is_tutor' => false]);
    }

    private function doneSession(User $tutor): ClassSession
    {
        return ClassSession::factory()->create([
            'tutor_id' => $tutor->id,
            'start_time' => Carbon::parse('2026-12-10 09:00:00'),
            'duration_minutes' => 60,
        ]);
    }

    private function enroll(
        ClassSession $session,
        User $student,
        string $status = 'confirmed',
    ): Enrollment {
        return Enrollment::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $student->id,
            'status' => $status,
        ]);
    }

    public function test_rating_wajib_login(): void
    {
        $session = $this->doneSession($this->tutor());

        $this->postJson("/api/class-sessions/{$session->id}/reviews", [
            'rating' => 5,
        ])
            ->assertUnauthorized()
            ->assertJsonPath('code', 'unauthenticated');
    }

    public function test_siswa_confirmed_bisa_memberi_rating_dan_rating_tutor_dihitung(): void
    {
        $tutor = $this->tutor();
        $student = $this->student();
        $session = $this->doneSession($tutor);
        $this->enroll($session, $student);

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/reviews", [
                'rating' => 5,
                'comment' => 'Penjelasannya jelas sekali.',
            ])
            ->assertCreated()
            ->assertJsonPath('data.class_session_id', $session->id)
            ->assertJsonPath('data.student_id', $student->id)
            ->assertJsonPath('data.rating', 5)
            ->assertJsonPath('data.comment', 'Penjelasannya jelas sekali.');

        $this->assertDatabaseHas('reviews', [
            'class_session_id' => $session->id,
            'student_id' => $student->id,
            'rating' => 5,
        ]);

        $tutor->refresh();
        $this->assertSame(5.0, $tutor->rating_avg);
        $this->assertSame(1, $tutor->rating_count);
    }

    public function test_rata_rata_dan_jumlah_rating_dihitung_dari_semua_review(): void
    {
        $tutor = $this->tutor();
        $studentA = $this->student();
        $studentB = $this->student();

        $sessionA = $this->doneSession($tutor);
        $sessionB = $this->doneSession($tutor);

        $this->enroll($sessionA, $studentA);
        $this->enroll($sessionB, $studentB);

        $this->actingAs($studentA, 'sanctum')
            ->postJson("/api/class-sessions/{$sessionA->id}/reviews", ['rating' => 5])
            ->assertCreated();

        $this->actingAs($studentB, 'sanctum')
            ->postJson("/api/class-sessions/{$sessionB->id}/reviews", ['rating' => 3])
            ->assertCreated();

        $tutor->refresh();
        $this->assertSame(4.0, $tutor->rating_avg);
        $this->assertSame(2, $tutor->rating_count);
    }

    public function test_siswa_belum_terdaftar_ditolak(): void
    {
        $session = $this->doneSession($this->tutor());

        $this->actingAs($this->student(), 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/reviews", [
                'rating' => 5,
            ])
            ->assertForbidden()
            ->assertJsonPath('code', 'not_enrolled');

        $this->assertDatabaseCount('reviews', 0);
    }

    public function test_enrollment_pending_payment_ditolak(): void
    {
        $session = $this->doneSession($this->tutor());
        $student = $this->student();
        $this->enroll($session, $student, 'pending_payment');

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/reviews", [
                'rating' => 5,
            ])
            ->assertForbidden()
            ->assertJsonPath('code', 'not_enrolled');
    }

    public function test_sesi_belum_selesai_ditolak(): void
    {
        $tutor = $this->tutor();
        $student = $this->student();
        $session = ClassSession::factory()->create([
            'tutor_id' => $tutor->id,
            'start_time' => Carbon::parse('2026-12-10 12:30:00'),
            'duration_minutes' => 60,
        ]);
        $this->enroll($session, $student);

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/reviews", [
                'rating' => 5,
            ])
            ->assertStatus(422)
            ->assertJsonPath('code', 'session_not_done');

        $this->assertDatabaseCount('reviews', 0);
    }

    public function test_review_ganda_ditolak(): void
    {
        $tutor = $this->tutor();
        $student = $this->student();
        $session = $this->doneSession($tutor);
        $this->enroll($session, $student);

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/reviews", ['rating' => 5])
            ->assertCreated();

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/reviews", ['rating' => 1])
            ->assertStatus(422)
            ->assertJsonPath('code', 'already_reviewed');

        $this->assertDatabaseCount('reviews', 1);
        $this->assertSame(5, Review::first()->rating);

        $tutor->refresh();
        $this->assertSame(5.0, $tutor->rating_avg);
        $this->assertSame(1, $tutor->rating_count);
    }

    public function test_rating_harus_antara_1_sampai_5(): void
    {
        $tutor = $this->tutor();
        $student = $this->student();
        $session = $this->doneSession($tutor);
        $this->enroll($session, $student);

        foreach ([0, 6] as $rating) {
            $this->actingAs($student, 'sanctum')
                ->postJson("/api/class-sessions/{$session->id}/reviews", [
                    'rating' => $rating,
                ])
                ->assertStatus(422)
                ->assertJsonValidationErrors('rating');
        }

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/reviews", [])
            ->assertStatus(422)
            ->assertJsonValidationErrors('rating');

        $this->assertDatabaseCount('reviews', 0);
    }

    public function test_komentar_maksimal_300_karakter(): void
    {
        $tutor = $this->tutor();
        $student = $this->student();
        $session = $this->doneSession($tutor);
        $this->enroll($session, $student);

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/reviews", [
                'rating' => 5,
                'comment' => str_repeat('a', 301),
            ])
            ->assertStatus(422)
            ->assertJsonPath('errors.comment.0', 'Komentar maksimal 300 karakter.');

        $this->assertDatabaseCount('reviews', 0);
    }

    public function test_daftar_enrollment_menandai_sesi_yang_sudah_direview(): void
    {
        $tutor = $this->tutor();
        $student = $this->student();
        $session = $this->doneSession($tutor);
        $this->enroll($session, $student);

        Review::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $student->id,
            'rating' => 4,
        ]);

        $this->actingAs($student, 'sanctum')
            ->getJson('/api/me/enrollments?tab=done')
            ->assertOk()
            ->assertJsonPath('data.0.class_session.id', $session->id)
            ->assertJsonPath('data.0.reviewed', true)
            ->assertJsonPath('data.0.review_rating', 4);
    }
}
