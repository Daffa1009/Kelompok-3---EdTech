<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * Info pembayaran yang aman dikirim ke client.
 *
 * Server Key tidak pernah disertakan; Flutter hanya menerima Snap token,
 * redirect URL, Client Key, dan nama environment.
 */
class PaymentInfoResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'snap_token' => $this->snap_token,
            'redirect_url' => $this->redirect_url,
            'client_key' => (string) config('services.midtrans.client_key'),
            'environment' => config('services.midtrans.is_production')
                ? 'production'
                : 'sandbox',
            'finish_redirect_url' => (string) config('services.midtrans.finish_redirect_url'),
        ];
    }
}
