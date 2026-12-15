<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AuthTest extends TestCase
{
    use RefreshDatabase;

    public function test_register_berhasil_mengembalikan_user_dan_token(): void
    {
        $response = $this->postJson('/api/auth/register', [
            'name' => 'Siti Rahma',
            'email' => 'siti@example.com',
            'password' => 'rahasia123',
        ]);

        $response->assertCreated()
            ->assertJsonStructure([
                'user' => [
                    'id',
                    'name',
                    'email',
                    'avatar_path',
                    'role',
                    'tutor_status',
                    'verified',
                    'bio',
                    'rating_avg',
                    'rating_count',
                ],
                'token',
            ])
            ->assertJsonPath('user.name', 'Siti Rahma')
            ->assertJsonPath('user.role', 'student')
            ->assertJsonPath('user.tutor_status', null)
            ->assertJsonPath('user.rating_avg', 0);

        $this->assertDatabaseHas('users', ['email' => 'siti@example.com']);
    }

    public function test_register_email_ganda_ditolak(): void
    {
        User::factory()->create(['email' => 'siti@example.com']);

        $this->postJson('/api/auth/register', [
            'name' => 'Siti Lain',
            'email' => 'siti@example.com',
            'password' => 'rahasia123',
        ])
            ->assertStatus(422)
            ->assertJsonPath('errors.email.0', 'Email sudah terdaftar.');
    }

    public function test_register_password_pendek_ditolak(): void
    {
        $this->postJson('/api/auth/register', [
            'name' => 'Siti Rahma',
            'email' => 'siti@example.com',
            'password' => '123',
        ])
            ->assertStatus(422)
            ->assertJsonPath('errors.password.0', 'Password minimal 6 karakter.');
    }

    public function test_login_berhasil(): void
    {
        User::factory()->create([
            'email' => 'siti@example.com',
            'password' => 'rahasia123',
        ]);

        $this->postJson('/api/auth/login', [
            'email' => 'siti@example.com',
            'password' => 'rahasia123',
        ])
            ->assertOk()
            ->assertJsonStructure(['user', 'token'])
            ->assertJsonPath('user.email', 'siti@example.com');
    }

    public function test_login_password_salah_ditolak(): void
    {
        User::factory()->create([
            'email' => 'siti@example.com',
            'password' => 'rahasia123',
        ]);

        $this->postJson('/api/auth/login', [
            'email' => 'siti@example.com',
            'password' => 'salah',
        ])
            ->assertStatus(422)
            ->assertJsonPath('errors.email.0', 'Email atau password salah.');
    }

    public function test_me_wajib_token(): void
    {
        $this->getJson('/api/me')
            ->assertUnauthorized()
            ->assertJsonPath('code', 'unauthenticated');
    }

    public function test_me_mengembalikan_profil_dan_patch_me_mengubah_profil(): void
    {
        $user = User::factory()->create([
            'name' => 'Nama Awal',
            'bio' => null,
        ]);
        $token = $user->createToken('auth_token')->plainTextToken;

        $this->withToken($token)
            ->getJson('/api/me')
            ->assertOk()
            ->assertJsonPath('data.name', 'Nama Awal')
            ->assertJsonPath('data.role', 'student');

        $this->withToken($token)
            ->patchJson('/api/me', [
                'name' => 'Nama Baru',
                'bio' => 'Suka mengajar matematika.',
                'role' => 'admin',
            ])
            ->assertOk()
            ->assertJsonPath('data.name', 'Nama Baru')
            ->assertJsonPath('data.bio', 'Suka mengajar matematika.')
            ->assertJsonPath('data.role', 'student');

        $this->assertDatabaseHas('users', [
            'id' => $user->id,
            'name' => 'Nama Baru',
            'role' => 'student',
        ]);
    }

    public function test_logout_menghapus_token_saat_ini(): void
    {
        $user = User::factory()->create();
        $token = $user->createToken('auth_token')->plainTextToken;

        $this->withToken($token)
            ->postJson('/api/auth/logout')
            ->assertOk()
            ->assertJsonPath('data.status', 'logged_out');

        $this->assertDatabaseCount('personal_access_tokens', 0);

        // Guards are cached per application instance in tests; drop them so the
        // revoked token is actually resolved again on the next request.
        $this->app['auth']->forgetGuards();

        $this->withToken($token)
            ->getJson('/api/me')
            ->assertUnauthorized();
    }

    public function test_login_dibatasi_lima_percobaan_per_menit(): void
    {
        User::factory()->create([
            'email' => 'siti@example.com',
            'password' => 'rahasia123',
        ]);

        for ($i = 0; $i < 5; $i++) {
            $this->postJson('/api/auth/login', [
                'email' => 'siti@example.com',
                'password' => 'salah',
            ])->assertStatus(422);
        }

        $this->postJson('/api/auth/login', [
            'email' => 'siti@example.com',
            'password' => 'salah',
        ])
            ->assertStatus(429)
            ->assertJsonPath('code', 'too_many_requests');
    }
}
