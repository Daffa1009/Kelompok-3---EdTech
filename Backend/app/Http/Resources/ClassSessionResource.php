<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class ClassSessionResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        $terisi = (int) ($this->occupied_count ?? $this->terisi());
        $sisaKuota = max(0, (int) $this->quota - $terisi);

        return [
            'id' => $this->id,
            'tutor_id' => $this->tutor_id,
            'title' => $this->title,
            'subject' => $this->subject,
            'description' => $this->description,
            'start_time' => $this->start_time?->toIso8601String(),
            'duration_minutes' => (int) $this->duration_minutes,
            'quota' => (int) $this->quota,
            'sisa_kuota' => $sisaKuota,
            'enrolled_count' => $terisi,
            'price' => (int) $this->price,
            'status' => $this->status,
            'recommended' => (bool) ($this->recommended ?? false),
            'tutor' => $this->whenLoaded(
                'tutor',
                fn () => (new TutorResource($this->tutor))->resolve(),
            ),
            'created_at' => $this->created_at?->toIso8601String(),
        ];
    }
}
