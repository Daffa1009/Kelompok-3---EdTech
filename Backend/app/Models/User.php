<?php

namespace App\Models;

use Database\Factories\UserFactory;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Attributes\Hidden;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Http\Request;
use Illuminate\Notifications\Notifiable;
use Laravel\Sanctum\HasApiTokens;

#[Fillable([
    'name',
    'email',
    'password',
    'avatar_path',
    'is_tutor',
    'bio',
    'rating_avg',
    'rating_count',
])]
#[Hidden(['password', 'remember_token'])]
class User extends Authenticatable
{
    /** @use HasFactory<UserFactory> */
    use HasApiTokens, HasFactory, Notifiable;

    /**
     * Get the attributes that should be cast.
     *
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'email_verified_at' => 'datetime',
            'password' => 'hashed',
            'is_tutor' => 'boolean',
            'rating_avg' => 'float',
            'rating_count' => 'integer',
        ];
    }

    public function classSessions(): HasMany
    {
        return $this->hasMany(ClassSession::class, 'tutor_id');
    }

    public function enrollments(): HasMany
    {
        return $this->hasMany(Enrollment::class, 'student_id');
    }

    public function reviewsGiven(): HasMany
    {
        return $this->hasMany(Review::class, 'student_id');
    }

    /**
     * URL avatar publik yang mengikuti host permintaan + cache-busting timestamp.
     */
    public function avatarUrlForRequest(?Request $request = null): ?string
    {
        if (! $this->avatar_path) {
            return null;
        }

        $path = route('avatars.show', ['user' => $this->id], false);
        $host = $request?->getSchemeAndHttpHost() ?? '';
        $base = $host !== '' ? $host.$path : url($path);
        $version = $this->updated_at?->timestamp ?? 0;

        return $base.'?v='.$version;
    }
}
