<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\LoginRequest;
use App\Http\Requests\RegisterRequest;
use App\Http\Requests\RegisterTutorRequest;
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
    /**
     * Alias lama untuk pendaftaran siswa agar klien lama tetap berjalan.
     */
    public function register(RegisterRequest $request): JsonResponse
    {
        return $this->registerStudent($request);
    }

    public function registerStudent(RegisterRequest $request): JsonResponse
    {
        $user = User::create([
            ...$request->validated(),
            'role' => User::ROLE_STUDENT,
            'tutor_status' => null,
        ]);

        return $this->authPayload($user);
    }

    public function registerTutor(RegisterTutorRequest $request): JsonResponse
    {
        $validated = $request->validated();
        $subjects = $validated['expertise_subjects'];
        unset($validated['expertise_subjects']);

        $user = DB::transaction(function () use ($validated, $subjects): User {
            $user = User::create([
                ...$validated,
                'role' => User::ROLE_TUTOR,
                'tutor_status' => User::TUTOR_PENDING,
                'verified_at' => null,
                'verified_by' => null,
            ]);

            foreach ($subjects as $subject) {
                $user->userSubjects()->create([
                    'subject' => $subject,
                    'kind' => 'expertise',
                ]);
            }

            return $user;
        });

        return $this->authPayload($user);
    }

    public function resubmit(Request $request): JsonResponse
    {
        $user = $request->user();

        if (! $user->isTutor()) {
            throw ValidationException::withMessages([
                'role' => 'Hanya tutor yang bisa mengajukan ulang verifikasi.',
            ]);
        }

        if ($user->tutor_status !== User::TUTOR_REJECTED) {
            throw ValidationException::withMessages([
                'tutor_status' => 'Pengajuan ulang hanya tersedia untuk tutor yang ditolak.',
            ]);
        }

        $user->update([
            'tutor_status' => User::TUTOR_PENDING,
            'rejection_reason' => null,
            'verified_at' => null,
            'verified_by' => null,
        ]);

        return response()->json([
            'data' => (new UserResource($user->refresh()->load('userSubjects')))->resolve(),
        ]);
    }

    private function authPayload(User $user): JsonResponse
    {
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
