<?php

namespace App\Services;

use App\Exceptions\ApiException;
use App\Models\ClassSession;
use App\Models\Enrollment;
use App\Models\Transaction;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

/**
 * Aturan bisnis pendaftaran sesi (architecture.md §8).
 */
class EnrollmentService
{
    public function __construct(private readonly MidtransService $midtrans) {}

    /**
     * @return array{
     *     enrollment: Enrollment,
     *     transaction: ?Transaction,
     *     redirect_url: ?string,
     *     snap_token: ?string,
     *     reused: bool
     * }
     */
    public function enroll(
        User $student,
        ClassSession $session,
        string $paymentChannel = 'web',
    ): array {
        return DB::transaction(function () use ($student, $session, $paymentChannel) {
            $locked = ClassSession::query()
                ->whereKey($session->id)
                ->lockForUpdate()
                ->firstOrFail();

            if ($locked->status === 'cancelled') {
                throw new ApiException(
                    'Sesi ini sudah dibatalkan.',
                    'session_cancelled',
                    422,
                );
            }

            if (in_array($locked->status, ['live', 'done'], true)) {
                throw new ApiException(
                    'Sesi ini sudah dimulai.',
                    'session_started',
                    422,
                );
            }

            if ($locked->tutor_id === $student->id) {
                throw new ApiException(
                    'Kamu tidak bisa mendaftar ke sesi milikmu sendiri.',
                    'own_session',
                    422,
                );
            }

            $enrollment = Enrollment::query()
                ->with('latestTransaction')
                ->where('class_session_id', $locked->id)
                ->where('student_id', $student->id)
                ->lockForUpdate()
                ->first();

            if ($enrollment?->status === 'confirmed') {
                throw new ApiException(
                    'Kamu sudah terdaftar di sesi ini.',
                    'already_enrolled',
                    422,
                );
            }

            $reclaimingSeat = $enrollment?->status === 'pending_payment'
                && $enrollment->isActive();

            // Pending yang belum kedaluwarsa dan sudah punya Snap token:
            // kembalikan token yang sama, jangan buat transaksi baru.
            if ($reclaimingSeat && (int) $locked->price > 0) {
                $existing = $enrollment->latestTransaction;

                if (
                    $existing !== null
                    && $existing->status === 'pending'
                    && $existing->snap_token !== null
                    && $existing->snap_token !== ''
                ) {
                    return [
                        'enrollment' => $enrollment,
                        'transaction' => $existing,
                        'redirect_url' => $existing->redirect_url,
                        'snap_token' => $existing->snap_token,
                        'reused' => true,
                    ];
                }
            }

            if (! $reclaimingSeat) {
                $occupied = $locked->enrollments()->active()->count();

                if ($occupied >= $locked->quota) {
                    throw new ApiException(
                        'Kuota sesi ini sudah penuh.',
                        'quota_full',
                        422,
                    );
                }
            }

            if ((int) $locked->price === 0) {
                $enrollment ??= new Enrollment([
                    'class_session_id' => $locked->id,
                    'student_id' => $student->id,
                ]);
                $enrollment->status = 'confirmed';
                $enrollment->expires_at = null;
                $enrollment->save();

                return [
                    'enrollment' => $enrollment,
                    'transaction' => null,
                    'redirect_url' => null,
                    'snap_token' => null,
                    'reused' => false,
                ];
            }

            // Berbayar: pakai ulang baris pending yang kedaluwarsa agar tidak
            // melanggar unique(class_session_id, student_id).
            $enrollment ??= new Enrollment([
                'class_session_id' => $locked->id,
                'student_id' => $student->id,
            ]);
            $enrollment->status = 'pending_payment';
            $enrollment->expires_at = now()->addMinutes(15);
            $enrollment->save();

            $transaction = Transaction::create([
                'enrollment_id' => $enrollment->id,
                'order_id' => $this->orderId($enrollment),
                'amount' => (int) $locked->price,
                'platform_fee' => (int) round($locked->price * 0.15),
                'payment_provider' => 'midtrans',
                'status' => 'pending',
            ]);

            $finishRedirectUrl = $paymentChannel === 'mobile'
                ? (string) config('services.midtrans.finish_redirect_url')
                : null;

            $snap = $this->midtrans->createTransaction(
                $transaction,
                $locked,
                $student,
                $finishRedirectUrl,
            );

            $transaction->update([
                'snap_token' => $snap['snap_token'],
                'redirect_url' => $snap['redirect_url'],
            ]);

            return [
                'enrollment' => $enrollment,
                'transaction' => $transaction,
                'redirect_url' => $snap['redirect_url'],
                'snap_token' => $snap['snap_token'],
                'reused' => false,
            ];
        });
    }

    private function orderId(Enrollment $enrollment): string
    {
        return 'AJR-'.$enrollment->id.'-'.now()->format('YmdHis').'-'.Str::lower(Str::random(4));
    }
}
