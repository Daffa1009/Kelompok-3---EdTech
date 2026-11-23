<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;

class Booking extends Model
{
    protected $table = 'bookings';

    protected $fillable = [
        'siswa_id',
        'tutor_profile_id',
        'jadwal_tutor_id',
        'total_harga',
        'status_booking',
        'catatan',
    ];

    public function siswa(): BelongsTo
    {
        return $this->belongsTo(User::class, 'siswa_id');
    }

    public function tutorProfile(): BelongsTo
    {
        return $this->belongsTo(TutorProfile::class, 'tutor_profile_id');
    }

    public function jadwalTutor(): BelongsTo
    {
        return $this->belongsTo(JadwalTutor::class, 'jadwal_tutor_id');
    }

    public function pembayaran(): HasMany
    {
        return $this->hasMany(Pembayaran::class, 'booking_id');
    }

    public function sesiBelajar(): HasOne
    {
        return $this->hasOne(SesiBelajar::class, 'booking_id');
    }

    public function ulasan(): HasOne
    {
        return $this->hasOne(Ulasan::class, 'booking_id');
    }
}