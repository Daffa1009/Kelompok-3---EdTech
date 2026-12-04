<?php

namespace App\Models;

use Database\Factories\ClassSessionFactory;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Casts\Attribute;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

#[Fillable([
    'title',
    'subject',
    'description',
    'start_time',
    'duration_minutes',
    'quota',
    'price',
    'status',
])]
class ClassSession extends Model
{
    /** @use HasFactory<ClassSessionFactory> */
    use HasFactory;

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'start_time' => 'datetime',
            'duration_minutes' => 'integer',
            'quota' => 'integer',
            'price' => 'integer',
        ];
    }

    public function tutor(): BelongsTo
    {
        return $this->belongsTo(User::class, 'tutor_id');
    }

    public function enrollments(): HasMany
    {
        return $this->hasMany(Enrollment::class);
    }

    public function reviews(): HasMany
    {
        return $this->hasMany(Review::class);
    }

    /**
     * Jumlah kursi terpakai (confirmed + pending yang belum kedaluwarsa).
     */
    public function terisi(): int
    {
        return $this->enrollments()->active()->count();
    }

    public function sisaKuota(): int
    {
        return max(0, (int) $this->quota - $this->terisi());
    }

    /**
     * Status turunan: `scheduled` / `live` / `done`, kecuali yang tersimpan
     * sudah `cancelled`. Dihitung dari start_time + duration_minutes.
     */
    protected function status(): Attribute
    {
        return Attribute::get(function (mixed $value): string {
            if ($value === 'cancelled') {
                return 'cancelled';
            }

            $start = $this->start_time;

            if ($start === null) {
                return $value ?? 'scheduled';
            }

            $now = now();

            if ($now->lt($start)) {
                return 'scheduled';
            }

            $end = $start->copy()->addMinutes($this->duration_minutes);

            return $now->lte($end) ? 'live' : 'done';
        });
    }

    /**
     * Nilai `status` yang benar-benar tersimpan di database
     * (hanya `scheduled` atau `cancelled`).
     */
    public function storedStatus(): string
    {
        return (string) ($this->getRawOriginal('status') ?? 'scheduled');
    }
}
