<?php

namespace Tests\Feature;

use App\Models\ClassSession;
use App\Models\Enrollment;
use App\Models\Transaction;
use App\Models\User;
use App\Services\MidtransService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Mockery\MockInterface;
use Tests\TestCase;

class EnrollmentFlowTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();

        config([
            'services.midtrans.client_key' => 'client-key-uji',
            'services.midtrans.is_production' => false,
            'services.midtrans.finish_redirect_url' => 'https://ajarin.invalid/payment/finish',
        ]);
    }

    private function student(): User
    {
        return User::factory()->create(['is_tutor' => false]);
    }

    /**
     * @param  array<string, mixed>  $overrides
     */
    private function makeSession(array $overrides = []): ClassSession
    {
        return ClassSession::factory()->create(array_merge([
            'price' => 45000,
            'quota' => 5,
            'start_time' => now()->addDays(2),
        ], $overrides));
    }

    private function mockSnap(): void
    {
        $this->mock(MidtransService::class, function (MockInterface $mock) {
            $mock->shouldReceive('createTransaction')
                ->once()
                ->andReturn([
                    'snap_token' => 'snap-token-uji',
                    'redirect_url' => 'https://app.sandbox.midtrans.com/snap/v4/redirection/uji',
                ]);
        });
    }

    public function test_sesi_gratis_langsung_confirmed_tanpa_transaksi(): void
    {
        $student = $this->student();
        $session = $this->makeSession(['price' => 0, 'quota' => 2]);

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/enroll")
            ->assertCreated()
            ->assertJsonPath('data.enrollment.status', 'confirmed')
            ->assertJsonPath('data.enrollment.class_session_id', $session->id)
            ->assertJsonPath('data.redirect_url', null)
            ->assertJsonPath('data.snap_token', null)
            ->assertJsonPath('data.payment', null)
            ->assertJsonPath('data.reused', false);

        $this->assertDatabaseHas('enrollments', [
            'class_session_id' => $session->id,
            'student_id' => $student->id,
            'status' => 'confirmed',
            'expires_at' => null,
        ]);
        $this->assertDatabaseCount('transactions', 0);

        $this->actingAs($student, 'sanctum')
            ->getJson("/api/class-sessions/{$session->id}")
            ->assertOk()
            ->assertJsonPath('data.enrollment.status', 'confirmed')
            ->assertJsonPath('data.sisa_kuota', 1);
    }

    public function test_sesi_berbayar_membuat_pending_payment_dan_transaksi_midtrans(): void
    {
        $student = $this->student();
        $session = $this->makeSession(['price' => 45000]);
        $this->mockSnap();

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/enroll")
            ->assertCreated()
            ->assertJsonPath('data.enrollment.status', 'pending_payment')
            ->assertJsonPath('data.redirect_url', 'https://app.sandbox.midtrans.com/snap/v4/redirection/uji')
            ->assertJsonPath('data.snap_token', 'snap-token-uji')
            ->assertJsonPath('data.payment.snap_token', 'snap-token-uji')
            ->assertJsonPath('data.payment.redirect_url', 'https://app.sandbox.midtrans.com/snap/v4/redirection/uji')
            ->assertJsonPath('data.payment.client_key', 'client-key-uji')
            ->assertJsonPath('data.payment.environment', 'sandbox')
            ->assertJsonPath('data.payment.finish_redirect_url', 'https://ajarin.invalid/payment/finish')
            ->assertJsonPath('data.reused', false)
            ->assertJsonMissingPath('data.payment.server_key');

        $enrollment = Enrollment::firstOrFail();

        $this->assertNotNull($enrollment->expires_at);
        $this->assertTrue($enrollment->expires_at->isFuture());
        $this->assertDatabaseHas('transactions', [
            'enrollment_id' => $enrollment->id,
            'amount' => 45000,
            'platform_fee' => 6750,
            'status' => 'pending',
            'snap_token' => 'snap-token-uji',
            'redirect_url' => 'https://app.sandbox.midtrans.com/snap/v4/redirection/uji',
        ]);

        $transaction = $enrollment->latestTransaction;
        $this->assertNotNull($transaction);
        $this->assertStringStartsWith('AJR-'.$enrollment->id.'-', $transaction->order_id);
    }

    public function test_pending_yang_kedaluwarsa_dipakai_ulang_tanpa_duplikat(): void
    {
        $student = $this->student();
        $session = $this->makeSession(['price' => 30000]);

        $expired = Enrollment::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $student->id,
            'status' => 'pending_payment',
            'expires_at' => now()->subMinutes(5),
        ]);

        $this->mockSnap();

        $response = $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/enroll")
            ->assertCreated()
            ->assertJsonPath('data.enrollment.id', $expired->id)
            ->assertJsonPath('data.enrollment.status', 'pending_payment')
            ->assertJsonPath('data.payment.snap_token', 'snap-token-uji')
            ->assertJsonPath('data.reused', false);

        $this->assertDatabaseCount('enrollments', 1);
        $this->assertDatabaseCount('transactions', 1);
        $this->assertNotNull($response->json('data.redirect_url'));
    }

    public function test_pending_aktif_memakai_ulang_snap_token_tanpa_transaksi_baru(): void
    {
        $student = $this->student();
        $session = $this->makeSession(['price' => 30000]);

        $enrollment = Enrollment::factory()->pending()->create([
            'class_session_id' => $session->id,
            'student_id' => $student->id,
        ]);

        Transaction::factory()->create([
            'enrollment_id' => $enrollment->id,
            'amount' => 30000,
            'snap_token' => 'snap-token-lama',
            'redirect_url' => 'https://app.sandbox.midtrans.com/snap/v4/redirection/lama',
        ]);

        $this->mock(MidtransService::class, function (MockInterface $mock) {
            $mock->shouldNotReceive('createTransaction');
        });

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/enroll")
            ->assertCreated()
            ->assertJsonPath('data.enrollment.id', $enrollment->id)
            ->assertJsonPath('data.payment.snap_token', 'snap-token-lama')
            ->assertJsonPath('data.payment.redirect_url', 'https://app.sandbox.midtrans.com/snap/v4/redirection/lama')
            ->assertJsonPath('data.reused', true);

        $this->assertDatabaseCount('transactions', 1);
        $this->assertSame('snap-token-lama', $enrollment->fresh()->latestTransaction->snap_token);
    }

    public function test_channel_mobile_mengirim_finish_redirect_url_ke_snap(): void
    {
        $student = $this->student();
        $session = $this->makeSession(['price' => 45000]);

        $this->mock(MidtransService::class, function (MockInterface $mock) {
            $mock->shouldReceive('createTransaction')
                ->once()
                ->withArgs(fn ($transaction, $session, $user, $finishUrl) => $finishUrl === 'https://ajarin.invalid/payment/finish')
                ->andReturn([
                    'snap_token' => 'snap-token-mobile',
                    'redirect_url' => 'https://app.sandbox.midtrans.com/snap/v4/redirection/mobile',
                ]);
        });

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/enroll", [
                'payment_channel' => 'mobile',
            ])
            ->assertCreated()
            ->assertJsonPath('data.payment.snap_token', 'snap-token-mobile');
    }

    public function test_detail_pending_mengembalikan_payment_tanpa_server_key(): void
    {
        $student = $this->student();
        $session = $this->makeSession(['price' => 50000]);

        $enrollment = Enrollment::factory()->pending()->create([
            'class_session_id' => $session->id,
            'student_id' => $student->id,
        ]);

        Transaction::factory()->create([
            'enrollment_id' => $enrollment->id,
            'amount' => 50000,
            'snap_token' => 'snap-token-pending',
            'redirect_url' => 'https://app.sandbox.midtrans.com/snap/v4/redirection/pending',
        ]);

        $this->actingAs($student, 'sanctum')
            ->getJson("/api/enrollments/{$enrollment->id}")
            ->assertOk()
            ->assertJsonPath('data.payment.snap_token', 'snap-token-pending')
            ->assertJsonPath('data.payment.client_key', 'client-key-uji')
            ->assertJsonPath('data.payment.environment', 'sandbox')
            ->assertJsonMissingPath('data.payment.server_key');
    }

    public function test_pending_kedaluwarsa_tidak_menghabiskan_kuota(): void
    {
        $student = $this->student();
        $session = $this->makeSession(['price' => 0, 'quota' => 1]);

        Enrollment::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $this->student()->id,
            'status' => 'pending_payment',
            'expires_at' => now()->subMinute(),
        ]);

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/enroll")
            ->assertCreated()
            ->assertJsonPath('data.enrollment.status', 'confirmed');
    }

    public function test_tutor_tidak_bisa_mendaftar_sesi_sendiri(): void
    {
        $tutor = User::factory()->create(['is_tutor' => true]);
        $session = $this->makeSession(['tutor_id' => $tutor->id]);

        $this->actingAs($tutor, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/enroll")
            ->assertStatus(422)
            ->assertJsonPath('code', 'own_session');
    }

    public function test_tidak_bisa_mendaftar_sesi_cancelled(): void
    {
        $student = $this->student();
        $session = $this->makeSession(['status' => 'cancelled']);

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/enroll")
            ->assertStatus(422)
            ->assertJsonPath('code', 'session_cancelled');
    }

    public function test_tidak_bisa_mendaftar_sesi_yang_sudah_mulai(): void
    {
        $student = $this->student();
        $session = $this->makeSession([
            'start_time' => now()->subMinutes(10),
            'duration_minutes' => 60,
        ]);

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/enroll")
            ->assertStatus(422)
            ->assertJsonPath('code', 'session_started');
    }

    public function test_tidak_bisa_mendaftar_dua_kali(): void
    {
        $student = $this->student();
        $session = $this->makeSession();

        Enrollment::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $student->id,
            'status' => 'confirmed',
        ]);

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/enroll")
            ->assertStatus(422)
            ->assertJsonPath('code', 'already_enrolled');
    }

    public function test_kuota_penuh_ditolak(): void
    {
        $student = $this->student();
        $session = $this->makeSession(['quota' => 1]);

        Enrollment::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $this->student()->id,
            'status' => 'confirmed',
        ]);

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/enroll")
            ->assertStatus(422)
            ->assertJsonPath('code', 'quota_full');
    }

    public function test_pembayaran_tanpa_server_key_ditolak_dan_dirollback(): void
    {
        config(['services.midtrans.server_key' => '']);

        $student = $this->student();
        $session = $this->makeSession(['price' => 45000]);

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/enroll")
            ->assertStatus(503)
            ->assertJsonPath('code', 'payment_unavailable');

        $this->assertDatabaseCount('enrollments', 0);
        $this->assertDatabaseCount('transactions', 0);
    }

    public function test_detail_enrollment_hanya_bisa_dilihat_pemilik(): void
    {
        $student = $this->student();
        $other = $this->student();
        $session = $this->makeSession();

        $enrollment = Enrollment::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $student->id,
            'status' => 'confirmed',
        ]);

        $this->actingAs($other, 'sanctum')
            ->getJson("/api/enrollments/{$enrollment->id}")
            ->assertForbidden()
            ->assertJsonPath('code', 'forbidden');

        $this->actingAs($student, 'sanctum')
            ->getJson("/api/enrollments/{$enrollment->id}")
            ->assertOk()
            ->assertJsonPath('data.id', $enrollment->id)
            ->assertJsonPath('data.class_session.id', $session->id)
            ->assertJsonPath('data.class_session.tutor.id', $session->tutor_id)
            ->assertJsonPath('data.transaction', null);
    }
}
