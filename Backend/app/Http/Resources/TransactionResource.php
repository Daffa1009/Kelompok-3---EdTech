<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class TransactionResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'order_id' => $this->order_id,
            'amount' => (int) $this->amount,
            'platform_fee' => (int) $this->platform_fee,
            'payment_provider' => $this->payment_provider,
            'status' => $this->status,
            'snap_token' => $this->snap_token,
            'redirect_url' => $this->redirect_url,
            'paid_at' => $this->paid_at?->toIso8601String(),
            'created_at' => $this->created_at?->toIso8601String(),
        ];
    }
}
