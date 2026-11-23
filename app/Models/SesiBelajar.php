<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class SesiBelajar extends Model
{
    protected $table = 'sesi_belajar';

    protected $fillable = [
        'booking_id',
        'link_video',
        'waktu_mulai',
        'waktu_selesai',
        'status_sesi',
    ];

    protected function casts(): array
    {
        return [
            'waktu_mulai' => 'datetime',
            'waktu_selesai' => 'datetime',
        ];
    }

    public function booking(): BelongsTo
    {
        return $this->belongsTo(Booking::class, 'booking_id');
    }
}