<?php

namespace App\Http\Controllers\Api;

use App\Exceptions\ApiException;
use App\Http\Controllers\Controller;
use App\Models\Transaction;
use App\Services\MidtransService;
use App\Services\PaymentService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class PaymentController extends Controller
{
    public function notification(
        Request $request,
        MidtransService $midtrans,
        PaymentService $payments,
    ): JsonResponse {
        $payload = $request->all();

        if (! $midtrans->verifySignature($payload)) {
            throw new ApiException(
                'Signature notifikasi tidak valid.',
                'invalid_signature',
                403,
            );
        }

        $transaction = Transaction::query()
            ->where('order_id', (string) ($payload['order_id'] ?? ''))
            ->first();

        if ($transaction === null) {
            throw new ApiException(
                'Transaksi tidak ditemukan.',
                'not_found',
                404,
            );
        }

        $payments->apply($transaction, $payload);

        return response()->json(['message' => 'Notifikasi diterima.']);
    }
}
