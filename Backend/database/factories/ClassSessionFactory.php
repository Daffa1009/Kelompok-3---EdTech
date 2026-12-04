<?php

namespace Database\Factories;

use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends \Illuminate\Database\Eloquent\Factories\Factory<\App\Models\ClassSession>
 */
class ClassSessionFactory extends Factory
{
    /**
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'tutor_id' => User::factory()->state(['is_tutor' => true]),
            'title' => fake()->sentence(4),
            'subject' => fake()->randomElement(['Matematika', 'Fisika', 'Bahasa Inggris']),
            'description' => fake()->sentence(),
            'start_time' => now()->addDays(2)->setMinute(0)->setSecond(0),
            'duration_minutes' => 60,
            'quota' => 10,
            'price' => 0,
            'status' => 'scheduled',
        ];
    }
}
