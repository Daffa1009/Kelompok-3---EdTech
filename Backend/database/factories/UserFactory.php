<?php

namespace Database\Factories;

use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;

/**
 * @extends Factory<User>
 */
class UserFactory extends Factory
{
    /**
     * The current password being used by the factory.
     */
    protected static ?string $password;

    /**
     * Define the model's default state.
     *
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'name' => fake()->name(),
            'email' => fake()->unique()->safeEmail(),
            'email_verified_at' => now(),
            'password' => static::$password ??= Hash::make('password'),
            'remember_token' => Str::random(10),
            'role' => User::ROLE_STUDENT,
            'tutor_status' => null,
            'rejection_reason' => null,
            'verified_at' => null,
            'verified_by' => null,
        ];
    }

    public function student(): static
    {
        return $this->state(fn (array $attributes) => [
            'role' => User::ROLE_STUDENT,
            'tutor_status' => null,
            'rejection_reason' => null,
            'verified_at' => null,
            'verified_by' => null,
        ]);
    }

    public function tutor(string $status = User::TUTOR_APPROVED): static
    {
        return $this->state(fn (array $attributes) => [
            'role' => User::ROLE_TUTOR,
            'tutor_status' => $status,
            'rejection_reason' => $status === User::TUTOR_REJECTED
                ? 'Dokumen belum lengkap.'
                : null,
            'verified_at' => $status === User::TUTOR_APPROVED ? now() : null,
        ]);
    }

    public function admin(): static
    {
        return $this->state(fn (array $attributes) => [
            'role' => User::ROLE_ADMIN,
            'tutor_status' => null,
            'rejection_reason' => null,
            'verified_at' => null,
            'verified_by' => null,
        ]);
    }

    /**
     * Indicate that the model's email address should be unverified.
     */
    public function unverified(): static
    {
        return $this->state(fn (array $attributes) => [
            'email_verified_at' => null,
        ]);
    }
}
