<?php

namespace App\Services;

use App\Exceptions\ApiException;
use App\Models\ClassSession;
use App\Models\Transaction;
use App\Models\User;
use Illuminate\Support\Str;
use Midtrans\Config;
use Midtrans\Snap;
use Midtrans\Transaction as MidtransTransaction;
use Throwable;

/**
 * Pembungkus paket `midtrans/midtrans-php`.
 *
 * Rahasia hanya dibaca dari config (`services.midtrans`), yang bersumber dari
 * `Backend/.env`. Tidak ada key yang ditanam di kode atau dikirim ke Flutter.
 */
class MidtransService
{
    /**
     * Buat transaksi Snap dan kembalikan token + redirect URL.
     *
     * @return array{snap_token: ?string, redirect_url: ?string}
     */
    public function createTransaction(
        Transaction $transaction,
        ClassSession $session,
        User $student,
        ?string $finishRedirectUrl = null,
    ): array {
        $this->configure();

        $params = [
            'transaction_details' => [
                'order_id' => $transaction->order_id,
                'gross_amount' => (int) $transaction->amount,
            ],
            'item_details' => [
                [
                    'id' => (string) $session->id,
                    'price' => (int) $transaction->amount,
                    'quantity' => 1,
                    'name' => Str::limit($session->title, 50, ''),
                ],
            ],
            'customer_details' => [
                'first_name' => $student->name,
                'email' => $student->email,
            ],
            'expiry' => [
                'unit' => 'minutes',
                'duration' => 15,
            ],
        ];

        // Hanya dipakai alur WebView mobile. Snap akan mengarahkan ke URL ini
        // setelah pembayaran selesai, lalu NavigationDelegate menangkapnya.
        if ($finishRedirectUrl !== null && $finishRedirectUrl !== '') {
            $params['callbacks'] = ['finish' => $finishRedirectUrl];
        }

        try {
            $result = Snap::createTransaction($params);
        } catch (Throwable $error) {
            report($error);

            throw new ApiException(
                'Gagal membuat transaksi pembayaran. Coba lagi.',
                'payment_failed',
                502,
            );
        }

        return [
            'snap_token' => $result->token ?? null,
            'redirect_url' => $result->redirect_url ?? null,
        ];
    }

    /**
     * Ambil status transaksi langsung dari Midtrans Status API.
     *
     * @return array<string, mixed>
     */
    public function status(string $orderId): array
    {
        $this->configure();

        try {
            $result = MidtransTransaction::status($orderId);
        } catch (Throwable $error) {
            report($error);

            throw new ApiException(
                'Gagal mengecek status pembayaran. Coba lagi.',
                'payment_status_unavailable',
                502,
            );
        }

        return json_decode(json_encode($result), true) ?: [];
    }

    /**
     * Verifikasi `signature_key` webhook Midtrans.
     *
     * @param  array<string, mixed>  $payload
     */
    public function verifySignature(array $payload): bool
    {
        $serverKey = (string) config('services.midtrans.server_key');

        if ($serverKey === '') {
            return false;
        }

        $orderId = (string) ($payload['order_id'] ?? '');
        $statusCode = (string) ($payload['status_code'] ?? '');
        $grossAmount = (string) ($payload['gross_amount'] ?? '');
        $signature = (string) ($payload['signature_key'] ?? '');

        if ($orderId === '' || $statusCode === '' || $grossAmount === '' || $signature === '') {
            return false;
        }

        $expected = hash(
            'sha512',
            $orderId.$statusCode.$grossAmount.$serverKey,
        );

        return hash_equals($expected, $signature);
    }

    private function configure(): void
    {
        $serverKey = (string) config('services.midtrans.server_key');

        if ($serverKey === '') {
            throw new ApiException(
                'Pembayaran belum dikonfigurasi. Isi MIDTRANS_SERVER_KEY di Backend/.env.',
                'payment_unavailable',
                503,
            );
        }

        Config::$serverKey = $serverKey;
        Config::$clientKey = (string) config('services.midtrans.client_key');
        Config::$isProduction = (bool) config('services.midtrans.is_production');
        Config::$isSanitized = true;
        Config::$is3ds = true;
    }
}
