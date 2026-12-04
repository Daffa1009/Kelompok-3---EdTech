<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Tests\TestCase;

/**
 * Uji end-to-end alur `prd.md` §8 pada level API:
 * tutor buat sesi → siswa browse → daftar → token video → rating.
 *
 * Koneksi video Agora yang sesungguhnya tetap diuji manual dengan dua
 * perangkat (lihat PANDUAN_TESTING.md).
 */
class EndToEndFlowTest extends TestCase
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

    public function test_satu_siklus_penuh_tutor_buat_sesi_sampai_siswa_rating(): void
    {
        $tutor = User::factory()->create(['is_tutor' => true]);
        $student = User::factory()->create(['is_tutor' => false]);

        // 1. Tutor membuat agenda sesi gratis yang mulai 5 menit lagi.
        $create = $this->actingAs($tutor, 'sanctum')
            ->postJson('/api/class-sessions', [
                'title' => 'Sesi E2E Matematika',
                'subject' => 'Matematika',
                'description' => 'Sesi untuk menguji alur penuh.',
                'start_time' => '2026-12-10T12:05:00+00:00',
                'duration_minutes' => 60,
                'quota' => 1,
                'price' => 0,
            ])
            ->assertCreated()
            ->assertJsonPath('data.status', 'scheduled');

        $sessionId = $create->json('data.id');

        // 2. Siswa melihat sesi di Beranda dan membuka detailnya.
        $this->actingAs($student, 'sanctum')
            ->getJson('/api/class-sessions')
            ->assertOk()
            ->assertJsonFragment(['id' => $sessionId, 'title' => 'Sesi E2E Matematika']);

        $this->actingAs($student, 'sanctum')
            ->getJson("/api/class-sessions/{$sessionId}")
            ->assertOk()
            ->assertJsonPath('data.sisa_kuota', 1)
            ->assertJsonPath('data.enrollment', null);

        // 3. Siswa mendaftar. Sesi gratis langsung confirmed tanpa pembayaran.
        $enroll = $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$sessionId}/enroll")
            ->assertCreated()
            ->assertJsonPath('data.enrollment.status', 'confirmed')
            ->assertJsonPath('data.redirect_url', null);

        $enrollmentId = $enroll->json('data.enrollment.id');

        // 4. Status "Terdaftar" muncul di Jadwal Saya.
        $this->actingAs($student, 'sanctum')
            ->getJson('/api/me/enrollments?tab=upcoming')
            ->assertOk()
            ->assertJsonPath('data.0.class_session.id', $sessionId)
            ->assertJsonPath('data.0.status', 'confirmed');

        // 5. Kuota penuh: siswa lain tidak bisa mendaftar.
        $otherStudent = User::factory()->create(['is_tutor' => false]);

        $this->actingAs($otherStudent, 'sanctum')
            ->postJson("/api/class-sessions/{$sessionId}/enroll")
            ->assertStatus(422)
            ->assertJsonPath('code', 'quota_full');

        // 6. Enroll ganda ditolak.
        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$sessionId}/enroll")
            ->assertStatus(422)
            ->assertJsonPath('code', 'already_enrolled');

        // 7. Saat jadwal tiba, tutor dan siswa mendapat token video.
        Carbon::setTestNow('2026-12-10 12:05:00');

        $this->actingAs($tutor, 'sanctum')
            ->postJson("/api/class-sessions/{$sessionId}/video-token")
            ->assertOk()
            ->assertJsonPath('data.uid', $tutor->id)
            ->assertJsonPath('data.channel_name', 'ajarin-'.$sessionId);

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$sessionId}/video-token")
            ->assertOk()
            ->assertJsonPath('data.uid', $student->id)
            ->assertJsonPath('data.channel_name', 'ajarin-'.$sessionId);

        // 8. Setelah sesi selesai, siswa memberi rating.
        Carbon::setTestNow('2026-12-10 13:30:00');

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$sessionId}/reviews", [
                'rating' => 5,
                'comment' => 'Sesi E2E berjalan lancar.',
            ])
            ->assertCreated()
            ->assertJsonPath('data.rating', 5);

        // 9. Rating tutor ter-update dan riwayat menandai sudah direview.
        $tutor->refresh();
        $this->assertSame(5.0, $tutor->rating_avg);
        $this->assertSame(1, $tutor->rating_count);

        $this->actingAs($student, 'sanctum')
            ->getJson('/api/me/enrollments?tab=done')
            ->assertOk()
            ->assertJsonPath('data.0.class_session.id', $sessionId)
            ->assertJsonPath('data.0.reviewed', true)
            ->assertJsonPath('data.0.review_rating', 5);

        // 10. Review ganda tetap ditolak.
        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$sessionId}/reviews", ['rating' => 1])
            ->assertStatus(422)
            ->assertJsonPath('code', 'already_reviewed');

        // Enrollment tetap bisa diambil ulang oleh pemiliknya.
        $this->actingAs($student, 'sanctum')
            ->getJson("/api/enrollments/{$enrollmentId}")
            ->assertOk()
            ->assertJsonPath('data.status', 'confirmed');
    }
}
