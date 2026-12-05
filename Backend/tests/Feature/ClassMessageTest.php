<?php

namespace Tests\Feature;

use App\Models\ClassMessage;
use App\Models\ClassSession;
use App\Models\Enrollment;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Cache;
use Tests\TestCase;

class ClassMessageTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();

        Carbon::setTestNow('2026-12-10 12:00:00');
        Cache::flush();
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

    /**
     * @param  array<string, mixed>  $overrides
     */
    private function makeSession(User $tutor, array $overrides = []): ClassSession
    {
        return ClassSession::factory()->create(array_merge([
            'tutor_id' => $tutor->id,
            'start_time' => Carbon::parse('2026-12-10 12:00:00'),
            'duration_minutes' => 60,
        ], $overrides));
    }

    private function enrollConfirmed(ClassSession $session, User $student): void
    {
        Enrollment::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $student->id,
            'status' => 'confirmed',
        ]);
    }

    public function test_pesan_kelas_wajib_login(): void
    {
        $session = $this->makeSession($this->tutor());

        $this->getJson("/api/class-sessions/{$session->id}/messages")
            ->assertUnauthorized()
            ->assertJsonPath('code', 'unauthenticated');
    }

    public function test_tutor_bisa_mengirim_dan_melihat_chat_baru(): void
    {
        $tutor = $this->tutor();
        $session = $this->makeSession($tutor);

        $response = $this->actingAs($tutor, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/messages", [
                'body' => 'Halo semua',
            ])
            ->assertCreated()
            ->assertJsonPath('data.user_id', $tutor->id)
            ->assertJsonPath('data.name', $tutor->name)
            ->assertJsonPath('data.body', 'Halo semua');

        $messageId = $response->json('data.id');

        $this->actingAs($tutor, 'sanctum')
            ->getJson("/api/class-sessions/{$session->id}/messages?after_id=0")
            ->assertOk()
            ->assertJsonCount(1, 'data.messages')
            ->assertJsonPath('data.messages.0.id', $messageId)
            ->assertJsonPath('data.messages.0.body', 'Halo semua')
            ->assertJsonPath('data.latest_id', $messageId)
            ->assertJsonPath('data.raised_hands', []);
    }

    public function test_after_id_hanya_mengembalikan_pesan_baru(): void
    {
        $tutor = $this->tutor();
        $student = $this->student();
        $session = $this->makeSession($tutor);
        $this->enrollConfirmed($session, $student);

        $first = ClassMessage::factory()->create([
            'class_session_id' => $session->id,
            'user_id' => $tutor->id,
            'type' => 'chat',
            'body' => 'Pesan pertama',
        ]);
        $second = ClassMessage::factory()->create([
            'class_session_id' => $session->id,
            'user_id' => $student->id,
            'type' => 'chat',
            'body' => 'Pesan kedua',
        ]);

        $this->actingAs($student, 'sanctum')
            ->getJson("/api/class-sessions/{$session->id}/messages?after_id={$first->id}")
            ->assertOk()
            ->assertJsonCount(1, 'data.messages')
            ->assertJsonPath('data.messages.0.id', $second->id)
            ->assertJsonPath('data.messages.0.name', $student->name)
            ->assertJsonPath('data.latest_id', $second->id);
    }

    public function test_siswa_pending_dan_bukan_peserta_ditolak(): void
    {
        $tutor = $this->tutor();
        $pending = $this->student();
        $outsider = $this->student();
        $session = $this->makeSession($tutor);

        Enrollment::factory()->pending()->create([
            'class_session_id' => $session->id,
            'student_id' => $pending->id,
        ]);

        $this->actingAs($pending, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/messages", [
                'body' => 'Halo',
            ])
            ->assertForbidden()
            ->assertJsonPath('code', 'not_enrolled');

        $this->actingAs($outsider, 'sanctum')
            ->getJson("/api/class-sessions/{$session->id}/messages")
            ->assertForbidden()
            ->assertJsonPath('code', 'not_enrolled');
    }

    public function test_di_luar_jendela_waktu_ditolak(): void
    {
        $tutor = $this->tutor();
        $session = $this->makeSession($tutor);

        Carbon::setTestNow('2026-12-10 11:49:00');

        $this->actingAs($tutor, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/messages", [
                'body' => 'Terlalu awal',
            ])
            ->assertForbidden()
            ->assertJsonPath('code', 'live_window_closed');

        Carbon::setTestNow('2026-12-10 13:16:00');

        $this->actingAs($tutor, 'sanctum')
            ->getJson("/api/class-sessions/{$session->id}/messages")
            ->assertForbidden()
            ->assertJsonPath('code', 'live_window_closed');
    }

    public function test_sesi_cancelled_ditolak(): void
    {
        $tutor = $this->tutor();
        $student = $this->student();
        $session = $this->makeSession($tutor, ['status' => 'cancelled']);
        $this->enrollConfirmed($session, $student);

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/hand", [
                'raised' => true,
            ])
            ->assertForbidden()
            ->assertJsonPath('code', 'session_cancelled');
    }

    public function test_body_chat_wajib_dan_maksimal_200_karakter(): void
    {
        $tutor = $this->tutor();
        $session = $this->makeSession($tutor);

        $this->actingAs($tutor, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/messages", [])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('body');

        $this->actingAs($tutor, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/messages", [
                'body' => str_repeat('a', 201),
            ])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('body');
    }

    public function test_hand_idempotent_dan_mengikuti_event_terakhir(): void
    {
        $tutor = $this->tutor();
        $student = $this->student();
        $session = $this->makeSession($tutor);
        $this->enrollConfirmed($session, $student);

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/hand", [
                'raised' => true,
            ])
            ->assertOk()
            ->assertJsonPath('data.raised', true)
            ->assertJsonPath('data.raised_hands', [$student->id]);

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/hand", [
                'raised' => true,
            ])
            ->assertOk()
            ->assertJsonPath('data.raised_hands', [$student->id]);

        $this->assertDatabaseCount('class_messages', 1);

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/hand", [
                'raised' => false,
            ])
            ->assertOk()
            ->assertJsonPath('data.raised', false)
            ->assertJsonPath('data.raised_hands', []);

        $this->assertDatabaseCount('class_messages', 2);

        $this->actingAs($tutor, 'sanctum')
            ->getJson("/api/class-sessions/{$session->id}/messages")
            ->assertOk()
            ->assertJsonPath('data.raised_hands', []);
    }

    public function test_rate_limit_chat_30_per_menit(): void
    {
        $tutor = $this->tutor();
        $session = $this->makeSession($tutor);

        for ($i = 0; $i < 30; $i++) {
            $this->actingAs($tutor, 'sanctum')
                ->postJson("/api/class-sessions/{$session->id}/messages", [
                    'body' => "Pesan {$i}",
                ])
                ->assertCreated();
        }

        $this->actingAs($tutor, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/messages", [
                'body' => 'Pesan ke-31',
            ])
            ->assertTooManyRequests()
            ->assertJsonPath('code', 'too_many_requests');
    }

    public function test_rate_limit_hand_20_per_menit(): void
    {
        $tutor = $this->tutor();
        $session = $this->makeSession($tutor);

        for ($i = 0; $i < 20; $i++) {
            $this->actingAs($tutor, 'sanctum')
                ->postJson("/api/class-sessions/{$session->id}/hand", [
                    'raised' => $i % 2 === 0,
                ])
                ->assertOk();
        }

        $this->actingAs($tutor, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/hand", [
                'raised' => true,
            ])
            ->assertTooManyRequests()
            ->assertJsonPath('code', 'too_many_requests');
    }
}
