<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class EnrollmentResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'class_session_id' => $this->class_session_id,
            'status' => $this->status,
            'expires_at' => $this->expires_at?->toIso8601String(),
            'created_at' => $this->created_at?->toIso8601String(),
            'class_session' => $this->whenLoaded(
                'classSession',
                fn () => (new ClassSessionResource($this->classSession))->resolve(),
            ),
            'reviewed' => (bool) ($this->getAttribute('reviewed') ?? false),
            'review_rating' => $this->getAttribute('review_rating'),
            'transaction' => $this->whenLoaded(
                'latestTransaction',
                fn () => $this->latestTransaction
                    ? (new TransactionResource($this->latestTransaction))->resolve()
                    : null,
            ),
            'payment' => $this->when(
                $this->status === 'pending_payment'
                    && $this->relationLoaded('latestTransaction')
                    && $this->latestTransaction !== null,
                fn () => (new PaymentInfoResource($this->latestTransaction))->resolve(),
            ),
        ];
    }
}
