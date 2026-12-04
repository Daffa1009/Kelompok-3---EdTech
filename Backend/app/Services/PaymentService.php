<?php

namespace App\Services;

use App\Models\Enrollment;
use App\Models\Transaction;
use Illuminate\Support\Facades\DB;

/**
 * Menerapkan status Midtrans ke transaksi + enrollment.
 *
 * Dipakai oleh webhook dan `sync-payment` supaya pemetaan status hanya ada di
 * satu tempat. Aman dipanggil berulang (idempotent).
 */
class PaymentService
{
    /**
     * @param  array<string, mixed>|object  $payload
     */
    public function apply(Transaction $transaction, array|object $payload): Transaction
    {
        $data = json_decode(json_encode($payload), true) ?: [];
        $transactionStatus = strtolower((string) ($data['transaction_status'] ?? ''));
        $fraudStatus = strtolower((string) ($data['fraud_status'] ?? ''));

        DB::transaction(function () use ($transaction, $data, $transactionStatus, $fraudStatus) {
            $locked = Transaction::query()
                ->whereKey($transaction->id)
                ->lockForUpdate()
                ->firstOrFail();

            $enrollment = Enrollment::query()
                ->whereKey($locked->enrollment_id)
                ->lockForUpdate()
                ->first();

            $locked->raw_notification = $data;

            $isPaid = $transactionStatus === 'settlement'
                || ($transactionStatus === 'capture' && $fraudStatus === 'accept');

            if ($isPaid) {
                $locked->status = 'paid';
                $locked->paid_at ??= now();

                // Jangan menghidupkan lagi enrollment yang sudah dibatalkan.
                if ($enrollment !== null && $enrollment->status === 'pending_payment') {
                    $enrollment->status = 'confirmed';
                    $enrollment->expires_at = null;
                    $enrollment->save();
                }
            } elseif (in_array($transactionStatus, ['deny', 'cancel', 'expire'], true)) {
                // Transaksi yang sudah lunas tidak boleh turun status karena
                // notifikasi terlambat.
                if ($locked->status !== 'paid') {
                    $locked->status = 'failed';
                }

                if ($enrollment !== null && $enrollment->status === 'pending_payment') {
                    $enrollment->status = 'cancelled';
                    $enrollment->expires_at = null;
                    $enrollment->save();
                }
            } else {
                // `pending` / status lain yang belum final.
                if ($locked->status !== 'paid') {
                    $locked->status = 'pending';
                }
            }

            $locked->save();
        });

        return $transaction->fresh();
    }
}
