<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class TutorProfile extends Model
{
    protected $table = 'tutor_profiles';

    protected $fillable = [
        'user_id',
        'mata_pelajaran_id',
        'bio',
        'pengalaman_tahun',
        'tarif_per_jam',
    ];

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class, 'user_id');
    }

    public function mataPelajaran(): BelongsTo
    {
        return $this->belongsTo(MataPelajaran::class, 'mata_pelajaran_id');
    }

    public function jadwalTutor(): HasMany
    {
        return $this->hasMany(JadwalTutor::class, 'tutor_profile_id');
    }

    public function bookings(): HasMany
    {
        return $this->hasMany(Booking::class, 'tutor_profile_id');
    }

    public function ulasan(): HasMany
    {
        return $this->hasMany(Ulasan::class, 'tutor_profile_id');
    }
}