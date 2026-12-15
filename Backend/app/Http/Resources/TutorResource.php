<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class TutorResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'avatar_path' => $this->avatar_path,
            'avatar_url' => $this->resource->avatarUrlForRequest($request),
            'bio' => $this->bio,
            'institution' => $this->institution,
            'education' => $this->education,
            'verified' => $this->tutor_status === 'approved',
            'expertise_subjects' => $this->resource->subjectValues('expertise'),
            'rating_avg' => (float) $this->rating_avg,
            'rating_count' => (int) $this->rating_count,
        ];
    }
}
