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
    'institution',
    'education',
    'grade_level',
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

    public function userSubjects(): HasMany
    {
        return $this->hasMany(UserSubject::class);
    }

    /**
     * Nilai mapel untuk satu jenis (expertise/interest) dalam urutan stabil.
     *
     * @return list<string>
     */
    public function subjectValues(string $kind): array
    {
        if ($this->relationLoaded('userSubjects')) {
            return $this->userSubjects
                ->where('kind', $kind)
                ->sortBy('id')
                ->pluck('subject')
                ->values()
                ->all();
        }

        return $this->userSubjects()
            ->where('kind', $kind)
            ->orderBy('id')
            ->pluck('subject')
            ->all();
    }

    /**
     * Nama depan untuk tampilan ulasan publik.
     */
    public function firstName(): ?string
    {
        $name = trim((string) $this->name);

        if ($name === '') {
            return null;
        }

        return preg_split('/\s+/', $name)[0] ?? null;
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
