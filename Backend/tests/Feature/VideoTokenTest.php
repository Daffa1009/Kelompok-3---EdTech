<?php

namespace Tests\Feature;

use App\Models\ClassSession;
use App\Models\Enrollment;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Tests\TestCase;

class VideoTokenTest extends TestCase
{
    use RefreshDatabase;

    private const APP_ID = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

    private const CERTIFICATE = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';

    protected function setUp(): void
    {
        parent::setUp();

        require_once __DIR__.'/../../app/Services/Agora/Util.php';
        require_once __DIR__.'/../../app/Services/Agora/AccessToken2.php';
        require_once __DIR__.'/../../app/Services/Agora/RtcTokenBuilder2.php';

        Carbon::setTestNow('2026-12-10 12:00:00');

        config([
            'services.agora.app_id' => self::APP_ID,
            'services.agora.app_certificate' => self::CERTIFICATE,
        ]);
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

    public function test_token_video_wajib_login(): void
    {
        $session = $this->makeSession($this->tutor());

        $this->postJson("/api/class-sessions/{$session->id}/video-token")
            ->assertUnauthorized()
            ->assertJsonPath('code', 'unauthenticated');
    }

    public function test_tutor_pemilik_mendapat_token_dengan_uid_dan_channel_benar(): void
    {
        $tutor = $this->tutor();
        $session = $this->makeSession($tutor);

        $response = $this->actingAs($tutor, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/video-token")
            ->assertOk()
            ->assertJsonPath('data.app_id', self::APP_ID)
            ->assertJsonPath('data.channel_name', 'ajarin-'.$session->id)
            ->assertJsonPath('data.uid', $tutor->id)
            ->assertJsonPath('data.session_ends_at', '2026-12-10T13:00:00+00:00')
            ->assertJsonPath('data.expires_at', '2026-12-10T13:15:00+00:00');

        $token = $response->json('data.token');

        $this->assertIsString($token);
        $this->assertStringStartsWith('007', $token);

        $accessToken = new \AccessToken2;
        $this->assertTrue($accessToken->parse($token));
        $this->assertTrue($accessToken->verifySignature(self::CERTIFICATE));
        $this->assertSame(self::APP_ID, $accessToken->appId);

        $services = $accessToken->getServices(\ServiceRtc::SERVICE_TYPE);
        $this->assertCount(1, $services);

        $rtc = $services[0];
        $this->assertSame('ajarin-'.$session->id, $rtc->channelName);
        $this->assertSame((string) $tutor->id, $rtc->uid);
        $this->assertArrayHasKey(\ServiceRtc::PRIVILEGE_JOIN_CHANNEL, $rtc->privileges);
        $this->assertArrayHasKey(\ServiceRtc::PRIVILEGE_PUBLISH_AUDIO_STREAM, $rtc->privileges);
        $this->assertArrayHasKey(\ServiceRtc::PRIVILEGE_PUBLISH_VIDEO_STREAM, $rtc->privileges);
    }

    public function test_siswa_confirmed_mendapat_token(): void
    {
        $tutor = $this->tutor();
        $student = $this->student();
        $session = $this->makeSession($tutor);

        Enrollment::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $student->id,
            'status' => 'confirmed',
        ]);

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/video-token")
            ->assertOk()
            ->assertJsonPath('data.uid', $student->id)
            ->assertJsonPath('data.channel_name', 'ajarin-'.$session->id);
    }

    public function test_token_pertama_siswa_mengisi_joined_at_dan_tidak_menimpanya(): void
    {
        $tutor = $this->tutor();
        $student = $this->student();
        $session = $this->makeSession($tutor);

        $enrollment = Enrollment::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $student->id,
            'status' => 'confirmed',
            'joined_at' => null,
        ]);

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/video-token")
            ->assertOk();

        $enrollment->refresh();
        $this->assertNotNull($enrollment->joined_at);
        $this->assertTrue($enrollment->joined_at->equalTo(Carbon::parse('2026-12-10 12:00:00')));

        Carbon::setTestNow('2026-12-10 12:05:00');

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/video-token")
            ->assertOk();

        $this->assertTrue(
            $enrollment->fresh()->joined_at->equalTo(Carbon::parse('2026-12-10 12:00:00')),
        );
    }

    public function test_respons_token_menyertakan_tutor_dan_siswa_confirmed_saja(): void
    {
        $tutor = $this->tutor();
        $confirmedA = $this->student();
        $confirmedB = $this->student();
        $pending = $this->student();
        $session = $this->makeSession($tutor);

        Enrollment::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $confirmedA->id,
            'status' => 'confirmed',
        ]);
        Enrollment::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $confirmedB->id,
            'status' => 'confirmed',
        ]);
        Enrollment::factory()->pending()->create([
            'class_session_id' => $session->id,
            'student_id' => $pending->id,
        ]);

        $this->actingAs($tutor, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/video-token")
            ->assertOk()
            ->assertJsonPath('data.participants.tutor.id', $tutor->id)
            ->assertJsonPath('data.participants.tutor.name', $tutor->name)
            ->assertJsonCount(2, 'data.participants.students')
            ->assertJsonPath('data.participants.students.0.id', $confirmedA->id)
            ->assertJsonPath('data.participants.students.0.name', $confirmedA->name)
            ->assertJsonPath('data.participants.students.1.id', $confirmedB->id)
            ->assertJsonPath('data.participants.students.1.name', $confirmedB->name);
    }

    public function test_siswa_confirmed_mendapat_daftar_peserta_yang_sama(): void
    {
        $tutor = $this->tutor();
        $student = $this->student();
        $otherStudent = $this->student();
        $session = $this->makeSession($tutor);

        Enrollment::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $student->id,
            'status' => 'confirmed',
        ]);
        Enrollment::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $otherStudent->id,
            'status' => 'confirmed',
        ]);

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/video-token")
            ->assertOk()
            ->assertJsonPath('data.uid', $student->id)
            ->assertJsonPath('data.participants.tutor.id', $tutor->id)
            ->assertJsonPath('data.participants.tutor.name', $tutor->name)
            ->assertJsonCount(2, 'data.participants.students')
            ->assertJsonPath('data.participants.students.0.id', $student->id)
            ->assertJsonPath('data.participants.students.1.id', $otherStudent->id);
    }

    public function test_siswa_pending_payment_ditolak(): void
    {
        $tutor = $this->tutor();
        $student = $this->student();
        $session = $this->makeSession($tutor);

        Enrollment::factory()->pending()->create([
            'class_session_id' => $session->id,
            'student_id' => $student->id,
        ]);

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/video-token")
            ->assertForbidden()
            ->assertJsonPath('code', 'not_enrolled');
    }

    public function test_siswa_belum_terdaftar_ditolak(): void
    {
        $session = $this->makeSession($this->tutor());

        $this->actingAs($this->student(), 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/video-token")
            ->assertForbidden()
            ->assertJsonPath('code', 'not_enrolled');
    }

    public function test_tutor_lain_yang_bukan_pemilik_dan_belum_terdaftar_ditolak(): void
    {
        $session = $this->makeSession($this->tutor());
        $otherTutor = $this->tutor();

        $this->actingAs($otherTutor, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/video-token")
            ->assertForbidden()
            ->assertJsonPath('code', 'not_enrolled');
    }

    public function test_sebelum_jendela_waktu_ditolak(): void
    {
        Carbon::setTestNow('2026-12-10 11:49:00');

        $tutor = $this->tutor();
        $session = $this->makeSession($tutor);

        $this->actingAs($tutor, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/video-token")
            ->assertStatus(422)
            ->assertJsonPath('code', 'video_window_closed');
    }

    public function test_setelah_jendela_waktu_ditolak(): void
    {
        Carbon::setTestNow('2026-12-10 13:16:00');

        $tutor = $this->tutor();
        $session = $this->makeSession($tutor);

        $this->actingAs($tutor, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/video-token")
            ->assertStatus(422)
            ->assertJsonPath('code', 'video_window_closed');
    }

    public function test_batas_jendela_h10_dan_selesai_plus_15_diizinkan(): void
    {
        $tutor = $this->tutor();
        $session = $this->makeSession($tutor);

        Carbon::setTestNow('2026-12-10 11:50:00');
        $this->actingAs($tutor, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/video-token")
            ->assertOk();

        Carbon::setTestNow('2026-12-10 13:15:00');
        $this->actingAs($tutor, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/video-token")
            ->assertOk();
    }

    public function test_sesi_cancelled_ditolak(): void
    {
        $student = $this->student();
        $tutor = $this->tutor();
        $session = $this->makeSession($tutor, ['status' => 'cancelled']);

        Enrollment::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $student->id,
            'status' => 'confirmed',
        ]);

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/video-token")
            ->assertStatus(422)
            ->assertJsonPath('code', 'session_cancelled');
    }

    public function test_tanpa_konfigurasi_agora_mengembalikan_video_unavailable(): void
    {
        config([
            'services.agora.app_id' => '',
            'services.agora.app_certificate' => '',
        ]);

        $tutor = $this->tutor();
        $session = $this->makeSession($tutor);

        $this->actingAs($tutor, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/video-token")
            ->assertStatus(503)
            ->assertJsonPath('code', 'video_unavailable');
    }
}
