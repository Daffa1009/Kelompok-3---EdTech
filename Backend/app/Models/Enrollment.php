<?php

namespace App\Models;

use Database\Factories\EnrollmentFactory;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;

#[Fillable(['class_session_id', 'student_id', 'status', 'expires_at', 'joined_at'])]
class Enrollment extends Model
{
    /** @use HasFactory<EnrollmentFactory> */
    use HasFactory;

    /**
     * @return array<string, string>
     */
    protected function casts(): array
    {
        return [
            'expires_at' => 'datetime',
            'joined_at' => 'datetime',
        ];
    }

    public function classSession(): BelongsTo
    {
        return $this->belongsTo(ClassSession::class);
    }

    public function student(): BelongsTo
    {
        return $this->belongsTo(User::class, 'student_id');
    }

    public function transactions(): HasMany
    {
        return $this->hasMany(Transaction::class);
    }

    public function latestTransaction(): HasOne
    {
        return $this->hasOne(Transaction::class)->latestOfMany();
    }

    /**
     * Kursi terpakai = `confirmed` + `pending_payment` yang belum kedaluwarsa.
     */
    public function scopeActive(Builder $query): Builder
    {
        return $query->where(function (Builder $inner) {
            $inner->where('status', 'confirmed')
                ->orWhere(function (Builder $pending) {
                    $pending->where('status', 'pending_payment')
                        ->where('expires_at', '>', now());
                });
        });
    }

    public function isActive(): bool
    {
        if ($this->status === 'confirmed') {
            return true;
        }

        return $this->status === 'pending_payment'
            && $this->expires_at !== null
            && $this->expires_at->isFuture();
    }
}
