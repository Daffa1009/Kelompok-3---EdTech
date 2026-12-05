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
        $avatarUrl = null;

        if ($this->avatar_path) {
            $path = route('avatars.show', ['user' => $this->id], false);
            $host = $request->getSchemeAndHttpHost();
            $base = $host !== '' ? $host.$path : url($path);
            $version = $this->updated_at?->timestamp ?? 0;
            $avatarUrl = $base.'?v='.$version;
        }

        return [
            'id' => $this->id,
            'name' => $this->name,
            'email' => $this->email,
            'avatar_path' => $this->avatar_path,
            'avatar_url' => $avatarUrl,
            'is_tutor' => (bool) $this->is_tutor,
            'bio' => $this->bio,
            'rating_avg' => (float) $this->rating_avg,
            'rating_count' => (int) $this->rating_count,
            'created_at' => $this->created_at?->toIso8601String(),
        ];
    }
}
