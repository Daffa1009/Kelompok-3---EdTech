<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class UserResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'email' => $this->email,
            'avatar_path' => $this->avatar_path,
            'avatar_url' => $this->resource->avatarUrlForRequest($request),
            'role' => $this->role,
            'tutor_status' => $this->tutor_status,
            'rejection_reason' => $this->rejection_reason,
            'verified' => $this->tutor_status === 'approved',
            'verified_at' => $this->verified_at?->toIso8601String(),
            'bio' => $this->bio,
            'institution' => $this->institution,
            'education' => $this->education,
            'grade_level' => $this->grade_level,
            'expertise_subjects' => $this->resource->subjectValues('expertise'),
            'interest_subjects' => $this->resource->subjectValues('interest'),
            'rating_avg' => (float) $this->rating_avg,
            'rating_count' => (int) $this->rating_count,
            'created_at' => $this->created_at?->toIso8601String(),
        ];
    }
}
