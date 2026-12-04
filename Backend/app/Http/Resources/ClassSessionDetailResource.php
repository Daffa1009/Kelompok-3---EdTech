<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;

class ClassSessionDetailResource extends ClassSessionResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        $enrollment = $this->relationLoaded('enrollments')
            ? $this->enrollments->first()
            : null;

        return array_merge(parent::toArray($request), [
            'is_owner' => $request->user()?->id === $this->tutor_id,
            'enrollment' => $enrollment
                ? (new EnrollmentResource($enrollment))->resolve()
                : null,
        ]);
    }
}
