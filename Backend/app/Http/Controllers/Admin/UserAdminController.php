<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class UserAdminController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'role' => ['sometimes', 'string', 'in:student,tutor,admin'],
            'q' => ['sometimes', 'nullable', 'string', 'max:100'],
        ]);

        $query = User::query()
            ->when(
                isset($validated['role']),
                fn ($inner) => $inner->where('role', $validated['role']),
            )
            ->when(
                filled($validated['q'] ?? null),
                fn ($inner) => $inner->where(function ($search) use ($validated) {
                    $term = trim((string) $validated['q']);
                    $search->where('name', 'like', "%{$term}%")
                        ->orWhere('email', 'like', "%{$term}%");
                }),
            )
            ->orderByDesc('created_at')
            ->orderByDesc('id');

        $users = $query->paginate(20)->withQueryString();

        return response()->json([
            'data' => $users->getCollection()
                ->map(fn (User $user): array => [
                    'id' => $user->id,
                    'name' => $user->name,
                    'email' => $user->email,
                    'role' => $user->role,
                    'tutor_status' => $user->tutor_status,
                    'institution' => $user->institution,
                    'grade_level' => $user->grade_level,
                    'verified' => $user->tutor_status === User::TUTOR_APPROVED,
                    'created_at' => $user->created_at?->toIso8601String(),
                ])
                ->values()
                ->all(),
            'meta' => [
                'current_page' => $users->currentPage(),
                'per_page' => $users->perPage(),
                'total' => $users->total(),
                'last_page' => $users->lastPage(),
            ],
        ]);
    }
}
