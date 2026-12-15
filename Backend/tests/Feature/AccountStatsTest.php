<?php

namespace Tests\Feature;

use App\Models\ClassSession;
use App\Models\Enrollment;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Tests\TestCase;

class AccountStatsTest extends TestCase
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

    public function test_statistik_tutor_menghitung_sesi_selesai_dan_siswa_unik(): void
    {
        $tutor = User::factory()->create([
            'role' => User::ROLE_TUTOR,
            'tutor_status' => User::TUTOR_APPROVED,
            'rating_avg' => 4.5,
            'rating_count' => 2,
        ]);
        $studentA = $this->student();
        $studentB = $this->student();
        $pending = $this->student();

        $doneA = $this->classSession($tutor);
        $doneB = $this->classSession($tutor, [
            'start_time' => Carbon::parse('2026-12-10 08:00:00'),
            'duration_minutes' => 90,
        ]);
        $this->classSession($tutor, [
            'start_time' => Carbon::parse('2026-12-10 07:00:00'),
            'status' => 'cancelled',
        ]);
        $this->classSession($tutor, [
            'start_time' => Carbon::parse('2026-12-10 13:00:00'),
        ]);

        Enrollment::factory()->create([
            'class_session_id' => $doneA->id,
            'student_id' => $studentA->id,
            'status' => 'confirmed',
        ]);
        Enrollment::factory()->create([
            'class_session_id' => $doneA->id,
            'student_id' => $studentB->id,
            'status' => 'confirmed',
        ]);
        Enrollment::factory()->create([
            'class_session_id' => $doneB->id,
            'student_id' => $studentA->id,
            'status' => 'confirmed',
        ]);
        Enrollment::factory()->pending()->create([
            'class_session_id' => $doneA->id,
            'student_id' => $pending->id,
        ]);

        $this->actingAs($tutor, 'sanctum')
            ->getJson('/api/me/stats')
            ->assertOk()
            ->assertJsonPath('data.tutor.rating_avg', 4.5)
            ->assertJsonPath('data.tutor.rating_count', 2)
            ->assertJsonPath('data.tutor.sessions_completed', 2)
            ->assertJsonPath('data.tutor.total_students', 2);
    }

    public function test_statistik_siswa_hanya_menghitung_kelas_selesai_dan_pernah_diikuti(): void
    {
        $student = $this->student();
        $otherTutor = $this->tutor();

        $mathA = $this->classSession($otherTutor, [
            'subject' => 'Matematika',
            'duration_minutes' => 60,
        ]);
        $mathB = $this->classSession($otherTutor, [
            'subject' => 'Matematika',
            'start_time' => Carbon::parse('2026-12-10 08:00:00'),
            'duration_minutes' => 90,
        ]);
        $notJoined = $this->classSession($otherTutor, [
            'subject' => 'Fisika',
            'start_time' => Carbon::parse('2026-12-10 07:00:00'),
            'duration_minutes' => 30,
        ]);
        $pending = $this->classSession($otherTutor, [
            'subject' => 'Fisika',
            'start_time' => Carbon::parse('2026-12-10 06:00:00'),
            'duration_minutes' => 45,
        ]);
        $upcoming = $this->classSession($otherTutor, [
            'start_time' => Carbon::parse('2026-12-10 14:00:00'),
        ]);
        $cancelled = $this->classSession($otherTutor, [
            'subject' => 'Fisika',
            'start_time' => Carbon::parse('2026-12-10 05:00:00'),
            'status' => 'cancelled',
        ]);

        Enrollment::factory()->create([
            'class_session_id' => $mathA->id,
            'student_id' => $student->id,
            'status' => 'confirmed',
            'joined_at' => now(),
        ]);
        Enrollment::factory()->create([
            'class_session_id' => $mathB->id,
            'student_id' => $student->id,
            'status' => 'confirmed',
            'joined_at' => now(),
        ]);
        Enrollment::factory()->create([
            'class_session_id' => $notJoined->id,
            'student_id' => $student->id,
            'status' => 'confirmed',
            'joined_at' => null,
        ]);
        Enrollment::factory()->create([
            'class_session_id' => $pending->id,
            'student_id' => $student->id,
            'status' => 'pending_payment',
            'joined_at' => now(),
        ]);
        Enrollment::factory()->create([
            'class_session_id' => $upcoming->id,
            'student_id' => $student->id,
            'status' => 'confirmed',
            'joined_at' => now(),
        ]);
        Enrollment::factory()->create([
            'class_session_id' => $cancelled->id,
            'student_id' => $student->id,
            'status' => 'confirmed',
            'joined_at' => now(),
        ]);

        $this->actingAs($student, 'sanctum')
            ->getJson('/api/me/stats')
            ->assertOk()
            ->assertJsonPath('data.student.classes_completed', 2)
            ->assertJsonPath('data.student.total_learning_hours', 2.5)
            ->assertJsonPath('data.student.top_subject', 'MATEMATIKA');
    }

    public function test_statistik_siswa_baru_mengembalikan_nilai_awal(): void
    {
        $student = $this->student();

        $this->actingAs($student, 'sanctum')
            ->getJson('/api/me/stats')
            ->assertOk()
            ->assertJsonPath('data.tutor.sessions_completed', 0)
            ->assertJsonPath('data.tutor.total_students', 0)
            ->assertJsonPath('data.student.classes_completed', 0)
            ->assertJsonPath('data.student.total_learning_hours', 0)
            ->assertJsonPath('data.student.top_subject', null);
    }

    public function test_statistik_wajib_login(): void
    {
        $this->getJson('/api/me/stats')
            ->assertUnauthorized()
            ->assertJsonPath('code', 'unauthenticated');
    }
}
