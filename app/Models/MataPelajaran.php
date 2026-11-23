<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class MataPelajaran extends Model
{
    protected $table = 'mata_pelajaran';

    protected $fillable = ['nama_pelajaran', 'deskripsi'];

    public function tutorProfiles(): HasMany
    {
        return $this->hasMany(TutorProfile::class, 'mata_pelajaran_id');
    }
}