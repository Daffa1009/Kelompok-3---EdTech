<?php

namespace Tests\Feature;

use App\Models\ClassSession;
use App\Models\Enrollment;
use App\Models\Review;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Tests\TestCase;

class AccountActivityTest extends TestCase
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
        return User::factory()->tutor()->create();
    }

    private function student(): User
    {
        return User::factory()->student()->create();
    }

    /**
     * @param  array<string, mixed>  $overrides
     */
    private function classSession(User $tutor, array $overrides = []): ClassSession
    {
        return ClassSession::factory()->create(array_merge([
            'tutor_id' => $tutor->id,
            'subject' => 'Matematika',
            'start_time' => Carbon::parse('2026-12-10 09:00:00'),
            'duration_minutes' => 60,
        ], $overrides));
    }

    public function test_aktivitas_tutor_memuat_sesi_dan_ulasan_masuk(): void
    {
        $tutor = $this->tutor();
        $budi = User::factory()->create(['name' => 'Budi Santoso']);
        $siti = User::factory()->create(['name' => 'Siti Aminah']);

        $done = $this->classSession($tutor);
        $this->classSession($tutor, [
            'start_time' => Carbon::parse('2026-12-10 14:00:00'),
        ]);
        $this->classSession($tutor, [
            'start_time' => Carbon::parse('2026-12-10 07:00:00'),
        ]);

        Enrollment::factory()->create([
            'class_session_id' => $done->id,
            'student_id' => $budi->id,
            'status' => 'confirmed',
        ]);
        Enrollment::factory()->create([
            'class_session_id' => $done->id,
            'student_id' => $siti->id,
            'status' => 'confirmed',
        ]);
        Enrollment::factory()->pending()->create([
            'class_session_id' => $done->id,
            'student_id' => $this->student()->id,
        ]);

        Review::factory()->create([
            'class_session_id' => $done->id,
            'student_id' => $budi->id,
            'rating' => 5,
            'comment' => 'Jelas sekali.',
        ]);
        Review::factory()->create([
            'class_session_id' => $done->id,
            'student_id' => $siti->id,
            'rating' => 4,
            'comment' => 'Menyenangkan.',
        ]);

        $this->actingAs($tutor, 'sanctum')
            ->getJson('/api/me/activity?mode=tutor')
            ->assertOk()
            ->assertJsonPath('meta.mode', 'tutor')
            ->assertJsonPath('meta.sessions_total', 3)
            ->assertJsonPath('meta.reviews_total', 2)
            ->assertJsonCount(3, 'data.sessions')
            ->assertJsonPath('data.sessions.0.start_time', '2026-12-10T14:00:00+00:00')
            ->assertJsonPath('data.sessions.1.id', $done->id)
            ->assertJsonPath('data.sessions.1.status', 'done')
            ->assertJsonPath('data.sessions.1.participants_count', 2)
            ->assertJsonCount(2, 'data.reviews')
            ->assertJsonPath('data.reviews.0.student_first_name', 'Siti')
            ->assertJsonPath('data.reviews.0.rating', 4)
            ->assertJsonPath('data.reviews.0.comment', 'Menyenangkan.')
            ->assertJsonPath('data.reviews.1.student_first_name', 'Budi')
            ->assertJsonPath('data.reviews.1.class_session_title', $done->title);
    }

    public function test_aktivitas_tutor_berpaginasi(): void
    {
        $tutor = $this->tutor();

        foreach (range(1, 11) as $index) {
            $this->classSession($tutor, [
                'start_time' => Carbon::parse('2026-12-10 09:00:00')
                    ->subDays($index),
            ]);
        }

        $this->actingAs($tutor, 'sanctum')
            ->getJson('/api/me/activity?mode=tutor')
            ->assertOk()
            ->assertJsonCount(10, 'data.sessions')
            ->assertJsonPath('meta.sessions_total', 11)
            ->assertJsonPath('meta.sessions_last_page', 2);

        $this->actingAs($tutor, 'sanctum')
            ->getJson('/api/me/activity?mode=tutor&page=2')
            ->assertOk()
            ->assertJsonCount(1, 'data.sessions')
            ->assertJsonPath('meta.page', 2);
    }

    public function test_aktivitas_siswa_memuat_riwayat_dan_review_sendiri(): void
    {
        $student = $this->student();
        $tutor = User::factory()->create([
            'role' => User::ROLE_TUTOR,
            'tutor_status' => User::TUTOR_APPROVED,
            'name' => 'Nadia Putri',
        ]);

        $newer = $this->classSession($tutor, [
            'start_time' => Carbon::parse('2026-12-10 09:00:00'),
        ]);
        $older = $this->classSession($tutor, [
            'subject' => 'Fisika',
            'start_time' => Carbon::parse('2026-12-10 08:00:00'),
        ]);
        $upcoming = $this->classSession($tutor, [
            'start_time' => Carbon::parse('2026-12-10 14:00:00'),
        ]);
        $cancelled = $this->classSession($tutor, [
            'start_time' => Carbon::parse('2026-12-09 08:00:00'),
            'status' => 'cancelled',
        ]);

        foreach ([$newer, $older, $upcoming, $cancelled] as $session) {
            Enrollment::factory()->create([
                'class_session_id' => $session->id,
                'student_id' => $student->id,
                'status' => 'confirmed',
                'joined_at' => now(),
            ]);
        }

        Review::factory()->create([
            'class_session_id' => $newer->id,
            'student_id' => $student->id,
            'rating' => 5,
            'comment' => 'Mantap.',
        ]);

        $this->actingAs($student, 'sanctum')
            ->getJson('/api/me/activity?mode=student')
            ->assertOk()
            ->assertJsonPath('meta.mode', 'student')
            ->assertJsonPath('meta.total', 2)
            ->assertJsonCount(2, 'data')
            ->assertJsonPath('data.0.class_session_id', $newer->id)
            ->assertJsonPath('data.0.title', $newer->title)
            ->assertJsonPath('data.0.tutor_name', 'Nadia Putri')
            ->assertJsonPath('data.0.my_review.rating', 5)
            ->assertJsonPath('data.0.my_review.comment', 'Mantap.')
            ->assertJsonPath('data.1.class_session_id', $older->id)
            ->assertJsonPath('data.1.my_review', null);
    }

    public function test_aktivitas_siswa_berpaginasi(): void
    {
        $student = $this->student();
        $tutor = $this->tutor();

        foreach (range(1, 11) as $index) {
            $session = $this->classSession($tutor, [
                'start_time' => Carbon::parse('2026-12-10 09:00:00')
                    ->subDays($index),
            ]);

            Enrollment::factory()->create([
                'class_session_id' => $session->id,
                'student_id' => $student->id,
                'status' => 'confirmed',
                'joined_at' => now(),
            ]);
        }

        $this->actingAs($student, 'sanctum')
            ->getJson('/api/me/activity?mode=student')
            ->assertOk()
            ->assertJsonCount(10, 'data')
            ->assertJsonPath('meta.total', 11)
            ->assertJsonPath('meta.last_page', 2);

        $this->actingAs($student, 'sanctum')
            ->getJson('/api/me/activity?mode=student&page=2')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('meta.page', 2);
    }

    public function test_aktivitas_mengikuti_role_dan_validasi_halaman(): void
    {
        $tutor = $this->tutor();
        $student = $this->student();

        $this->actingAs($tutor, 'sanctum')
            ->getJson('/api/me/activity')
            ->assertOk()
            ->assertJsonPath('meta.mode', 'tutor');

        $this->actingAs($student, 'sanctum')
            ->getJson('/api/me/activity')
            ->assertOk()
            ->assertJsonPath('meta.mode', 'student');

        $this->actingAs($student, 'sanctum')
            ->getJson('/api/me/activity?page=0')
            ->assertStatus(422)
            ->assertJsonPath('errors.page.0', 'Halaman aktivitas minimal 1.');
    }

    public function test_aktivitas_wajib_login(): void
    {
        $this->getJson('/api/me/activity')
            ->assertUnauthorized()
            ->assertJsonPath('code', 'unauthenticated');
    }
}
