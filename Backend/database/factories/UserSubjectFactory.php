<?php

namespace Database\Factories;

use App\Models\User;
use App\Models\UserSubject;
use App\Support\Subjects;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<UserSubject>
 */
class UserSubjectFactory extends Factory
{
    /**
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'user_id' => User::factory(),
            'subject' => fake()->randomElement(Subjects::VALUES),
            'kind' => fake()->randomElement(['expertise', 'interest']),
        ];
    }
}
