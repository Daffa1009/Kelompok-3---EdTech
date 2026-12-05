<?php

namespace Database\Factories;

use App\Models\ClassMessage;
use App\Models\ClassSession;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<ClassMessage>
 */
class ClassMessageFactory extends Factory
{
    /**
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'class_session_id' => ClassSession::factory(),
            'user_id' => User::factory(),
            'type' => 'chat',
            'body' => fake()->sentence(),
        ];
    }

    public function handRaise(): static
    {
        return $this->state(fn () => [
            'type' => 'hand_raise',
            'body' => null,
        ]);
    }

    public function handLower(): static
    {
        return $this->state(fn () => [
            'type' => 'hand_lower',
            'body' => null,
        ]);
    }
}
