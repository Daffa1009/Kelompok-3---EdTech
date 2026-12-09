<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\LoginRequest;
use App\Http\Requests\RegisterRequest;
use App\Http\Requests\UpdateProfileRequest;
use App\Http\Resources\UserResource;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Arr;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Validation\ValidationException;
use Laravel\Sanctum\PersonalAccessToken;

class AuthController extends Controller
{
    public function register(RegisterRequest $request): JsonResponse
    {
        $user = User::create($request->validated());
        $token = $user->createToken('auth_token')->plainTextToken;

        return response()->json([
            'user' => (new UserResource($user->load('userSubjects')))->resolve(),
            'token' => $token,
        ], 201);
    }

    public function login(LoginRequest $request): JsonResponse
    {
        $user = User::where('email', $request->input('email'))->first();

        if (! $user || ! Hash::check($request->input('password'), $user->password)) {
            throw ValidationException::withMessages([
                'email' => 'Email atau password salah.',
            ]);
        }

        $token = $user->createToken('auth_token')->plainTextToken;

        return response()->json([
            'user' => (new UserResource($user->load('userSubjects')))->resolve(),
            'token' => $token,
        ]);
    }

    public function logout(Request $request): JsonResponse
    {
        $currentToken = $request->user()->currentAccessToken();

        if ($currentToken instanceof PersonalAccessToken) {
            $currentToken->delete();
        }

        return response()->json([
            'data' => ['status' => 'logged_out'],
        ]);
    }

    public function me(Request $request): JsonResponse
    {
        $user = $request->user()->load('userSubjects');

        return response()->json([
            'data' => (new UserResource($user))->resolve(),
        ]);
    }

    /**
     * Perbarui profil tanpa menghapus data mode lain. Array mapel hanya
     * disentuh jika field-nya benar-benar dikirim.
     */
    public function updateMe(UpdateProfileRequest $request): JsonResponse
    {
        $user = $request->user();
        $validated = $request->validated();

        $subjectUpdates = [];

        foreach (['expertise', 'interest'] as $kind) {
            $field = $kind.'_subjects';

            if (array_key_exists($field, $validated)) {
                $subjectUpdates[$kind] = $validated[$field];
            }
        }

        $profile = Arr::except($validated, [
            'expertise_subjects',
            'interest_subjects',
        ]);

        DB::transaction(function () use ($user, $profile, $subjectUpdates): void {
            $user->update($profile);

            foreach ($subjectUpdates as $kind => $subjects) {
                $user->userSubjects()
                    ->where('kind', $kind)
                    ->delete();

                if ($subjects === []) {
                    continue;
                }

                $user->userSubjects()->createMany(
                    array_map(
                        fn (string $subject): array => [
                            'subject' => $subject,
                            'kind' => $kind,
                        ],
                        $subjects,
                    ),
                );
            }
        });

        return response()->json([
            'data' => (new UserResource($user->refresh()->load('userSubjects')))->resolve(),
        ]);
    }
}
