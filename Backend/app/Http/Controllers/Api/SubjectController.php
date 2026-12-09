<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Support\Subjects;
use Illuminate\Http\JsonResponse;

class SubjectController extends Controller
{
    /**
     * Daftar mapel resmi untuk form profil dan filter.
     */
    public function __invoke(): JsonResponse
    {
        return response()->json([
            'data' => Subjects::VALUES,
        ]);
    }
}
