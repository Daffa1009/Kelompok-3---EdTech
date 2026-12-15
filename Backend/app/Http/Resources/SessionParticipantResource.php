<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class SessionParticipantResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->resource->getAttribute('student_id'),
            'name' => $this->student?->name,
            'avatar_url' => $this->student?->avatarUrlForRequest($request),
            'institution' => $this->student?->institution,
            'grade_level' => $this->student?->grade_level,
            'status' => $this->resource->getAttribute('participant_status'),
            'registered_at' => $this->created_at?->toIso8601String(),
            'paid' => (bool) $this->resource->getAttribute('participant_paid'),
        ];
    }
}
