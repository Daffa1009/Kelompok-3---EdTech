<?php

namespace Tests\Feature;

use App\Models\ClassSession;
use App\Models\Enrollment;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Tests\TestCase;

class TutorProfileTest extends TestCase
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

    private function viewer(): User
    {
        return User::factory()->create(['is_tutor' => false]);
    }

    /**
     * @param  array<string, mixed>  $overrides
     */
    private function tutor(array $overrides = []): User
    {
        return User::factory()->create(array_merge(['is_tutor' => true], $overrides));
    }

    /**
     * @param  array<string, mixed>  $overrides
     */
    private function classSession(User $tutor, array $overrides = []): ClassSession
    {
        return ClassSession::factory()->create(array_merge([
            'tutor_id' => $tutor->id,
            'start_time' => Carbon::parse('2026-12-12 09:00:00'),
        ], $overrides));
    }

    public function test_profil_hanya_untuk_tutor_atau_user_yang_punya_sesi(): void
    {
        $viewer = $this->viewer();
        $student = User::factory()->create(['is_tutor' => false]);

        $this->actingAs($viewer, 'sanctum')
            ->getJson("/api/tutors/{$student->id}")
            ->assertNotFound()
            ->assertJsonPath('code', 'not_found');
    }

    public function test_user_dengan_sesi_tetapi_bukan_tutor_tetap_bisa_diakses(): void
    {
        $viewer = $this->viewer();
        $owner = User::factory()->create(['is_tutor' => false]);
        $this->classSession($owner);

        $this->actingAs($viewer, 'sanctum')
            ->getJson("/api/tutors/{$owner->id}")
            ->assertOk()
            ->assertJsonPath('data.id', $owner->id);
    }

    public function test_profil_wajib_login(): void
    {
        $tutor = $this->tutor();

        $this->getJson("/api/tutors/{$tutor->id}")
            ->assertUnauthorized()
            ->assertJsonPath('code', 'unauthenticated');
    }

    public function test_profil_tidak_membocorkan_field_privat(): void
    {
        $viewer = $this->viewer();
        $tutor = $this->tutor([
            'name' => 'Rina Kartika',
            'email' => 'rahasia@example.com',
            'institution' => 'Universitas Indonesia',
            'education' => 'S1 Matematika',
            'bio' => 'Suka mengajar.',
            'grade_level' => 'sma',
            'rating_avg' => 4.8,
            'rating_count' => 12,
        ]);
        $tutor->userSubjects()->createMany([
            ['kind' => 'expertise', 'subject' => 'MATEMATIKA'],
            ['kind' => 'interest', 'subject' => 'FISIKA'],
        ]);

        $response = $this->actingAs($viewer, 'sanctum')
            ->getJson("/api/tutors/{$tutor->id}")
            ->assertOk()
            ->assertJsonPath('data.name', 'Rina Kartika')
            ->assertJsonPath('data.institution', 'Universitas Indonesia')
            ->assertJsonPath('data.education', 'S1 Matematika')
            ->assertJsonPath('data.expertise_subjects', ['MATEMATIKA'])
            ->assertJsonPath('data.rating_avg', 4.8)
            ->assertJsonPath('data.rating_count', 12)
            ->assertJsonPath('data.member_since', $tutor->created_at->year);

        $response->assertJsonMissingPath('data.email');
        $response->assertJsonMissingPath('data.grade_level');
        $response->assertJsonMissingPath('data.interest_subjects');
        $this->assertStringNotContainsString('rahasia@example.com', $response->getContent());
    }

    public function test_statistik_tutor_konsisten_dengan_me_stats(): void
    {
        $viewer = $this->viewer();
        $tutor = $this->tutor(['rating_avg' => 4.5, 'rating_count' => 2]);
        $studentA = User::factory()->create();
        $studentB = User::factory()->create();

        $doneA = $this->classSession($tutor, [
            'start_time' => Carbon::parse('2026-12-10 09:00:00'),
        ]);
        $doneB = $this->classSession($tutor, [
            'start_time' => Carbon::parse('2026-12-10 10:00:00'),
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

        $profile = $this->actingAs($viewer, 'sanctum')
            ->getJson("/api/tutors/{$tutor->id}")
            ->assertOk()
            ->assertJsonPath('data.sessions_completed', 2)
            ->assertJsonPath('data.total_students', 2)
            ->json('data');

        $stats = $this->actingAs($tutor, 'sanctum')
            ->getJson('/api/me/stats')
            ->assertOk()
            ->json('data.tutor');

        $this->assertSame($stats['sessions_completed'], $profile['sessions_completed']);
        $this->assertSame($stats['total_students'], $profile['total_students']);
        $this->assertSame($stats['rating_avg'], $profile['rating_avg']);
        $this->assertSame($stats['rating_count'], $profile['rating_count']);
    }

    public function test_sesi_dibatalkan_dan_masa_lalu_tidak_masuk_sesi_mendatang(): void
    {
        $viewer = $this->viewer();
        $tutor = $this->tutor();
        $student = User::factory()->create();

        $upcoming = $this->classSession($tutor, [
            'title' => 'Sesi Mendatang',
            'subject' => 'Matematika',
            'start_time' => Carbon::parse('2026-12-12 09:00:00'),
            'quota' => 5,
            'price' => 50000,
        ]);
        $cancelled = $this->classSession($tutor, [
            'title' => 'Sesi Batal',
            'start_time' => Carbon::parse('2026-12-12 10:00:00'),
            'status' => 'cancelled',
        ]);
        $past = $this->classSession($tutor, [
            'title' => 'Sesi Lampau',
            'start_time' => Carbon::parse('2026-12-09 09:00:00'),
        ]);

        Enrollment::factory()->create([
            'class_session_id' => $upcoming->id,
            'student_id' => $student->id,
            'status' => 'confirmed',
        ]);

        $sessions = $this->actingAs($viewer, 'sanctum')
            ->getJson("/api/tutors/{$tutor->id}")
            ->assertOk()
            ->assertJsonCount(1, 'data.upcoming_sessions')
            ->assertJsonPath('data.upcoming_sessions.0.id', $upcoming->id)
            ->assertJsonPath('data.upcoming_sessions.0.title', 'Sesi Mendatang')
            ->assertJsonPath('data.upcoming_sessions.0.subject', 'Matematika')
            ->assertJsonPath('data.upcoming_sessions.0.price', 50000)
            ->assertJsonPath('data.upcoming_sessions.0.sisa_kuota', 4)
            ->json('data.upcoming_sessions');

        $ids = array_column($sessions, 'id');

        $this->assertNotContains($cancelled->id, $ids);
        $this->assertNotContains($past->id, $ids);
    }

    public function test_sesi_mendatang_dibatasi_sepuluh(): void
    {
        $viewer = $this->viewer();
        $tutor = $this->tutor();

        foreach (range(1, 12) as $index) {
            $this->classSession($tutor, [
                'start_time' => Carbon::parse('2026-12-12 09:00:00')->addDays($index),
            ]);
        }

        $this->actingAs($viewer, 'sanctum')
            ->getJson("/api/tutors/{$tutor->id}")
            ->assertOk()
            ->assertJsonCount(10, 'data.upcoming_sessions');
    }
}
