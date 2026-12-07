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

class PaymentTest extends TestCase
{
    use RefreshDatabase;

    private const SERVER_KEY = 'server-key-uji';

    protected function setUp(): void
    {
        parent::setUp();

        config(['services.midtrans.server_key' => self::SERVER_KEY]);
    }

    private function student(): User
    {
        return User::factory()->create(['is_tutor' => false]);
    }

    /**
     * @return array{0: Enrollment, 1: Transaction}
     */
    private function pendingPayment(): array
    {
        $session = ClassSession::factory()->create([
            'price' => 50000,
            'start_time' => now()->addDays(2),
        ]);

        $enrollment = Enrollment::factory()->pending()->create([
            'class_session_id' => $session->id,
            'student_id' => $this->student()->id,
        ]);

        $transaction = Transaction::factory()->create([
            'enrollment_id' => $enrollment->id,
            'amount' => 50000,
            'platform_fee' => 7500,
            'status' => 'pending',
        ]);

        return [$enrollment, $transaction];
    }

    /**
     * @param  array<string, mixed>  $overrides
     * @return array<string, mixed>
     */
    private function notificationPayload(Transaction $transaction, array $overrides = []): array
    {
        $statusCode = '200';
        $grossAmount = (string) $transaction->amount;

        return array_merge([
            'order_id' => $transaction->order_id,
            'status_code' => $statusCode,
            'gross_amount' => $grossAmount,
            'signature_key' => hash(
                'sha512',
                $transaction->order_id.$statusCode.$grossAmount.self::SERVER_KEY,
            ),
            'transaction_status' => 'settlement',
            'fraud_status' => 'accept',
            'payment_type' => 'bank_transfer',
        ], $overrides);
    }

    public function test_checkout_tanpa_konfigurasi_midtrans_mengembalikan_payment_unavailable(): void
    {
        config(['services.midtrans.server_key' => '']);

        $student = $this->student();
        $session = ClassSession::factory()->create([
            'price' => 50000,
            'start_time' => now()->addDays(2),
        ]);

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/enroll")
            ->assertStatus(503)
            ->assertJsonPath('code', 'payment_unavailable');

        $this->assertDatabaseCount('enrollments', 0);
        $this->assertDatabaseCount('transactions', 0);
    }

    public function test_webhook_menolak_signature_tidak_valid(): void
    {
        [$enrollment, $transaction] = $this->pendingPayment();

        $payload = $this->notificationPayload($transaction, [
            'signature_key' => 'signature-palsu',
        ]);

        $this->postJson('/api/payments/midtrans/notification', $payload)
            ->assertForbidden()
            ->assertJsonPath('code', 'invalid_signature');

        $this->assertDatabaseHas('transactions', [
            'id' => $transaction->id,
            'status' => 'pending',
        ]);
        $this->assertDatabaseHas('enrollments', [
            'id' => $enrollment->id,
            'status' => 'pending_payment',
        ]);
    }

    public function test_webhook_settlement_menjadikan_enrollment_confirmed_dan_idempotent(): void
    {
        [$enrollment, $transaction] = $this->pendingPayment();
        $payload = $this->notificationPayload($transaction);

        $this->postJson('/api/payments/midtrans/notification', $payload)
            ->assertOk();

        $this->assertDatabaseHas('transactions', [
            'id' => $transaction->id,
            'status' => 'paid',
        ]);
        $this->assertDatabaseHas('enrollments', [
            'id' => $enrollment->id,
            'status' => 'confirmed',
            'expires_at' => null,
        ]);
        $this->assertNotNull($transaction->fresh()->paid_at);
        $this->assertIsArray($transaction->fresh()->raw_notification);

        $this->postJson('/api/payments/midtrans/notification', $payload)
            ->assertOk();

        $this->assertDatabaseCount('transactions', 1);
        $this->assertDatabaseCount('enrollments', 1);
        $this->assertSame('confirmed', $enrollment->fresh()->status);
    }

    public function test_webhook_expire_membatalkan_enrollment(): void
    {
        [$enrollment, $transaction] = $this->pendingPayment();

        $payload = $this->notificationPayload($transaction, [
            'transaction_status' => 'expire',
        ]);

        $this->postJson('/api/payments/midtrans/notification', $payload)
            ->assertOk();

        $this->assertDatabaseHas('transactions', [
            'id' => $transaction->id,
            'status' => 'failed',
        ]);
        $this->assertDatabaseHas('enrollments', [
            'id' => $enrollment->id,
            'status' => 'cancelled',
        ]);
    }

    public function test_sync_payment_menerapkan_status_dari_midtrans(): void
    {
        [$enrollment, $transaction] = $this->pendingPayment();
        $student = $enrollment->student;

        $this->mock(MidtransService::class, function (MockInterface $mock) use ($transaction) {
            $mock->shouldReceive('status')
                ->once()
                ->with($transaction->order_id)
                ->andReturn([
                    'transaction_status' => 'settlement',
                    'fraud_status' => 'accept',
                    'status_code' => '200',
                    'order_id' => $transaction->order_id,
                ]);
        });

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/enrollments/{$enrollment->id}/sync-payment")
            ->assertOk()
            ->assertJsonPath('data.status', 'confirmed')
            ->assertJsonPath('data.transaction.status', 'paid')
            ->assertJsonPath('data.transaction.amount', 50000);

        $this->assertDatabaseHas('transactions', [
            'id' => $transaction->id,
            'status' => 'paid',
        ]);
    }

    public function test_sync_payment_hanya_bisa_dilakukan_pemilik(): void
    {
        [$enrollment] = $this->pendingPayment();

        $this->actingAs($this->student(), 'sanctum')
            ->postJson("/api/enrollments/{$enrollment->id}/sync-payment")
            ->assertForbidden()
            ->assertJsonPath('code', 'forbidden');
    }

    public function test_sync_payment_butuh_transaksi(): void
    {
        $student = $this->student();
        $session = ClassSession::factory()->create(['price' => 0]);
        $enrollment = Enrollment::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $student->id,
            'status' => 'confirmed',
        ]);

        $this->actingAs($student, 'sanctum')
            ->postJson("/api/enrollments/{$enrollment->id}/sync-payment")
            ->assertNotFound()
            ->assertJsonPath('code', 'not_found');
    }

    public function test_tutor_membatalkan_sesi_menjadikan_enrollment_cancelled_dan_refund_pending(): void
    {
        $tutor = User::factory()->create(['is_tutor' => true]);
        $session = ClassSession::factory()->create([
            'tutor_id' => $tutor->id,
            'start_time' => now()->addDays(2),
        ]);

        $enrollment = Enrollment::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $this->student()->id,
            'status' => 'confirmed',
        ]);

        $transaction = Transaction::factory()->paid()->create([
            'enrollment_id' => $enrollment->id,
        ]);

        $this->actingAs($tutor, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/cancel")
            ->assertOk()
            ->assertJsonPath('data.status', 'cancelled');

        $this->assertDatabaseHas('enrollments', [
            'id' => $enrollment->id,
            'status' => 'cancelled',
        ]);
        $this->assertDatabaseHas('transactions', [
            'id' => $transaction->id,
            'status' => 'refund_pending',
        ]);
    }
}
